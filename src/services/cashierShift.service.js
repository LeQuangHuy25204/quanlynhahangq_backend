'use strict';

const { pool } = require('../config/db');
const activityLogService = require('./activityLog.service');
const notificationService = require('./notification.service');
const { LOG_SEVERITY } = require('../constants/status');

let cashierShiftEnsured = false;
const ensureCashierShiftTable = async () => {
  if (cashierShiftEnsured) return;
  await pool.execute(`
    CREATE TABLE IF NOT EXISTS cashier_shift (
      CashierShiftID bigint(20) NOT NULL AUTO_INCREMENT,
      RestaurantID int NOT NULL DEFAULT 1,
      OpenedBy bigint(20) NOT NULL,
      ClosedBy bigint(20) DEFAULT NULL,
      OpenedAt datetime NOT NULL DEFAULT current_timestamp(),
      ClosedAt datetime DEFAULT NULL,
      OpeningCash decimal(12,2) NOT NULL DEFAULT 0.00,
      ExpectedCash decimal(12,2) NOT NULL DEFAULT 0.00,
      ExpectedBank decimal(12,2) NOT NULL DEFAULT 0.00,
      ExpectedCard decimal(12,2) NOT NULL DEFAULT 0.00,
      ExpectedVNPay decimal(12,2) NOT NULL DEFAULT 0.00,
      ActualCash decimal(12,2) DEFAULT NULL,
      CashVariance decimal(12,2) DEFAULT NULL,
      TotalOrders int NOT NULL DEFAULT 0,
      Status enum('OPEN','CLOSED') NOT NULL DEFAULT 'OPEN',
      Note varchar(500) COLLATE utf8mb4_unicode_ci DEFAULT NULL,
      PRIMARY KEY (CashierShiftID)
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
  `);
  cashierShiftEnsured = true;
};

const computeShiftSales = async (openedAt, closedAt = null) => {
  const endClause = closedAt ? 'AND PaidAt <= ?' : '';
  const params = closedAt ? [openedAt, closedAt] : [openedAt];
  const [rows] = await pool.execute(
    `SELECT
       COUNT(*) AS totalOrders,
       COALESCE(SUM(CASE WHEN PaymentMethod = 'CASH' THEN Amount ELSE 0 END), 0) AS cashSales,
       COALESCE(SUM(CASE WHEN PaymentMethod = 'BANK_TRANSFER' THEN Amount ELSE 0 END), 0) AS bankSales,
       COALESCE(SUM(CASE WHEN PaymentMethod = 'CARD' THEN Amount ELSE 0 END), 0) AS cardSales,
       COALESCE(SUM(CASE WHEN PaymentMethod = 'VNPAY' THEN Amount ELSE 0 END), 0) AS vnpaySales
     FROM payment
     WHERE PaymentStatus = 1 AND PaidAt >= ? ${endClause}`,
    params
  );
  const r = rows[0] || {};
  return {
    totalOrders: Number(r.totalOrders || 0),
    cashSales: Number(r.cashSales || 0),
    bankSales: Number(r.bankSales || 0),
    cardSales: Number(r.cardSales || 0),
    vnpaySales: Number(r.vnpaySales || 0),
  };
};

const getCurrentShift = async (actorUser) => {
  await ensureCashierShiftTable();
  const [rows] = await pool.execute(
    `SELECT cs.*, op.FullName AS OpenedByName, cl.FullName AS ClosedByName
     FROM cashier_shift cs
     LEFT JOIN staff op ON cs.OpenedBy = op.StaffID
     LEFT JOIN staff cl ON cs.ClosedBy = cl.StaffID
     WHERE cs.RestaurantID = ? AND cs.Status = 'OPEN'
     ORDER BY cs.CashierShiftID DESC LIMIT 1`,
    [actorUser.restaurantId || 1]
  );
  const shift = rows[0] || null;
  if (!shift) return null;

  const sales = await computeShiftSales(shift.OpenedAt);
  const openingCash = Number(shift.OpeningCash || 0);
  const expectedCash = openingCash + sales.cashSales;
  return {
    ...shift,
    OpeningCash: openingCash,
    ...sales,
    ExpectedCash: expectedCash,
    ExpectedBank: sales.bankSales,
    ExpectedCard: sales.cardSales,
    ExpectedVNPay: sales.vnpaySales,
    TotalRevenueInShift: sales.cashSales + sales.bankSales + sales.cardSales + sales.vnpaySales,
  };
};

