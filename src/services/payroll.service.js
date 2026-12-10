'use strict';

const { pool } = require('../config/db');
const activityLogService = require('./activityLog.service');
const notificationService = require('./notification.service');
const { LOG_SEVERITY } = require('../constants/status');

let payrollTablesEnsured = false;

const ensurePayrollTables = async () => {
  if (payrollTablesEnsured) return;
  await pool.execute(`
    CREATE TABLE IF NOT EXISTS payroll_rule (
      RuleID int NOT NULL AUTO_INCREMENT,
      RestaurantID int NOT NULL DEFAULT 1,
      RoleCode varchar(30) COLLATE utf8mb4_unicode_ci NOT NULL,
      HourlyRate decimal(12,2) NOT NULL DEFAULT 35000.00,
      AllowancePerShift decimal(12,2) NOT NULL DEFAULT 25000.00,
      StandardDailyHours decimal(4,2) NOT NULL DEFAULT 7.00,
      OvertimeMultiplier decimal(4,2) NOT NULL DEFAULT 1.50,
      UpdatedBy bigint(20) DEFAULT NULL,
      UpdatedAt datetime NOT NULL DEFAULT current_timestamp() ON UPDATE current_timestamp(),
      PRIMARY KEY (RuleID),
      UNIQUE KEY uk_payroll_rule_role (RestaurantID, RoleCode)
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
  `);

  await pool.execute(`
    CREATE TABLE IF NOT EXISTS staff_payroll_adjustment (
      AdjustmentID bigint(20) NOT NULL AUTO_INCREMENT,
      StaffID bigint(20) NOT NULL,
      YearMonth varchar(7) COLLATE utf8mb4_unicode_ci NOT NULL,
      CustomHourlyRate decimal(12,2) DEFAULT NULL,
      Bonus decimal(12,2) NOT NULL DEFAULT 0.00,
      Deduction decimal(12,2) NOT NULL DEFAULT 0.00,
      Note varchar(255) COLLATE utf8mb4_unicode_ci DEFAULT NULL,
      Status varchar(20) COLLATE utf8mb4_unicode_ci NOT NULL DEFAULT 'DRAFT',
      UpdatedBy bigint(20) DEFAULT NULL,
      UpdatedAt datetime NOT NULL DEFAULT current_timestamp() ON UPDATE current_timestamp(),
      PRIMARY KEY (AdjustmentID),
      UNIQUE KEY uk_staff_payroll_month (StaffID, YearMonth),
      CONSTRAINT fk_payroll_adj_staff FOREIGN KEY (StaffID) REFERENCES staff (StaffID) ON DELETE CASCADE
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
  `);

  const defaults = [
    ['Waiter', 35000, 25000, 6.0, 1.5],
    ['Cashier', 40000, 25000, 6.0, 1.5],
    ['Kitchen', 45000, 30000, 7.0, 1.5],
    ['RestaurantAdmin', 70000, 50000, 8.0, 1.5],
  ];
  for (const [roleCode, rate, allow, stdHrs, ot] of defaults) {
    await pool.execute(
      `INSERT IGNORE INTO payroll_rule (RestaurantID, RoleCode, HourlyRate, AllowancePerShift, StandardDailyHours, OvertimeMultiplier)
       VALUES (1, ?, ?, ?, ?, ?)`,
      [roleCode, rate, allow, stdHrs, ot]
    );
  }

  // Seed dữ liệu chấm công mẫu (nếu chưa có bản ghi CONFIRMED nào) để Bảng chấm công & Tính lương hiển thị thực tế
  const [attCnt] = await pool.execute(
    `SELECT COUNT(*) AS cnt FROM attendance WHERE Status IN ('CONFIRMED', 'ADJUSTED')`
  );
  if (Number(attCnt[0]?.cnt || 0) === 0) {
    const [staffRows] = await pool.execute(
      `SELECT s.StaffID, s.Username, rl.RoleCode FROM staff s INNER JOIN role rl ON s.RoleID = rl.RoleID WHERE s.Status = 1`
    );
    const [shiftRows] = await pool.execute(`SELECT ShiftID, Code FROM work_shift`);
    const shiftByCode = new Map(shiftRows.map((s) => [s.Code, s.ShiftID]));
    const [areaRows] = await pool.execute(`SELECT AreaID FROM area WHERE IsActive = 1 ORDER BY AreaID ASC LIMIT 1`);
    const defaultAreaId = areaRows[0]?.AreaID || null;

    const sampleDays = ['2026-12-03', '2026-12-05', '2026-12-07', '2026-12-09'];
    for (const s of staffRows) {
      const shiftId = s.RoleCode === 'Kitchen'
        ? (shiftByCode.get('CA_BEP_TOI') || 1)
        : (shiftByCode.get('CA_PV_TOI') || 2);
      const daysForStaff = s.RoleCode === 'RestaurantAdmin' ? sampleDays.slice(0, 2) : sampleDays;
      const mins = s.RoleCode === 'Kitchen' ? 420 : s.RoleCode === 'RestaurantAdmin' ? 480 : 390; // 7h / 8h / 6.5h (có 0.5h OT)
      for (const d of daysForStaff) {
        const startHr = s.RoleCode === 'Kitchen' ? '16:00:00' : '16:30:00';
        const endHr = s.RoleCode === 'Kitchen' ? '23:00:00' : '23:00:00';
        await pool.execute(
          `INSERT IGNORE INTO attendance (StaffID, AssignedAreaID, ShiftID, WorkDate, CheckInTime, CheckOutTime, TotalMinutes, CheckInIP, Status, Note)
           VALUES (?, ?, ?, ?, ?, ?, ?, '127.0.0.1', 'CONFIRMED', 'Chấm công hợp lệ ca tối')`,
          [s.StaffID, s.RoleCode === 'Kitchen' ? null : defaultAreaId, shiftId, d, `${d} ${startHr}`, `${d} ${endHr}`, mins]
        );
      }
      if (s.Username === 'kitchen1' || s.Username === 'waiter1') {
        await pool.execute(
          `INSERT IGNORE INTO staff_payroll_adjustment (StaffID, YearMonth, Bonus, Deduction, Note, Status)
           VALUES (?, '2026-12', 200000, 0, 'Thưởng chuyên cần & hỗ trợ cao điểm', 'FINALIZED')`,
          [s.StaffID]
        );
      }
    }
  }
  payrollTablesEnsured = true;
};

