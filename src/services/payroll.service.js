'use strict';

const payrollModel = require('../models/payroll.model');
const attendanceService = require('./attendance.service');
const activityLogService = require('./activityLog.service');
const notificationService = require('./notification.service');
const { LOG_SEVERITY } = require('../constants/status');

const normalizeYearMonth = (rawMonth) => {
  if (rawMonth && /^\d{4}-\d{2}$/.test(String(rawMonth))) {
    return String(rawMonth);
  }
  const now = new Date();
  return `${now.getFullYear()}-${String(now.getMonth() + 1).padStart(2, '0')}`;
};

const getRules = async (restaurantId = 1) => {
  await payrollModel.ensurePayrollTables();
  const rows = await payrollModel.findPayrollRules(restaurantId);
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
  await payrollModel.ensurePayrollTables();
  const rules = await getRules(restaurantId);
  const ruleMap = new Map(rules.map((r) => [r.roleCode, r]));
  const capacityCfg = await attendanceService.getDailyCapacityConfig(restaurantId);
  const minDaysPerWeek = Number(capacityCfg.minDaysPerWeek ?? 4);
  const monthlyTargetShifts = minDaysPerWeek * 4;

  const staffRows = await payrollModel.findStaffForPayroll({ restaurantId, staffIdFilter });
  const attRows = await payrollModel.findAttendanceByYearMonth(yearMonth);
  const adjRows = await payrollModel.findAdjustmentsByYearMonth(yearMonth);
  const adjMap = new Map(adjRows.map((a) => [a.StaffID, a]));

  const attByStaff = new Map();
  for (const a of attRows) {
    if (!attByStaff.has(a.StaffID)) attByStaff.set(a.StaffID, []);
    attByStaff.get(a.StaffID).push(a);
  }

  return {
    yearMonth,
    minDaysPerWeek,
    monthlyTargetShifts,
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
        monthlyTargetShifts,
        metAttendanceTarget: monthlyTargetShifts === 0 || confirmedShifts >= monthlyTargetShifts,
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
  await payrollModel.ensurePayrollTables();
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
    await payrollModel.upsertPayrollRule({
      restaurantId,
      roleCode: r.roleCode,
      hourlyRate,
      allowancePerShift,
      standardDailyHours,
      overtimeMultiplier,
      updatedBy: actorUser.staffId,
    });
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

const updateStaffAdjustment = async (
  staffId,
  { yearMonth, customHourlyRate = null, bonus = 0, deduction = 0, note = '', status = 'DRAFT' },
  actorUser
) => {
  await payrollModel.ensurePayrollTables();
  const ym = normalizeYearMonth(yearMonth);
  const validStatus = ['DRAFT', 'FINALIZED', 'PAID'];
  if (!validStatus.includes(status)) {
    throw Object.assign(new Error('Trạng thái bảng lương không hợp lệ.'), { statusCode: 400 });
  }
  const customRate = customHourlyRate === '' || customHourlyRate === null || customHourlyRate === undefined
    ? null
    : parseFloat(customHourlyRate);

  await payrollModel.upsertStaffAdjustment({
    staffId: Number(staffId),
    yearMonth: ym,
    customHourlyRate: customRate,
    bonus: parseFloat(bonus) || 0,
    deduction: parseFloat(deduction) || 0,
    note: note ? String(note).trim() : null,
    status,
    updatedBy: actorUser.staffId,
  });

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