const openShift = async ({ openingCash = 0, note = '' }, actorUser) => {
  await ensureCashierShiftTable();
  const current = await getCurrentShift(actorUser);
  if (current) {
    throw Object.assign(new Error('Đang có một ca thu ngân đang mở. Vui lòng chốt ca trước khi mở ca mới.'), { statusCode: 409 });
  }
  const openCash = Math.max(0, parseFloat(openingCash) || 0);
  const [res] = await pool.execute(
    `INSERT INTO cashier_shift (RestaurantID, OpenedBy, OpeningCash, Status, Note) VALUES (?, ?, ?, 'OPEN', ?)`,
    [actorUser.restaurantId || 1, actorUser.staffId, openCash, note || null]
  );
  await activityLogService.logStaffAction(actorUser, {
    entityType: 'Payment',
    entityId: res.insertId,
    action: 'CASHIER_SHIFT_OPEN',
    severity: LOG_SEVERITY.INFO,
    description: `${actorUser.fullName} mở ca thu ngân #${res.insertId} (Quỹ đầu ca: ${openCash}đ).`,
    newValue: { openingCash: openCash },
  });
  return getCurrentShift(actorUser);
};

const closeShift = async ({ actualCash, note = '' }, actorUser) => {
  await ensureCashierShiftTable();
  const current = await getCurrentShift(actorUser);
  if (!current) {
    throw Object.assign(new Error('Hiện không có ca thu ngân nào đang mở để chốt.'), { statusCode: 400 });
  }
  const actual = parseFloat(actualCash);
  if (isNaN(actual) || actual < 0) {
    throw Object.assign(new Error('Vui lòng nhập số tiền mặt thực kiểm hợp lệ (>= 0).'), { statusCode: 400 });
  }
  const variance = actual - current.ExpectedCash;
  await pool.execute(
    `UPDATE cashier_shift
     SET ClosedBy = ?, ClosedAt = NOW(), ExpectedCash = ?, ExpectedBank = ?, ExpectedCard = ?, ExpectedVNPay = ?,
         ActualCash = ?, CashVariance = ?, TotalOrders = ?, Status = 'CLOSED',
         Note = COALESCE(NULLIF(?, ''), Note)
     WHERE CashierShiftID = ?`,
    [
      actorUser.staffId,
      current.ExpectedCash,
      current.ExpectedBank,
      current.ExpectedCard,
      current.ExpectedVNPay,
      actual,
      variance,
      current.totalOrders,
      note || '',
      current.CashierShiftID,
    ]
  );

  await activityLogService.logStaffAction(actorUser, {
    entityType: 'Payment',
    entityId: current.CashierShiftID,
    action: 'CASHIER_SHIFT_CLOSE',
    severity: Math.abs(variance) >= 50000 ? LOG_SEVERITY.CRITICAL : LOG_SEVERITY.INFO,
    description: `${actorUser.fullName} chốt ca thu ngân #${current.CashierShiftID} (Thực kiểm: ${actual}đ, Dự kiến: ${current.ExpectedCash}đ, Lệch: ${variance}đ).`,
    newValue: { expectedCash: current.ExpectedCash, actualCash: actual, variance, totalOrders: current.totalOrders },
  });

  if (variance !== 0) {
    await notificationService.createNotification({
      targetRole: 'RestaurantAdmin',
      type: 'CASHIER_SHIFT_VARIANCE',
      title: `Kết ca thu ngân #${current.CashierShiftID} có chênh lệch`,
      message: `${actorUser.fullName} chốt ca với chênh lệch tiền mặt: ${variance > 0 ? '+' : ''}${new Intl.NumberFormat('vi-VN').format(variance)}đ.`,
      referenceType: 'Payment',
      referenceId: current.CashierShiftID,
    });
  }

  return {
    cashierShiftId: current.CashierShiftID,
    openingCash: current.OpeningCash,
    expectedCash: current.ExpectedCash,
    expectedBank: current.ExpectedBank,
    expectedCard: current.ExpectedCard,
    expectedVNPay: current.ExpectedVNPay,
    actualCash: actual,
    cashVariance: variance,
    totalOrders: current.totalOrders,
    status: 'CLOSED',
  };
};

const listShiftHistory = async (actorUser) => {
  await ensureCashierShiftTable();
  const [rows] = await pool.execute(
    `SELECT cs.*, op.FullName AS OpenedByName, cl.FullName AS ClosedByName
     FROM cashier_shift cs
     LEFT JOIN staff op ON cs.OpenedBy = op.StaffID
     LEFT JOIN staff cl ON cs.ClosedBy = cl.StaffID
     WHERE cs.RestaurantID = ?
     ORDER BY cs.CashierShiftID DESC LIMIT 50`,
    [actorUser.restaurantId || 1]
  );
  return rows;
};

module.exports = {
  getCurrentShift,
  openShift,
  closeShift,
  listShiftHistory,
};