const normalizeYearMonth = (rawMonth) => {
  if (rawMonth && /^\d{4}-\d{2}$/.test(String(rawMonth))) {
    return String(rawMonth);
  }
  const now = new Date();
  return `${now.getFullYear()}-${String(now.getMonth() + 1).padStart(2, '0')}`;
};

const getRules = async (restaurantId = 1) => {
  await ensurePayrollTables();
  const [rows] = await pool.execute(
    `SELECT RuleID, RoleCode, HourlyRate, AllowancePerShift, StandardDailyHours, OvertimeMultiplier, UpdatedAt
     FROM payroll_rule WHERE RestaurantID = ? ORDER BY RuleID ASC`,
    [restaurantId]
  );
  return rows.map((r) => ({
    ruleId: r.RuleID,
    roleCode: r.RoleCode,
    hourlyRate: Number(r.HourlyRate),
    allowancePerShift: Number(r.AllowancePerShift),
    standardDailyHours: Number(r.StandardDailyHours),
    overtimeMultiplier: Number(r.OvertimeMultiplier),
    updatedAt: r.UpdatedAt,
  }));
};

const computeStaffPayrollRows = async (yearMonth, { staffIdFilter = null, restaurantId = 1 } = {}) => {
  await ensurePayrollTables();
  const rules = await getRules(restaurantId);
  const ruleMap = new Map(rules.map((r) => [r.roleCode, r]));

  const staffWhere = ['s.RestaurantID = ?'];
  const staffParams = [restaurantId];
  if (staffIdFilter) {
    staffWhere.push('s.StaffID = ?');
    staffParams.push(Number(staffIdFilter));
  }

  const [staffRows] = await pool.execute(
    `SELECT s.StaffID, s.FullName, s.Username, rl.RoleCode, rl.RoleName
     FROM staff s
     INNER JOIN role rl ON s.RoleID = rl.RoleID
     WHERE ${staffWhere.join(' AND ')}
     ORDER BY rl.RoleID ASC, s.FullName ASC`,
    staffParams
  );

  const [attRows] = await pool.execute(
    `SELECT a.StaffID, a.WorkDate, a.TotalMinutes, a.CheckInTime, a.CheckOutTime, a.Status
     FROM attendance a
     WHERE DATE_FORMAT(a.WorkDate, '%Y-%m') = ?`,
    [yearMonth]
  );

  const [adjRows] = await pool.execute(
    `SELECT * FROM staff_payroll_adjustment WHERE YearMonth = ?`,
    [yearMonth]
  );
  const adjMap = new Map(adjRows.map((a) => [a.StaffID, a]));

  const attByStaff = new Map();
  for (const a of attRows) {
    if (!attByStaff.has(a.StaffID)) attByStaff.set(a.StaffID, []);
    attByStaff.get(a.StaffID).push(a);
  }

  return {
    yearMonth,
    rules,
    items: staffRows.map((s) => {
      const rule = ruleMap.get(s.RoleCode) || {
        hourlyRate: 35000,
        allowancePerShift: 25000,
        standardDailyHours: 7,
        overtimeMultiplier: 1.5,
      };
      const adj = adjMap.get(s.StaffID);
      const records = attByStaff.get(s.StaffID) || [];

      let confirmedShifts = 0;
      let confirmedHours = 0;
      let overtimeHours = 0;
      let pendingShifts = 0;

      for (const rec of records) {
        let mins = parseFloat(rec.TotalMinutes || 0);
        if (mins <= 0 && rec.CheckInTime && rec.CheckOutTime) {
          mins = Math.max(0, (new Date(rec.CheckOutTime) - new Date(rec.CheckInTime)) / 60000);
        }
        const hrs = mins / 60;
        if (rec.Status === 'CONFIRMED' || rec.Status === 'ADJUSTED') {
          confirmedShifts += 1;
          if (hrs > rule.standardDailyHours) {
            confirmedHours += rule.standardDailyHours;
            overtimeHours += hrs - rule.standardDailyHours;
          } else {
            confirmedHours += hrs;
          }
        } else if (rec.Status === 'PENDING' || rec.Status === 'NEEDS_ADJUSTMENT') {
          pendingShifts += 1;
        }
      }

      const hourlyRate = adj?.CustomHourlyRate !== null && adj?.CustomHourlyRate !== undefined
        ? Number(adj.CustomHourlyRate)
        : rule.hourlyRate;
      const regularPay = Math.round(confirmedHours * hourlyRate);
      const overtimePay = Math.round(overtimeHours * hourlyRate * rule.overtimeMultiplier);
      const allowanceTotal = Math.round(confirmedShifts * rule.allowancePerShift);
      const bonus = Number(adj?.Bonus || 0);
      const deduction = Number(adj?.Deduction || 0);
      const netSalary = Math.max(0, regularPay + overtimePay + allowanceTotal + bonus - deduction);

      return {
        staffId: s.StaffID,
        fullName: s.FullName,
        username: s.Username,
        roleCode: s.RoleCode,
        roleName: s.RoleName,
        confirmedShifts,
        pendingShifts,
        regularHours: Number(confirmedHours.toFixed(2)),
        overtimeHours: Number(overtimeHours.toFixed(2)),
        totalHours: Number((confirmedHours + overtimeHours).toFixed(2)),
        hourlyRate,
        customHourlyRate: adj?.CustomHourlyRate !== null && adj?.CustomHourlyRate !== undefined ? Number(adj.CustomHourlyRate) : null,
        allowancePerShift: rule.allowancePerShift,
        overtimeMultiplier: rule.overtimeMultiplier,
        standardDailyHours: rule.standardDailyHours,
        regularPay,
        overtimePay,
        allowanceTotal,
        bonus,
        deduction,
        netSalary,
        note: adj?.Note || '',
        status: adj?.Status || 'DRAFT',
      };
    }),
  };
};

