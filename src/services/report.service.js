'use strict';

const reportModel = require('../models/report.model');

const validateDateRange = (startDate, endDate) => {
  if (!startDate && !endDate) return;
  if ((startDate && !endDate) || (!startDate && endDate)) {
    const err = new Error('Vui lòng truyền cả startDate và endDate (định dạng YYYY-MM-DD).');
    err.statusCode = 400;
    throw err;
  }
  if (new Date(startDate) > new Date(endDate)) {
    const err = new Error('startDate không được lớn hơn endDate.');
    err.statusCode = 400;
    throw err;
  }
};

const getRevenueReport = async ({ startDate, endDate }, actorUser) => {
  validateDateRange(startDate, endDate);
  const restaurantId = actorUser.restaurantId || 1;
  const isSingleDay = Boolean(startDate && endDate && startDate === endDate);

  const [daily, topItems, summary, hourly, invoices, areas] = await Promise.all([
    reportModel.getRevenueDaily(restaurantId, startDate, endDate),
    reportModel.getTopSellingItems(restaurantId, startDate, endDate, 50),
    reportModel.getDashboardSummary(restaurantId, startDate, endDate),
    isSingleDay ? reportModel.getRevenueByHourly(restaurantId, startDate) : Promise.resolve([]),
    reportModel.getInvoicesByPeriod(restaurantId, startDate, endDate),
    reportModel.getRevenueByArea(restaurantId, startDate, endDate),
  ]);

  return {
    restaurantId,
    startDate,
    endDate,
    totalRevenue: summary.totalRevenue,
    subTotal: summary.subTotal,
    vatAmount: summary.vatAmount,
    serviceFeeAmount: summary.serviceFeeAmount,
    discountAmount: summary.discountAmount,
    totalInvoices: summary.totalInvoices,
    totalGuests: summary.totalGuests,
    avgOrderValue: summary.avgOrderValue,
    lowStockCount: summary.lowStockCount,
    pendingPurchaseRequests: summary.pendingPurchaseRequests,
    pendingAttendances: summary.pendingAttendances,
    paymentBreakdown: summary.paymentBreakdown,
    areas,
    daily,
    hourly,
    topItems,
    invoices,
  };
};

const getDashboardSummary = async ({ startDate, endDate }, actorUser) => {
  validateDateRange(startDate, endDate);
  return await reportModel.getDashboardSummary(actorUser.restaurantId || 1, startDate, endDate);
};

const { pool } = require('../config/db');
const payrollService = require('./payroll.service');

const getProfitLossReport = async (month, actorUser) => {
  const ym = month && /^\d{4}-\d{2}$/.test(String(month))
    ? String(month)
    : `${new Date().getFullYear()}-${String(new Date().getMonth() + 1).padStart(2, '0')}`;
  const restaurantId = actorUser.restaurantId || 1;

  // 1. Doanh thu từ hóa đơn đã thanh toán trong tháng
  const [revRows] = await pool.execute(
    `SELECT
       COUNT(*) AS invoiceCount,
       COALESCE(SUM(i.SubTotal), 0) AS subTotal,
       COALESCE(SUM(i.VATAmount), 0) AS vatAmount,
       COALESCE(SUM(i.ServiceFeeAmount), 0) AS serviceFeeAmount,
       COALESCE(SUM(i.DiscountAmount), 0) AS discountAmount,
       COALESCE(SUM(i.TotalAmount), 0) AS totalRevenue
     FROM invoice i
     INNER JOIN payment p ON i.InvoiceID = p.InvoiceID
     WHERE i.RestaurantID = ? AND p.Status = 1 AND DATE_FORMAT(i.InvoiceDate, '%Y-%m') = ?`,
    [restaurantId, ym]
  );
  const rev = revRows[0] || {};
  const totalRevenue = Number(rev.totalRevenue || 0);

  // 2. Giá vốn nguyên liệu (CONSUME / EXPORT) & Hao hụt (WASTAGE)
  const [cogRows] = await pool.execute(
    `SELECT
       COALESCE(SUM(CASE WHEN COALESCE(t.ReferenceType, '') != 'WASTAGE' THEN ABS(t.Quantity) * COALESCE(ing.CostPerUnit, 0) ELSE 0 END), 0) AS ingredientCost,
       COALESCE(SUM(CASE WHEN t.ReferenceType = 'WASTAGE' THEN ABS(t.Quantity) * COALESCE(ing.CostPerUnit, 0) ELSE 0 END), 0) AS wastageCost
     FROM inventory_transaction t
     INNER JOIN ingredient ing ON t.IngredientID = ing.IngredientID
     WHERE t.TransactionType IN ('CONSUME', 'EXPORT')
       AND DATE_FORMAT(t.CreatedAt, '%Y-%m') = ?`,
    [ym]
  );
  const ingredientCost = Number(cogRows[0]?.ingredientCost || 0);
  const wastageCost = Number(cogRows[0]?.wastageCost || 0);

  // 3. Quỹ lương nhân viên từ Payroll (chỉ cộng lương đã chốt FINALIZED / PAID vào chi phí thực tế)
  const payroll = await payrollService.getAdminPayrollSummary(ym, actorUser);
  const payrollCost = (payroll.items || [])
    .filter((it) => ['FINALIZED', 'PAID'].includes(it.status))
    .reduce((s, it) => s + Number(it.netSalary || 0), 0);
  const draftPayrollCost = (payroll.items || [])
    .filter((it) => !['FINALIZED', 'PAID'].includes(it.status))
    .reduce((s, it) => s + Number(it.netSalary || 0), 0);

  // 4. Chi phí bảo trì dụng cụ & tài sản
  const [maintRows] = await pool.execute(
    `SELECT COALESCE(SUM(Cost), 0) AS maintenanceCost
     FROM asset_maintenance
     WHERE DATE_FORMAT(CreatedAt, '%Y-%m') = ?`,
    [ym]
  );
  const maintenanceCost = Number(maintRows[0]?.maintenanceCost || 0);

  const totalCost = ingredientCost + wastageCost + payrollCost + maintenanceCost;
  const netProfit = totalRevenue - totalCost;
  const profitMarginPercent = totalRevenue > 0 ? Number(((netProfit / totalRevenue) * 100).toFixed(2)) : 0;

  return {
    yearMonth: ym,
    restaurantId,
    invoiceCount: Number(rev.invoiceCount || 0),
    subTotal: Number(rev.subTotal || 0),
    vatAmount: Number(rev.vatAmount || 0),
    serviceFeeAmount: Number(rev.serviceFeeAmount || 0),
    discountAmount: Number(rev.discountAmount || 0),
    totalRevenue,
    ingredientCost,
    wastageCost,
    payrollCost,
    draftPayrollCost,
    maintenanceCost,
    totalCost,
    netProfit,
    profitMarginPercent,
  };
};

module.exports = { getRevenueReport, getDashboardSummary, getProfitLossReport };