const getAdminPayrollSummary = async (month, actorUser) => {
  const ym = normalizeYearMonth(month);
  return computeStaffPayrollRows(ym, { restaurantId: actorUser.restaurantId || 1 });
};

const getMyPayroll = async (month, actorUser) => {
  const ym = normalizeYearMonth(month);
  const res = await computeStaffPayrollRows(ym, {
    staffIdFilter: actorUser.staffId,
    restaurantId: actorUser.restaurantId || 1,
  });
  return {
    yearMonth: res.yearMonth,
    payroll: res.items[0] || null,
  };
};

const updatePayrollRules = async (rulesPayload = [], actorUser) => {
  await ensurePayrollTables();
  if (!Array.isArray(rulesPayload) || rulesPayload.length === 0) {
    throw Object.assign(new Error('Danh sách cấu hình lương không hợp lệ.'), { statusCode: 400 });
  }
  const restaurantId = actorUser.restaurantId || 1;
  for (const r of rulesPayload) {
    const hourlyRate = parseFloat(r.hourlyRate);
    const allowancePerShift = parseFloat(r.allowancePerShift || 0);
    const standardDailyHours = parseFloat(r.standardDailyHours || 7);
    const overtimeMultiplier = parseFloat(r.overtimeMultiplier || 1.5);
    if (!r.roleCode || isNaN(hourlyRate) || hourlyRate < 0 || overtimeMultiplier < 1) {
      throw Object.assign(new Error(`Tham số lương không hợp lệ cho vai trò ${r.roleCode || ''}.`), { statusCode: 400 });
    }
    await pool.execute(
      `INSERT INTO payroll_rule (RestaurantID, RoleCode, HourlyRate, AllowancePerShift, StandardDailyHours, OvertimeMultiplier, UpdatedBy)
       VALUES (?, ?, ?, ?, ?, ?, ?)
       ON DUPLICATE KEY UPDATE
         HourlyRate = VALUES(HourlyRate),
         AllowancePerShift = VALUES(AllowancePerShift),
         StandardDailyHours = VALUES(StandardDailyHours),
         OvertimeMultiplier = VALUES(OvertimeMultiplier),
         UpdatedBy = VALUES(UpdatedBy)`,
      [restaurantId, r.roleCode, hourlyRate, allowancePerShift, standardDailyHours, overtimeMultiplier, actorUser.staffId]
    );
  }
  await activityLogService.logStaffAction(actorUser, {
    entityType: 'Payroll',
    entityId: restaurantId,
    action: 'PAYROLL_RULE_UPDATE',
    severity: LOG_SEVERITY.CRITICAL,
    description: `Cập nhật công thức & đơn giá tính lương theo vai trò.`,
    newValue: rulesPayload,
  });
  return getRules(restaurantId);
};

const updateStaffAdjustment = async (staffId, { yearMonth, customHourlyRate = null, bonus = 0, deduction = 0, note = '', status = 'DRAFT' }, actorUser) => {
  await ensurePayrollTables();
  const ym = normalizeYearMonth(yearMonth);
  const validStatus = ['DRAFT', 'FINALIZED', 'PAID'];
  if (!validStatus.includes(status)) {
    throw Object.assign(new Error('Trạng thái bảng lương không hợp lệ.'), { statusCode: 400 });
  }
  const customRate = customHourlyRate === '' || customHourlyRate === null || customHourlyRate === undefined
    ? null
    : parseFloat(customHourlyRate);
  await pool.execute(
    `INSERT INTO staff_payroll_adjustment (StaffID, YearMonth, CustomHourlyRate, Bonus, Deduction, Note, Status, UpdatedBy)
     VALUES (?, ?, ?, ?, ?, ?, ?, ?)
     ON DUPLICATE KEY UPDATE
       CustomHourlyRate = VALUES(CustomHourlyRate),
       Bonus = VALUES(Bonus),
       Deduction = VALUES(Deduction),
       Note = VALUES(Note),
       Status = VALUES(Status),
       UpdatedBy = VALUES(UpdatedBy)`,
    [
      Number(staffId),
      ym,
      customRate,
      parseFloat(bonus) || 0,
      parseFloat(deduction) || 0,
      note ? String(note).trim() : null,
      status,
      actorUser.staffId,
    ]
  );

  await activityLogService.logStaffAction(actorUser, {
    entityType: 'Payroll',
    entityId: Number(staffId),
    action: 'PAYROLL_ADJUSTMENT_UPDATE',
    severity: LOG_SEVERITY.WARNING,
    description: `Cập nhật bảng lương tháng ${ym} cho nhân viên #${staffId} (${status}).`,
    newValue: { yearMonth: ym, customHourlyRate: customRate, bonus: Number(bonus), deduction: Number(deduction), status },
  });

  if (status === 'FINALIZED' || status === 'PAID') {
    await notificationService.createNotification({
      targetRole: null,
      targetStaffId: Number(staffId),
      type: 'PAYROLL_UPDATE',
      title: status === 'PAID' ? `Đã thanh toán lương tháng ${ym}` : `Đã chốt bảng lương tháng ${ym}`,
      message: `Bảng lương tháng ${ym} của bạn đã được chuyển sang trạng thái ${status === 'PAID' ? 'Đã thanh toán' : 'Đã chốt'}.`,
      referenceType: 'Payroll',
      referenceId: Number(staffId),
    });
  }

  return { staffId: Number(staffId), yearMonth: ym, status };
};

module.exports = {
  getAdminPayrollSummary,
  getMyPayroll,
  updatePayrollRules,
  updateStaffAdjustment,
};
