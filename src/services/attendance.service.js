'use strict';

const { pool } = require('../config/db');
const attendanceModel = require('../models/attendance.model');
const activityLogService = require('./activityLog.service');
const notificationService = require('./notification.service');
const { ATTENDANCE_STATUS, LOG_SEVERITY } = require('../constants/status');
const { emitToStaff } = require('../utils/socket');

const GRACE_MINUTES = 5;
const EARLY_CHECKIN_MINUTES = 30;
const OVERDUE_HOURS = 12;
const MIN_CANCEL_ADVANCE_DAYS = 2;

const computeDaysAhead = (todayStr, targetDateStr) => {
  const [ty, tm, td] = String(todayStr).slice(0, 10).split('-').map(Number);
  const [wy, wm, wd] = String(targetDateStr).slice(0, 10).split('-').map(Number);
  return Math.round((Date.UTC(wy, wm - 1, wd) - Date.UTC(ty, tm - 1, td)) / 86400000);
};

const STANDARD_WORK_SHIFTS = [
  {
    code: 'CA_BEP_TOI',
    name: 'Ca Bếp Chuẩn Bị & Cao Điểm (16:00 - 23:00)',
    start: '16:00:00',
    end: '23:00:00',
    scope: 'Kitchen',
    desc: 'Đến sớm 1h sơ chế thịt, nấu nước lẩu trước giờ mở cửa 17:00 và đóng bếp lúc 23:00',
  },
  {
    code: 'CA_BEP_PT',
    name: 'Ca Phụ Bếp Cao Điểm (17:30 - 22:30)',
    start: '17:30:00',
    end: '22:30:00',
    scope: 'Kitchen',
    desc: 'Tăng cường cắt thái, lên khay thịt/rau và vệ sinh bếp khung giờ vàng',
  },
  {
    code: 'CA_PV_TOI',
    name: 'Ca Phục Vụ / Thu Ngân Tối (16:30 - 22:30)',
    start: '16:30:00',
    end: '22:30:00',
    scope: 'Service',
    desc: 'Setup bàn, vỉ nướng, quỹ đầu ca trước 17:00 và phục vụ cao điểm tối',
  },
  {
    code: 'CA_PV_KHUYA',
    name: 'Ca Phục Vụ / Thu Ngân Khuya (22:00 - 01:00)',
    start: '22:00:00',
    end: '01:00:00',
    scope: 'Service',
    desc: 'Giao ca 22:00, phục vụ bàn ăn khuya sau khi đóng bếp, chốt Z-report & đóng quán 01:00',
  },
  {
    code: 'CA_FULL_TOI',
    name: 'Ca Full-time Tối – Đóng Quán (17:00 - 01:00)',
    start: '17:00:00',
    end: '01:00:00',
    scope: 'Service',
    desc: 'Làm trọn 8 tiếng từ lúc mở cửa 17:00 tới khi đóng quán 01:00 sáng',
  },
];

const normalizeIp = (rawIp) => {
  if (!rawIp) return '';
  return String(rawIp).trim().replace(/^::ffff:/i, '');
};

const computeRoleCaps = (maxStaffPerDay) => {
  const total = Math.max(1, Number(maxStaffPerDay || 12));
  if (total === 1) return { totalCap: 1, serviceCap: 1, kitchenCap: 1 };
  const kitchenCap = total <= 2 ? 1 : Math.max(2, Math.min(4, Math.floor(total / 3)));
  const serviceCap = Math.max(1, total - kitchenCap);
  return { totalCap: total, serviceCap, kitchenCap };
};

const getVnNowParts = (now = new Date()) => {
  const vnStr = now.toLocaleString('sv-SE', { timeZone: 'Asia/Ho_Chi_Minh' });
  const [datePart, timePart] = vnStr.split(' ');
  const [y, m, d] = datePart.split('-').map(Number);
  const utcDate = new Date(Date.UTC(y, m - 1, d));
  const dayOfWeek = utcDate.getUTCDay();
  return { datePart, timePart, timeHHmm: timePart.slice(0, 5), dayOfWeek, utcDate, now };
};

const addDaysStr = (utcDate, offsetDays) => {
  const d = new Date(utcDate.getTime() + offsetDays * 86400000);
  return d.toISOString().slice(0, 10);
};

const getIsoWeekRange = (dateStr) => {
  const [y, m, d] = String(dateStr).split('-').map(Number);
  const utc = new Date(Date.UTC(y, m - 1, d));
  const dow = utc.getUTCDay(); // 0=Sun..6=Sat
  const offsetToMon = dow === 0 ? -6 : 1 - dow;
  const mon = new Date(utc.getTime() + offsetToMon * 86400000);
  const days = [];
  for (let i = 0; i < 7; i++) {
    days.push(addDaysStr(mon, i));
  }
  return { weekStart: days[0], weekEnd: days[6], days };
};

const normalizeTimeHHmmss = (t) => {
  if (!t) return null;
  const s = String(t).trim();
  if (/^\d{2}:\d{2}:\d{2}$/.test(s)) return s;
  if (/^\d{2}:\d{2}$/.test(s)) return `${s}:00`;
  return null;
};

const parseShiftWindow = (workDateStr, startTimeStr, endTimeStr) => {
  const startNorm = normalizeTimeHHmmss(startTimeStr);
  const endNorm = normalizeTimeHHmmss(endTimeStr);
  if (!workDateStr || !startNorm || !endNorm) return null;
  const start = new Date(`${workDateStr}T${startNorm}+07:00`);
  let end = new Date(`${workDateStr}T${endNorm}+07:00`);
  if (Number.isNaN(start.getTime()) || Number.isNaN(end.getTime())) return null;
  if (end.getTime() <= start.getTime()) {
    end = new Date(end.getTime() + 24 * 60 * 60 * 1000);
  }
  return { start, end };
};

const toDateObj = (val) => {
  if (!val) return null;
  if (val instanceof Date) return Number.isNaN(val.getTime()) ? null : val;
  const raw = String(val).trim();
  // Support 'YYYY-MM-DD HH:mm:ss' in VN timezone
  const normalized = /^\d{4}-\d{2}-\d{2} \d{2}:\d{2}/.test(raw)
    ? `${raw.replace(' ', 'T')}${raw.length === 16 ? ':00' : ''}+07:00`
    : raw;
  const d = new Date(normalized);
  return Number.isNaN(d.getTime()) ? null : d;
};

const computeLateMinutes = (checkInVal, workDateStr, startTimeStr, endTimeStr = '23:59:00', graceMinutes = GRACE_MINUTES) => {
  const checkInDate = toDateObj(checkInVal);
  const win = parseShiftWindow(workDateStr, startTimeStr, endTimeStr || '23:59:00');
  if (!checkInDate || !win) return 0;
  const diffMin = Math.floor((checkInDate.getTime() - win.start.getTime()) / 60000);
  return diffMin > graceMinutes ? diffMin : 0;
};

const computeEarlyLeaveMinutes = (checkOutVal, workDateStr, startTimeStr, endTimeStr, graceMinutes = GRACE_MINUTES) => {
  const checkOutDate = toDateObj(checkOutVal);
  const win = parseShiftWindow(workDateStr, startTimeStr, endTimeStr);
  if (!checkOutDate || !win) return 0;
  const diffMin = Math.floor((win.end.getTime() - checkOutDate.getTime()) / 60000);
  return diffMin > graceMinutes ? diffMin : 0;
};

const evaluateCheckInWindow = (
  nowVal,
  workDateStr,
  startTimeStr,
  endTimeStr,
  earlyMinutes = EARLY_CHECKIN_MINUTES
) => {
  const nowDate = toDateObj(nowVal) || new Date();
  const win = parseShiftWindow(workDateStr, startTimeStr, endTimeStr);
  if (!win) return { allowed: true, code: 'OK' };

  const earliestMs = win.start.getTime() - earlyMinutes * 60000;
  const earliestHHmm = new Date(earliestMs)
    .toLocaleString('sv-SE', { timeZone: 'Asia/Ho_Chi_Minh' })
    .slice(11, 16);
  const startHHmm = String(startTimeStr || '').slice(0, 5);
  const endHHmm = String(endTimeStr || '').slice(0, 5);

  if (nowDate.getTime() < earliestMs) {
    return {
      allowed: false,
      code: 'TOO_EARLY',
      earliestHHmm,
      startHHmm,
      endHHmm,
      minutesUntilOpen: Math.ceil((earliestMs - nowDate.getTime()) / 60000),
    };
  }
  if (nowDate.getTime() > win.end.getTime()) {
    return {
      allowed: false,
      code: 'SHIFT_ENDED',
      earliestHHmm,
      startHHmm,
      endHHmm,
      minutesUntilOpen: 0,
    };
  }
  return {
    allowed: true,
    code: 'OK',
    earliestHHmm,
    startHHmm,
    endHHmm,
    minutesUntilOpen: 0,
  };
};

// ── Capacity & Registration Window ──────────────────────────────
const getDailyCapacityConfig = async (restaurantId = 1) => {
  await attendanceModel.ensureDailyCapacityColumns();
  const r = await attendanceModel.findDailyCapacityConfig(restaurantId);
  const maxStaffPerDay = Number(r.maxStaffPerDay ?? 12);
  const caps = computeRoleCaps(maxStaffPerDay);
  return {
    minStaffPerDay: Number(r.minStaffPerDay ?? 5),
    maxStaffPerDay,
    serviceCapPerDay: caps.serviceCap,
    kitchenCapPerDay: caps.kitchenCap,
    minDaysPerWeek: Number(r.minDaysPerWeek ?? 4),
    mondayOnly: Number(r.mondayOnly ?? 1) === 1,
    openStart: String(r.openStart || '06:00'),
    openEnd: String(r.openEnd || '12:00'),
    forceOpen: Number(r.forceOpen ?? 0) === 1,
  };
};

const updateDailyCapacityConfig = async (
  { minStaffPerDay, maxStaffPerDay, minDaysPerWeek, mondayOnly, openStart, openEnd, forceOpen },
  actorUser
) => {
  await attendanceModel.ensureDailyCapacityColumns();
  const restaurantId = actorUser.restaurantId || 1;
  const current = await getDailyCapacityConfig(restaurantId);
  const minVal = minStaffPerDay !== undefined ? parseInt(minStaffPerDay, 10) : current.minStaffPerDay;
  const maxVal = maxStaffPerDay !== undefined ? parseInt(maxStaffPerDay, 10) : current.maxStaffPerDay;
  const minDaysVal = minDaysPerWeek !== undefined ? parseInt(minDaysPerWeek, 10) : current.minDaysPerWeek;

  if (!Number.isFinite(minVal) || !Number.isFinite(maxVal) || minVal < 1 || maxVal < minVal || maxVal > 100) {
    throw Object.assign(new Error('Định mức nhân viên/ngày không hợp lệ (1 <= Tối thiểu <= Tối đa <= 100).'), { statusCode: 400 });
  }
  if (!Number.isFinite(minDaysVal) || minDaysVal < 0 || minDaysVal > 7) {
    throw Object.assign(new Error('Số ngày làm tối thiểu mỗi tuần phải nằm trong khoảng 0 đến 7 ngày.'), { statusCode: 400 });
  }

  const nextMondayOnly = mondayOnly !== undefined ? (mondayOnly ? 1 : 0) : (current.mondayOnly ? 1 : 0);
  const nextForceOpen = forceOpen !== undefined ? (forceOpen ? 1 : 0) : (current.forceOpen ? 1 : 0);
  const nextOpenStart = /^\d{2}:\d{2}$/.test(String(openStart || '')) ? String(openStart) : current.openStart;
  const nextOpenEnd = /^\d{2}:\d{2}$/.test(String(openEnd || '')) ? String(openEnd) : current.openEnd;

  await attendanceModel.updateDailyCapacityConfig(restaurantId, {
    minStaffPerDay: minVal,
    maxStaffPerDay: maxVal,
    minDaysPerWeek: minDaysVal,
    mondayOnly: nextMondayOnly,
    openStart: nextOpenStart,
    openEnd: nextOpenEnd,
    forceOpen: nextForceOpen,
  });

  await activityLogService.logStaffAction(actorUser, {
    entityType: 'Attendance',
    entityId: restaurantId,
    action: 'SHIFT_CAPACITY_UPDATE',
    severity: LOG_SEVERITY.INFO,
    description: `Cập nhật định mức nhân sự (${minVal}-${maxVal} NV/ngày, tối thiểu ${minDaysVal} ngày/tuần) & cổng đăng ký ca (${nextMondayOnly ? `Sáng T2 ${nextOpenStart}-${nextOpenEnd}` : 'Mọi ngày'}${nextForceOpen ? ', đang mở Demo' : ''}).`,
  });

  const caps = computeRoleCaps(maxVal);
  return {
    minStaffPerDay: minVal,
    maxStaffPerDay: maxVal,
    serviceCapPerDay: caps.serviceCap,
    kitchenCapPerDay: caps.kitchenCap,
    minDaysPerWeek: minDaysVal,
    mondayOnly: nextMondayOnly === 1,
    openStart: nextOpenStart,
    openEnd: nextOpenEnd,
    forceOpen: nextForceOpen === 1,
  };
};

const getRegistrationWindowStatus = async (restaurantId = 1) => {
  const cfg = await getDailyCapacityConfig(restaurantId);
  const { datePart, timeHHmm, dayOfWeek, utcDate } = getVnNowParts();
  const daysToThisSunday = dayOfWeek === 0 ? 0 : 7 - dayOfWeek;
  const thisWeek = getIsoWeekRange(datePart);
  const nextWeekMonday = addDaysStr(utcDate, daysToThisSunday + 1);
  const nextWeek = getIsoWeekRange(nextWeekMonday);
  const maxDate = nextWeek.weekEnd;
  const isMondayMorning = dayOfWeek === 1 && timeHHmm >= cfg.openStart && timeHHmm <= cfg.openEnd;
  const isOpen = cfg.forceOpen || !cfg.mondayOnly || isMondayMorning;
  return {
    ...cfg,
    today: datePart,
    currentTime: timeHHmm,
    dayOfWeek,
    minDate: datePart,
    maxDate,
    thisWeekStart: thisWeek.weekStart,
    thisWeekEnd: thisWeek.weekEnd,
    nextWeekStart: nextWeek.weekStart,
    nextWeekEnd: nextWeek.weekEnd,
    isOpen,
    reason: isOpen
      ? (cfg.forceOpen && cfg.mondayOnly && !isMondayMorning ? 'Quản lý đang mở cổng đăng ký ngoài giờ' : 'Cổng đăng ký đang mở')
      : `Cổng đăng ký lịch làm chỉ mở vào Sáng Thứ 2 (${cfg.openStart} – ${cfg.openEnd}) hàng tuần.`,
  };
};

const getCalendarSummary = async (monthStr, actorUser) => {
  const ym = monthStr && /^\d{4}-\d{2}$/.test(monthStr)
    ? monthStr
    : getVnNowParts().datePart.slice(0, 7);
  const windowStatus = await getRegistrationWindowStatus(actorUser.restaurantId || 1);
  const [rows, shiftRows] = await Promise.all([
    attendanceModel.findCalendarSummaryByMonth(ym),
    attendanceModel.findCalendarShiftCountsByMonth(ym),
  ]);

  const byShiftMap = {};
  for (const sr of shiftRows) {
    if (!byShiftMap[sr.workDate]) byShiftMap[sr.workDate] = {};
    byShiftMap[sr.workDate][sr.shiftId] = Number(sr.cnt || 0);
  }

  const days = {};
  for (const r of rows) {
    days[r.workDate] = {
      totalCount: Number(r.totalCount || 0),
      approvedCount: Number(r.approvedCount || 0),
      pendingCount: Number(r.pendingCount || 0),
      cancelRequestedCount: Number(r.cancelRequestedCount || 0),
      kitchenCount: Number(r.kitchenCount || 0),
      waiterCount: Number(r.waiterCount || 0),
      cashierCount: Number(r.cashierCount || 0),
      serviceCount: Number(r.serviceCount || 0),
      byShift: byShiftMap[r.workDate] || {},
    };
  }
  return { month: ym, windowStatus, days };
};

// ── Wi-Fi IPs ───────────────────────────────────────────────────
const getClientIp = (req) => {
  return normalizeIp(req.ip || req.socket?.remoteAddress || '');
};

const listWifiIps = async (restaurantId = 1) => {
  return await attendanceModel.findWifiIpsByRestaurant(restaurantId);
};

const addWifiIp = async ({ label, ipAddress }, actorUser) => {
  const cleanIp = normalizeIp(ipAddress);
  if (!label || !cleanIp) {
    throw Object.assign(new Error('Tên điểm mạng và địa chỉ IP là bắt buộc.'), { statusCode: 400 });
  }
  let wifiIpId;
  try {
    wifiIpId = await attendanceModel.insertWifiIp({
      restaurantId: actorUser.restaurantId || 1,
      label: String(label).trim(),
      ipAddress: cleanIp,
      createdBy: actorUser.staffId,
    });
  } catch (err) {
    if (err.code === 'ER_DUP_ENTRY') {
      throw Object.assign(new Error(`Địa chỉ IP "${cleanIp}" đã tồn tại trong danh sách Wi-Fi hợp lệ.`), { statusCode: 409 });
    }
    throw err;
  }
  await activityLogService.logStaffAction(actorUser, {
    entityType: 'WifiIP',
    entityId: wifiIpId,
    action: 'WIFI_IP_ADD',
    severity: LOG_SEVERITY.WARNING,
    description: `Thêm IP Wi-Fi chấm công "${label}" (${cleanIp}).`,
  });
  return { wifiIpId, label, ipAddress: cleanIp };
};

const updateWifiIp = async (wifiIpId, { label, ipAddress, isActive }, actorUser) => {
  const cleanIp = ipAddress !== undefined ? normalizeIp(ipAddress) : null;
  await attendanceModel.updateWifiIpById(wifiIpId, {
    label: label ? String(label).trim() : null,
    ipAddress: cleanIp,
    isActive: isActive !== undefined ? (isActive ? 1 : 0) : null,
  });
  await activityLogService.logStaffAction(actorUser, {
    entityType: 'WifiIP',
    entityId: Number(wifiIpId),
    action: 'WIFI_IP_UPDATE',
    severity: LOG_SEVERITY.WARNING,
    description: `Cập nhật cấu hình IP Wi-Fi #${wifiIpId}.`,
  });
  return { wifiIpId: Number(wifiIpId) };
};

const deleteWifiIp = async (wifiIpId) => {
  await attendanceModel.deleteWifiIpById(wifiIpId);
};

const verifyAllowedIp = async (clientIp, restaurantId = 1) => {
  const rows = await attendanceModel.findActiveWifiIpsByRestaurant(restaurantId);
  const matched = rows.find((r) => normalizeIp(r.IPAddress) === clientIp);
  if (!matched) {
    const err = new Error(`IP mạng hiện tại (${clientIp || 'không xác định'}) không thuộc Wi-Fi hợp lệ của nhà hàng. Không thể chấm công!`);
    err.statusCode = 403;
    throw err;
  }
  return matched;
};

// ── Overdue Open Attendance Auto-Sweeper (>12h forgot check-out) ─
const sweepOverdueOpenAttendance = async (staffId = null) => {
  try {
    await attendanceModel.ensureDailyCapacityColumns();
    const overdueRows = await attendanceModel.findOverdueOpenAttendance({ hours: OVERDUE_HOURS, staffId });
    if (!overdueRows || overdueRows.length === 0) return [];

    const autoNote = `[Tự động] Quên check-out quá ${OVERDUE_HOURS} giờ — cần Quản lý điều chỉnh giờ ra.`;
    const updatedIds = [];

    for (const row of overdueRows) {
      const affected = await attendanceModel.markAttendanceNeedsAdjustment(row.AttendanceID, autoNote);
      if (affected > 0) {
        updatedIds.push(row.AttendanceID);
        await attendanceModel.insertAttendanceHistory({
          attendanceId: row.AttendanceID,
          changedBy: row.StaffID,
          action: 'AUTO_NEEDS_ADJUSTMENT',
          reason: autoNote,
          oldValue: JSON.stringify({ status: 'PENDING', checkOutTime: null }),
          newValue: JSON.stringify({ status: 'NEEDS_ADJUSTMENT' }),
          ipAddress: 'SYSTEM',
        });
        await notificationService.createNotification({
          targetRole: 'RestaurantAdmin',
          type: 'ATTENDANCE_OVERDUE',
          title: 'Cảnh báo nhân viên quên Check-out (>12 giờ)',
          message: `${row.StaffName} có ca ngày ${row.WorkDateStr} mở quá ${OVERDUE_HOURS} giờ chưa check-out. Hệ thống đã chuyển sang NEEDS_ADJUSTMENT để quản lý điều chỉnh.`,
          referenceType: 'Attendance',
          referenceId: row.AttendanceID,
        });
      }
    }
    return updatedIds;
  } catch (err) {
    console.error('[ATTENDANCE] sweepOverdueOpenAttendance error:', err.message);
    return [];
  }
};

let overdueJobTimer = null;
const startOverdueAttendanceJob = (intervalMs = 10 * 60 * 1000) => {
  if (overdueJobTimer) return overdueJobTimer;
  sweepOverdueOpenAttendance();
  overdueJobTimer = setInterval(() => {
    sweepOverdueOpenAttendance();
  }, intervalMs);
  if (typeof overdueJobTimer.unref === 'function') {
    overdueJobTimer.unref();
  }
  return overdueJobTimer;
};

// ── Check-in / Check-out ────────────────────────────────────────
const findApplicableApprovedShiftNow = async (staffId, now = new Date()) => {
  const { datePart, timeHHmm, utcDate } = getVnNowParts(now);

  // Nếu đang trong khung rạng sáng (<06:00), ưu tiên ca qua đêm của ngày hôm qua đang còn hiệu lực (VD: 22:00 - 01:00)
  if (timeHHmm < '06:00') {
    const yesterdayStr = addDaysStr(utcDate, -1);
    const prevShift = await attendanceModel.findApprovedShiftForStaffOnDate(staffId, yesterdayStr);
    if (prevShift && String(prevShift.EndTime) <= String(prevShift.StartTime)) {
      const win = parseShiftWindow(yesterdayStr, prevShift.StartTime, prevShift.EndTime);
      if (win && win.end.getTime() >= now.getTime()) {
        return prevShift;
      }
    }
  }

  const todayShift = await attendanceModel.findApprovedShiftForStaffOnDate(staffId, datePart);
  if (todayShift) return todayShift;
  return null;
};

const checkIn = async (req, actorUser) => {
  await attendanceModel.ensureDailyCapacityColumns();
  await sweepOverdueOpenAttendance(actorUser.staffId);

  const clientIp = getClientIp(req);
  await verifyAllowedIp(clientIp, actorUser.restaurantId || 1);

  const openRows = await attendanceModel.findOpenAttendanceByStaff(actorUser.staffId);
  if (openRows.length > 0) {
    throw Object.assign(new Error('Bạn đang trong ca làm việc (đã check-in và chưa check-out).'), { statusCode: 409 });
  }

  const now = new Date();
  const { datePart } = getVnNowParts(now);
  const todayShift = await findApplicableApprovedShiftNow(actorUser.staffId, now);

  // Bắt buộc có ca APPROVED hôm nay đối với Waiter, Cashier, Kitchen; riêng RestaurantAdmin được miễn
  if (!todayShift && actorUser.roleCode !== 'RestaurantAdmin') {
    throw Object.assign(
      new Error('Bạn chưa có lịch ca được Quản lý duyệt (APPROVED) cho hôm nay nên không thể Check-in. Vui lòng kiểm tra lịch làm hoặc liên hệ Quản lý.'),
      { statusCode: 403 }
    );
  }

  const assignedAreaId = todayShift?.AssignedAreaID || null;
  const shiftId = todayShift?.ShiftID || null;
  const workDateStr = todayShift?.WorkDateStr || datePart;

  // Chặn Check-in quá sớm (chỉ cho phép sớm tối đa 30 phút trước giờ vào ca) hoặc sau khi ca đã kết thúc
  if (todayShift && actorUser.roleCode !== 'RestaurantAdmin') {
    const checkWin = evaluateCheckInWindow(now, workDateStr, todayShift.StartTime, todayShift.EndTime, EARLY_CHECKIN_MINUTES);
    if (!checkWin.allowed) {
      if (checkWin.code === 'TOO_EARLY') {
        throw Object.assign(
          new Error(
            `Chưa đến giờ vào ca! Ca "${todayShift.ShiftName}" bắt đầu lúc ${checkWin.startHHmm}, bạn chỉ có thể Check-in từ ${checkWin.earliestHHmm} (sớm tối đa ${EARLY_CHECKIN_MINUTES} phút).`
          ),
          { statusCode: 403 }
        );
      }
      throw Object.assign(
        new Error(
          `Ca "${todayShift.ShiftName}" đã kết thúc lúc ${checkWin.endHHmm}, không thể Check-in. Vui lòng liên hệ Quản lý nếu bạn quên chấm công.`
        ),
        { statusCode: 403 }
      );
    }
  }

  const lateMinutes = todayShift
    ? computeLateMinutes(now, workDateStr, todayShift.StartTime, todayShift.EndTime, GRACE_MINUTES)
    : 0;

  const attendanceId = await attendanceModel.insertAttendanceCheckIn({
    staffId: actorUser.staffId,
    assignedAreaId,
    shiftId,
    workDateStr,
    checkInIp: clientIp,
    lateMinutes,
    note: req.body?.note ? String(req.body.note).trim() : null,
  });

  await attendanceModel.insertAttendanceHistory({
    attendanceId,
    changedBy: actorUser.staffId,
    action: 'CHECK_IN',
    reason: lateMinutes > 0
      ? `Nhân viên check-in ca làm việc (đi trễ ${lateMinutes} phút)`
      : 'Nhân viên check-in ca làm việc đúng giờ',
    newValue: JSON.stringify({ checkInIP: clientIp, lateMinutes, shiftId }),
    ipAddress: clientIp,
  });

  await activityLogService.logStaffAction(actorUser, {
    entityType: 'Attendance',
    entityId: attendanceId,
    action: 'ATTENDANCE_CHECK_IN',
    severity: lateMinutes > 0 ? LOG_SEVERITY.WARNING : LOG_SEVERITY.INFO,
    description: `Check-in ca làm việc${lateMinutes > 0 ? ` (đi trễ ${lateMinutes} phút)` : ''} (IP: ${clientIp}).`,
  });

  return {
    attendanceId,
    checkInIP: clientIp,
    status: ATTENDANCE_STATUS.PENDING,
    lateMinutes,
    shiftName: todayShift?.ShiftName || null,
  };
};

const checkOut = async (req, actorUser) => {
  await attendanceModel.ensureDailyCapacityColumns();
  const clientIp = getClientIp(req);
  await verifyAllowedIp(clientIp, actorUser.restaurantId || 1);

  const openRows = await attendanceModel.findOpenAttendanceByStaff(actorUser.staffId);
  if (openRows.length === 0) {
    throw Object.assign(new Error('Không tìm thấy ca làm việc đang mở để check-out.'), { statusCode: 409 });
  }

  const att = openRows[0];
  const now = new Date();
  const earlyLeaveMinutes = att.StartTime && att.EndTime
    ? computeEarlyLeaveMinutes(now, att.WorkDateStr, att.StartTime, att.EndTime, GRACE_MINUTES)
    : 0;

  await attendanceModel.updateAttendanceCheckOut(att.AttendanceID, clientIp, earlyLeaveMinutes);

  const updated = await attendanceModel.findAttendanceSummaryById(att.AttendanceID);
  const totalMinutes = updated?.TotalMinutes || 0;

  await attendanceModel.insertAttendanceHistory({
    attendanceId: att.AttendanceID,
    changedBy: actorUser.staffId,
    action: 'CHECK_OUT',
    reason: earlyLeaveMinutes > 0
      ? `Nhân viên check-out kết thúc ca (về sớm ${earlyLeaveMinutes} phút)`
      : 'Nhân viên check-out kết thúc ca',
    newValue: JSON.stringify({ checkOutIP: clientIp, totalMinutes, earlyLeaveMinutes }),
    ipAddress: clientIp,
  });

  await activityLogService.logStaffAction(actorUser, {
    entityType: 'Attendance',
    entityId: att.AttendanceID,
    action: 'ATTENDANCE_CHECK_OUT',
    severity: earlyLeaveMinutes > 0 ? LOG_SEVERITY.WARNING : LOG_SEVERITY.INFO,
    description: `Check-out ca làm việc (${totalMinutes} phút${earlyLeaveMinutes > 0 ? `, về sớm ${earlyLeaveMinutes} phút` : ''}, IP: ${clientIp}).`,
  });

  return { attendanceId: att.AttendanceID, checkOutIP: clientIp, totalMinutes, earlyLeaveMinutes };
};

const getMyAttendance = async (actorUser) => {
  await attendanceModel.ensureDailyCapacityColumns();
  await sweepOverdueOpenAttendance(actorUser.staffId);
  const now = new Date();
  const [rows, activeShift] = await Promise.all([
    attendanceModel.findMyAttendanceRecords(actorUser.staffId),
    findApplicableApprovedShiftNow(actorUser.staffId, now),
  ]);
  const totalMinutes = rows.reduce((sum, r) => sum + Number(r.TotalMinutes || 0), 0);
  const checkInWindow = activeShift
    ? evaluateCheckInWindow(now, activeShift.WorkDateStr, activeShift.StartTime, activeShift.EndTime, EARLY_CHECKIN_MINUTES)
    : null;
  return {
    records: rows,
    totalMinutes,
    totalHours: Math.round((totalMinutes / 60) * 100) / 100,
    earlyCheckInMinutes: EARLY_CHECKIN_MINUTES,
    activeShift: activeShift
      ? {
          registrationId: activeShift.RegistrationID,
          shiftId: activeShift.ShiftID,
          shiftName: activeShift.ShiftName,
          workDateStr: activeShift.WorkDateStr,
          startTime: activeShift.StartTime,
          endTime: activeShift.EndTime,
          assignedAreaName: activeShift.AssignedAreaName,
          checkInWindow,
        }
      : null,
  };
};

const listAttendance = async (filters = {}) => {
  await attendanceModel.ensureDailyCapacityColumns();
  await sweepOverdueOpenAttendance();
  return await attendanceModel.findAllAttendanceRecords(filters);
};

const reviewAttendance = async (attendanceId, { status, note = '', reviewNote = '' }, actorUser, req) => {
  const valid = [ATTENDANCE_STATUS.CONFIRMED, ATTENDANCE_STATUS.REJECTED, ATTENDANCE_STATUS.NEEDS_ADJUSTMENT];
  if (!valid.includes(status)) {
    throw Object.assign(new Error('Trạng thái duyệt chấm công không hợp lệ.'), { statusCode: 400 });
  }

  const current = await attendanceModel.findAttendanceById(attendanceId);
  if (!current) throw Object.assign(new Error('Không tìm thấy bản ghi chấm công.'), { statusCode: 404 });

  const finalNote = note || reviewNote || '';
  await attendanceModel.updateAttendanceReview(attendanceId, {
    status,
    note: finalNote,
    reviewedBy: actorUser.staffId,
  });

  await activityLogService.logStaffAction(actorUser, {
    entityType: 'Attendance',
    entityId: Number(attendanceId),
    action: 'ATTENDANCE_REVIEW',
    severity: status === ATTENDANCE_STATUS.REJECTED ? LOG_SEVERITY.WARNING : LOG_SEVERITY.INFO,
    description: `${status === ATTENDANCE_STATUS.CONFIRMED ? 'Xác nhận' : status === ATTENDANCE_STATUS.REJECTED ? 'Từ chối' : 'Yêu cầu điều chỉnh'} chấm công #${attendanceId}.`,
    oldValue: { status: current.Status },
    newValue: { status, note: finalNote },
  });

  await attendanceModel.insertAttendanceHistory({
    attendanceId,
    changedBy: actorUser.staffId,
    action: 'REVIEW',
    reason: finalNote || `Chuyển trạng thái sang ${status}`,
    oldValue: JSON.stringify({ status: current.Status }),
    newValue: JSON.stringify({ status }),
    ipAddress: getClientIp(req),
  });
  return { attendanceId: Number(attendanceId), status };
};

const adjustAttendance = async (attendanceId, { checkInTime, checkOutTime, reason, note }, actorUser, req) => {
  await attendanceModel.ensureDailyCapacityColumns();
  if (!reason || String(reason).trim().length < 3) {
    throw Object.assign(new Error('Bắt buộc nhập lý do khi điều chỉnh giờ chấm công.'), { statusCode: 400 });
  }
  const current = await attendanceModel.findAttendanceById(attendanceId);
  if (!current) throw Object.assign(new Error('Không tìm thấy bản ghi chấm công.'), { statusCode: 404 });

  const nextIn = checkInTime || current.CheckInTime;
  const nextOut = checkOutTime || current.CheckOutTime;

  const lateMinutes = current.StartTime
    ? computeLateMinutes(nextIn, current.WorkDateStr, current.StartTime, current.EndTime, GRACE_MINUTES)
    : Number(current.LateMinutes || 0);
  const earlyLeaveMinutes = nextOut && current.StartTime && current.EndTime
    ? computeEarlyLeaveMinutes(nextOut, current.WorkDateStr, current.StartTime, current.EndTime, GRACE_MINUTES)
    : 0;

  await attendanceModel.updateAttendanceAdjustment(attendanceId, {
    checkInTime: nextIn,
    checkOutTime: nextOut,
    lateMinutes,
    earlyLeaveMinutes,
    note: note || reason,
    reviewedBy: actorUser.staffId,
  });

  await attendanceModel.insertAttendanceHistory({
    attendanceId,
    changedBy: actorUser.staffId,
    action: 'ADJUST',
    reason: String(reason).trim(),
    oldValue: JSON.stringify({
      checkInTime: current.CheckInTime,
      checkOutTime: current.CheckOutTime,
      status: current.Status,
    }),
    newValue: JSON.stringify({
      checkInTime: nextIn,
      checkOutTime: nextOut,
      lateMinutes,
      earlyLeaveMinutes,
      status: 'ADJUSTED',
    }),
    ipAddress: getClientIp(req),
  });

  await activityLogService.logStaffAction(actorUser, {
    entityType: 'Attendance',
    entityId: Number(attendanceId),
    action: 'ATTENDANCE_ADJUST',
    severity: LOG_SEVERITY.WARNING,
    description: `Điều chỉnh giờ công #${attendanceId}: ${reason}`,
  });

  return { attendanceId: Number(attendanceId), status: ATTENDANCE_STATUS.ADJUSTED, lateMinutes, earlyLeaveMinutes };
};

const getAttendanceHistory = async (attendanceId) => {
  return await attendanceModel.findAttendanceHistoryById(attendanceId);
};

// ── Shifts & Registrations ──────────────────────────────────────
const listShifts = async (actorUser = null) => {
  await attendanceModel.ensureStandardWorkShifts(STANDARD_WORK_SHIFTS);
  return await attendanceModel.findActiveWorkShifts(actorUser?.roleCode);
};

const listRegistrations = async ({ workDate = null, status = null } = {}, actorUser) => {
  await attendanceModel.ensureDailyCapacityColumns();
  const isAdmin = actorUser.roleCode === 'RestaurantAdmin';
  return await attendanceModel.findShiftRegistrations({
    staffId: isAdmin ? null : actorUser.staffId,
    workDate,
    status,
  });
};

const registerShift = async ({ entries, shiftId, workDate, workDates, assignedAreaId = null, note = null }, actorUser) => {
  await attendanceModel.ensureDailyCapacityColumns();
  await attendanceModel.ensureStandardWorkShifts(STANDARD_WORK_SHIFTS);

  let normalizedEntries = [];
  if (Array.isArray(entries) && entries.length > 0) {
    normalizedEntries = entries.map((e) => ({
      workDate: String(e.workDate || '').trim(),
      shiftId: Number(e.shiftId),
      assignedAreaId: actorUser.roleCode === 'Kitchen' ? null : (e.assignedAreaId ? Number(e.assignedAreaId) : null),
      note: e.note ? String(e.note).trim() : null,
    }));
  } else {
    const rawDates = Array.isArray(workDates) && workDates.length > 0
      ? workDates
      : (workDate ? [workDate] : []);
    normalizedEntries = [...new Set(rawDates.map((d) => String(d).trim()).filter(Boolean))].map((d) => ({
      workDate: d,
      shiftId: Number(shiftId),
      assignedAreaId: actorUser.roleCode === 'Kitchen' ? null : (assignedAreaId ? Number(assignedAreaId) : null),
      note: note ? String(note).trim() : null,
    }));
  }

  if (normalizedEntries.length === 0 || normalizedEntries.some((e) => !e.shiftId || !/^\d{4}-\d{2}-\d{2}$/.test(e.workDate))) {
    throw Object.assign(new Error('Vui lòng chọn đầy đủ ngày làm và khung ca cho từng ngày trước khi gửi.'), { statusCode: 400 });
  }
  if (normalizedEntries.length > 14) {
    throw Object.assign(new Error('Mỗi lượt gửi đăng ký tối đa 14 ngày.'), { statusCode: 400 });
  }

  // Chặn đăng ký trùng ngày / chồng khung giờ trong cùng 1 lượt gửi (mỗi ngày chỉ 1 ca)
  const seenDates = new Set();
  for (const e of normalizedEntries) {
    if (seenDates.has(e.workDate)) {
      throw Object.assign(
        new Error(`Ngày ${e.workDate} bị chọn nhiều hơn 1 khung ca (chồng giờ làm). Mỗi ngày chỉ được đăng ký 1 khung ca.`),
        { statusCode: 400 }
      );
    }
    seenDates.add(e.workDate);
  }

  const windowStatus = await getRegistrationWindowStatus(actorUser.restaurantId || 1);
  if (!windowStatus.isOpen) {
    throw Object.assign(new Error(windowStatus.reason), { statusCode: 403 });
  }

  const { datePart: todayStr, timeHHmm } = getVnNowParts();
  const roleShifts = await attendanceModel.findActiveWorkShifts(actorUser.roleCode);
  const roleShiftMap = new Map(roleShifts.map((s) => [Number(s.ShiftID), s]));
  const roleGroup = actorUser.roleCode === 'Kitchen' ? 'Kitchen' : 'Service';
  const roleGroupCap = roleGroup === 'Kitchen' ? windowStatus.kitchenCapPerDay : windowStatus.serviceCapPerDay;

  for (const e of normalizedEntries) {
    if (e.workDate < windowStatus.minDate || e.workDate > windowStatus.maxDate) {
      throw Object.assign(
        new Error(`Ngày ${e.workDate} nằm ngoài phạm vi mở đăng ký (${windowStatus.minDate} đến ${windowStatus.maxDate}).`),
        { statusCode: 400 }
      );
    }
    const shiftObj = roleShiftMap.get(Number(e.shiftId));
    if (!shiftObj) {
      throw Object.assign(
        new Error(`Khung ca #${e.shiftId} không tồn tại hoặc không thuộc bộ phận của bạn.`),
        { statusCode: 400 }
      );
    }
    // Chặn đăng ký ca đã quá giờ bắt đầu của ngày hôm nay
    const shiftStartHHmm = String(shiftObj.StartTime || '').slice(0, 5);
    if (e.workDate === todayStr && shiftStartHHmm && timeHHmm >= shiftStartHHmm) {
      throw Object.assign(
        new Error(`Khung ca "${shiftObj.Name}" ngày hôm nay đã qua giờ bắt đầu (${shiftStartHHmm}), không thể đăng ký.`),
        { statusCode: 400 }
      );
    }
  }

  // Kiểm tra định mức MinDaysPerWeek độc lập theo từng tuần (T2 -> CN), có co giãn theo số ngày còn slot trống
  if (actorUser.roleCode !== 'RestaurantAdmin' && windowStatus.minDaysPerWeek > 0) {
    const entriesByWeek = new Map();
    for (const e of normalizedEntries) {
      const wk = getIsoWeekRange(e.workDate);
      if (!entriesByWeek.has(wk.weekStart)) {
        entriesByWeek.set(wk.weekStart, { ...wk, dates: new Set() });
      }
      entriesByWeek.get(wk.weekStart).dates.add(e.workDate);
    }

    const hasUnstartedShiftToday = roleShifts.some((s) => String(s.StartTime || '').slice(0, 5) > timeHHmm);

    for (const wk of entriesByWeek.values()) {
      const [existingRegs, rangeCounts] = await Promise.all([
        attendanceModel.findActiveRegistrationsForStaffInRange(actorUser.staffId, wk.weekStart, wk.weekEnd),
        attendanceModel.findCalendarCountsInRange(wk.weekStart, wk.weekEnd, actorUser.staffId),
      ]);
      const existingDateSet = new Set(existingRegs.map((r) => r.workDate));
      const countMap = new Map(rangeCounts.map((c) => [c.workDate, c]));

      const combinedDates = new Set([...existingDateSet, ...wk.dates]);
      let availableOpenDaysInWeek = 0;

      for (const dayStr of wk.days) {
        if (existingDateSet.has(dayStr)) {
          availableOpenDaysInWeek += 1;
          continue;
        }
        if (dayStr < windowStatus.minDate || dayStr > windowStatus.maxDate) continue;
        if (dayStr === todayStr && !hasUnstartedShiftToday) continue;

        const c = countMap.get(dayStr);
        const groupCnt = roleGroup === 'Kitchen' ? Number(c?.kitchenCount || 0) : Number(c?.serviceCount || 0);
        const totalCnt = Number(c?.totalCount || 0);
        if (groupCnt < roleGroupCap && totalCnt < windowStatus.maxStaffPerDay) {
          availableOpenDaysInWeek += 1;
        }
      }

      const effectiveMin = Math.min(windowStatus.minDaysPerWeek, availableOpenDaysInWeek);
      if (combinedDates.size < effectiveMin) {
        const missing = effectiveMin - combinedDates.size;
        throw Object.assign(
          new Error(
            `Tuần ${wk.weekStart} → ${wk.weekEnd} yêu cầu tối thiểu ${effectiveMin} ngày làm (hiện có ${combinedDates.size}/${effectiveMin} ngày). Vui lòng chọn thêm ít nhất ${missing} ngày nữa.`
          ),
          { statusCode: 400 }
        );
      }
    }
  }

  const conn = await pool.getConnection();
  const insertedIds = [];
  try {
    await conn.beginTransaction();
    for (const e of normalizedEntries) {
      // Chặn đăng ký nếu nhân viên đã có ca đang chờ duyệt/đã duyệt cùng ngày
      const existingToday = await attendanceModel.findStaffActiveRegistrationOnDate(actorUser.staffId, e.workDate, null, conn);
      if (existingToday) {
        throw Object.assign(
          new Error(`Ngày ${e.workDate} bạn đã có lịch đăng ký ca khác (${existingToday.Status}). Mỗi ngày chỉ được đăng ký 1 ca làm.`),
          { statusCode: 409 }
        );
      }

      const { groupCount, totalCount } = await attendanceModel.countRegisteredStaffOnDateByRoleGroupExcluding(
        e.workDate,
        roleGroup,
        actorUser.staffId,
        conn
      );
      if (groupCount >= roleGroupCap) {
        const groupLabel = roleGroup === 'Kitchen' ? 'bộ phận Bếp' : 'khối Phục vụ / Thu ngân';
        throw Object.assign(
          new Error(`Ngày ${e.workDate} đã đủ tối đa ${roleGroupCap} nhân sự cho ${groupLabel}.`),
          { statusCode: 409 }
        );
      }
      if (totalCount >= windowStatus.maxStaffPerDay) {
        throw Object.assign(
          new Error(`Ngày ${e.workDate} đã đủ tối đa ${windowStatus.maxStaffPerDay} nhân viên đăng ký.`),
          { statusCode: 409 }
        );
      }

      // Xóa bản ghi cũ bị REJECTED cùng ngày (nếu có) để nhân viên đăng ký bù lại sạch sẽ
      await attendanceModel.deleteRejectedRegistrationsOnDate(actorUser.staffId, e.workDate, conn);

      const insertId = await attendanceModel.insertShiftRegistration(
        {
          staffId: actorUser.staffId,
          shiftId: e.shiftId,
          workDate: e.workDate,
          assignedAreaId: e.assignedAreaId,
          note: e.note,
        },
        conn
      );
      insertedIds.push(insertId);
    }
    await conn.commit();
  } catch (err) {
    await conn.rollback();
    if (err.code === 'ER_DUP_ENTRY') {
      throw Object.assign(new Error('Có ngày và ca bạn đã gửi đăng ký trước đó.'), { statusCode: 409 });
    }
    throw err;
  } finally {
    conn.release();
  }

  const sortedDates = normalizedEntries.map((e) => e.workDate).sort();
  const dateSummary = sortedDates.length === 1
    ? sortedDates[0]
    : `${sortedDates.length} ngày (${sortedDates[0]} → ${sortedDates[sortedDates.length - 1]})`;

  await notificationService.createNotification({
    targetRole: 'RestaurantAdmin',
    type: 'SHIFT_REGISTRATION',
    title: 'Yêu cầu duyệt đăng ký ca tuần mới',
    message: `${actorUser.fullName} đã gửi 1 lượt đăng ký ca (${dateSummary}).`,
    referenceType: 'ShiftRegistration',
    referenceId: insertedIds[0],
  });
  await activityLogService.logStaffAction(actorUser, {
    entityType: 'ShiftRegistration',
    entityId: insertedIds[0],
    action: 'SHIFT_REGISTER',
    severity: LOG_SEVERITY.INFO,
    description: `${actorUser.fullName} gửi yêu cầu duyệt đăng ký ca 1 lượt cho ${dateSummary}.`,
    newValue: { entries: normalizedEntries, insertedCount: insertedIds.length },
  });
  emitToStaff('shift:updated', { type: 'SHIFT_REGISTER', staffId: actorUser.staffId });
  return { registrationId: insertedIds[0], insertedIds, status: 'PENDING' };
};

const cancelOwnRegistration = async (registrationId, actorUser) => {
  await attendanceModel.ensureDailyCapacityColumns();
  const target = await attendanceModel.findRegistrationWithRoleById(registrationId);
  if (!target) {
    throw Object.assign(new Error('Không tìm thấy lượt đăng ký ca.'), { statusCode: 404 });
  }
  if (Number(target.StaffID) !== Number(actorUser.staffId)) {
    throw Object.assign(new Error('Bạn chỉ được hủy lịch đăng ký của chính mình.'), { statusCode: 403 });
  }
  if (target.Status !== 'PENDING') {
    throw Object.assign(
      new Error('Chỉ có thể tự hủy các lịch đang ở trạng thái Chờ duyệt (PENDING). Với ca đã duyệt, hãy gửi yêu cầu xin hủy ca cho Quản lý.'),
      { statusCode: 400 }
    );
  }
  const windowStatus = await getRegistrationWindowStatus(actorUser.restaurantId || 1);
  if (!windowStatus.isOpen) {
    throw Object.assign(new Error('Cổng đăng ký đã đóng, không thể tự hủy lịch. Vui lòng liên hệ Quản lý.'), { statusCode: 403 });
  }

  const affected = await attendanceModel.deleteOwnPendingRegistration(registrationId, actorUser.staffId);
  if (!affected) {
    throw Object.assign(new Error('Không thể hủy lịch đăng ký (trạng thái đã thay đổi).'), { statusCode: 409 });
  }

  await activityLogService.logStaffAction(actorUser, {
    entityType: 'ShiftRegistration',
    entityId: Number(registrationId),
    action: 'SHIFT_REGISTER_CANCEL_SELF',
    severity: LOG_SEVERITY.INFO,
    description: `${actorUser.fullName} tự hủy lịch đăng ký chờ duyệt ngày ${target.WorkDateStr} (${target.ShiftName}).`,
  });
  emitToStaff('shift:updated', { type: 'CANCEL_SELF', registrationId: Number(registrationId) });
  return { registrationId: Number(registrationId), cancelled: true };
};

const requestCancelRegistration = async (registrationId, { reason }, actorUser) => {
  await attendanceModel.ensureDailyCapacityColumns();
  const cleanReason = String(reason || '').trim();
  if (cleanReason.length < 3) {
    throw Object.assign(new Error('Vui lòng nhập lý do xin hủy ca (tối thiểu 3 ký tự).'), { statusCode: 400 });
  }
  const target = await attendanceModel.findRegistrationWithRoleById(registrationId);
  if (!target) {
    throw Object.assign(new Error('Không tìm thấy lượt đăng ký ca.'), { statusCode: 404 });
  }
  if (Number(target.StaffID) !== Number(actorUser.staffId)) {
    throw Object.assign(new Error('Bạn chỉ được gửi yêu cầu cho lịch ca của chính mình.'), { statusCode: 403 });
  }
  if (target.Status !== 'APPROVED') {
    throw Object.assign(new Error('Chỉ có thể gửi yêu cầu xin hủy cho ca đã được duyệt (APPROVED).'), { statusCode: 400 });
  }
  const { datePart: todayStr } = getVnNowParts();
  const daysAhead = computeDaysAhead(todayStr, target.WorkDateStr);
  if (daysAhead < 0) {
    throw Object.assign(new Error('Không thể xin hủy ca của ngày trong quá khứ.'), { statusCode: 400 });
  }
  if (daysAhead < MIN_CANCEL_ADVANCE_DAYS) {
    throw Object.assign(
      new Error(
        `Chỉ được gửi yêu cầu xin hủy đối với ca làm cách ngày hiện tại từ ${MIN_CANCEL_ADVANCE_DAYS} ngày trở lên. Với ca gấp (hôm nay / ngày mai), vui lòng liên hệ trực tiếp Quản lý.`
      ),
      { statusCode: 400 }
    );
  }

  const affected = await attendanceModel.markRegistrationCancelRequested(registrationId, actorUser.staffId, cleanReason);
  if (!affected) {
    throw Object.assign(new Error('Không thể gửi yêu cầu hủy ca.'), { statusCode: 409 });
  }

  await notificationService.createNotification({
    targetRole: 'RestaurantAdmin',
    type: 'SHIFT_CANCEL_REQUEST',
    title: 'Nhân viên gửi yêu cầu xin hủy ca làm',
    message: `${actorUser.fullName} xin hủy ${target.ShiftName} ngày ${target.WorkDateStr}. Lý do: ${cleanReason}`,
    referenceType: 'ShiftRegistration',
    referenceId: Number(registrationId),
  });
  await activityLogService.logStaffAction(actorUser, {
    entityType: 'ShiftRegistration',
    entityId: Number(registrationId),
    action: 'SHIFT_CANCEL_REQUEST',
    severity: LOG_SEVERITY.WARNING,
    description: `${actorUser.fullName} gửi yêu cầu xin hủy ca ngày ${target.WorkDateStr}: ${cleanReason}`,
  });
  emitToStaff('shift:updated', { type: 'CANCEL_REQUESTED', registrationId: Number(registrationId), workDate: target.WorkDateStr });

  return { registrationId: Number(registrationId), status: 'CANCEL_REQUESTED', cancelReason: cleanReason };
};

const requestCancelRegistrationBatch = async ({ registrationIds = [], reason = '' }, actorUser) => {
  await attendanceModel.ensureDailyCapacityColumns();
  const cleanReason = String(reason || '').trim();
  if (cleanReason.length < 3) {
    throw Object.assign(new Error('Vui lòng nhập lý do xin nghỉ / hủy ca (tối thiểu 3 ký tự).'), { statusCode: 400 });
  }
  const uniqueIds = Array.from(new Set((Array.isArray(registrationIds) ? registrationIds : []).map(Number).filter(Boolean)));
  if (uniqueIds.length === 0) {
    throw Object.assign(new Error('Vui lòng chọn ít nhất 1 ca làm để gửi yêu cầu xin hủy.'), { statusCode: 400 });
  }

  const { datePart: todayStr } = getVnNowParts();
  const targets = [];
  for (const id of uniqueIds) {
    const t = await attendanceModel.findRegistrationWithRoleById(id);
    if (!t) throw Object.assign(new Error(`Không tìm thấy ca đăng ký #${id}.`), { statusCode: 404 });
    if (Number(t.StaffID) !== Number(actorUser.staffId)) {
      throw Object.assign(new Error('Bạn chỉ được gửi yêu cầu cho lịch ca của chính mình.'), { statusCode: 403 });
    }
    if (t.Status !== 'APPROVED') {
      throw Object.assign(new Error(`Ca ngày ${t.WorkDateStr} không ở trạng thái Đã duyệt.`), { statusCode: 400 });
    }
    const daysAhead = computeDaysAhead(todayStr, t.WorkDateStr);
    if (daysAhead < MIN_CANCEL_ADVANCE_DAYS) {
      throw Object.assign(
        new Error(
          `Ca ngày ${t.WorkDateStr} cách hôm nay dưới ${MIN_CANCEL_ADVANCE_DAYS} ngày. Chỉ được gửi yêu cầu trên hệ thống cho ca cách hiện tại từ ${MIN_CANCEL_ADVANCE_DAYS} ngày trở lên.`
        ),
        { statusCode: 400 }
      );
    }
    targets.push(t);
  }

  const conn = await pool.getConnection();
  try {
    await conn.beginTransaction();
    for (const t of targets) {
      const affected = await attendanceModel.markRegistrationCancelRequested(t.RegistrationID, actorUser.staffId, cleanReason, conn);
      if (!affected) {
        throw Object.assign(new Error(`Không thể cập nhật yêu cầu hủy cho ca ngày ${t.WorkDateStr}.`), { statusCode: 409 });
      }
    }
    await conn.commit();
  } catch (err) {
    await conn.rollback();
    throw err;
  } finally {
    conn.release();
  }

  const dateList = targets.map((t) => t.WorkDateStr).sort().join(', ');
  await notificationService.createNotification({
    targetRole: 'RestaurantAdmin',
    type: 'SHIFT_CANCEL_REQUEST',
    title: `Nhân viên xin hủy ${targets.length} ca làm sắp tới`,
    message: `${actorUser.fullName} xin hủy ca ngày (${dateList}). Lý do: ${cleanReason}`,
    referenceType: 'ShiftRegistration',
    referenceId: Number(targets[0].RegistrationID),
  });
  await activityLogService.logStaffAction(actorUser, {
    entityType: 'ShiftRegistration',
    entityId: Number(targets[0].RegistrationID),
    action: 'SHIFT_CANCEL_REQUEST_BATCH',
    severity: LOG_SEVERITY.WARNING,
    description: `${actorUser.fullName} gửi yêu cầu xin hủy ${targets.length} ca (${dateList}): ${cleanReason}`,
    newValue: { registrationIds: uniqueIds, reason: cleanReason },
  });
  emitToStaff('shift:updated', { type: 'CANCEL_REQUESTED_BATCH', registrationIds: uniqueIds });

  return { registrationIds: uniqueIds, count: uniqueIds.length, status: 'CANCEL_REQUESTED', cancelReason: cleanReason };
};

const reviewCancelRequest = async (registrationId, { action = 'APPROVE_CANCEL', note = '' }, actorUser) => {
  await attendanceModel.ensureDailyCapacityColumns();
  if (!['APPROVE_CANCEL', 'KEEP_SHIFT'].includes(action)) {
    throw Object.assign(new Error('Hành động xử lý yêu cầu hủy ca không hợp lệ.'), { statusCode: 400 });
  }
  const targetReg = await attendanceModel.findRegistrationWithRoleById(registrationId);
  if (!targetReg) {
    throw Object.assign(new Error('Không tìm thấy lượt đăng ký ca.'), { statusCode: 404 });
  }
  if (targetReg.Status !== 'CANCEL_REQUESTED') {
    throw Object.assign(new Error('Ca làm này hiện không ở trạng thái chờ duyệt hủy.'), { statusCode: 409 });
  }
  const cleanNote = String(note || '').trim();

  if (action === 'APPROVE_CANCEL') {
    const hasAtt = await attendanceModel.hasAttendanceRecordOnDate(targetReg.StaffID, targetReg.WorkDateStr);
    if (hasAtt) {
      throw Object.assign(
        new Error('Nhân viên đã phát sinh bản ghi chấm công trong ngày này, không thể xóa ca làm.'),
        { statusCode: 409 }
      );
    }
    await attendanceModel.deleteRegistrationById(registrationId);

    await notificationService.createNotification({
      targetRole: null,
      targetStaffId: targetReg.StaffID,
      type: 'SHIFT_CANCEL_APPROVED',
      title: 'Yêu cầu xin hủy ca đã được duyệt',
      message: `Quản lý đã xác nhận lý do ("${targetReg.CancelReason || 'Xin nghỉ'}") và xóa ca ${targetReg.ShiftName} ngày ${targetReg.WorkDateStr} khỏi lịch làm của bạn.${cleanNote ? ` Phản hồi: ${cleanNote}` : ''}`,
      referenceType: 'ShiftRegistration',
      referenceId: Number(registrationId),
    });
    await activityLogService.logStaffAction(actorUser, {
      entityType: 'ShiftRegistration',
      entityId: Number(registrationId),
      action: 'SHIFT_CANCEL_APPROVED',
      severity: LOG_SEVERITY.INFO,
      description: `Duyệt yêu cầu xin hủy & xóa ca ngày ${targetReg.WorkDateStr} của ${targetReg.StaffName} (Lý do: ${targetReg.CancelReason || '-'}).`,
      oldValue: { workDate: targetReg.WorkDateStr, shiftName: targetReg.ShiftName, cancelReason: targetReg.CancelReason },
    });
    emitToStaff('shift:updated', { type: 'CANCEL_APPROVED_DELETED', registrationId: Number(registrationId), workDate: targetReg.WorkDateStr });

    return { registrationId: Number(registrationId), deleted: true, workDate: targetReg.WorkDateStr };
  }

  // KEEP_SHIFT: Từ chối yêu cầu hủy, giữ nguyên ca làm đã duyệt
  await attendanceModel.updateShiftRegistrationReview(registrationId, {
    status: 'APPROVED',
    shiftId: targetReg.ShiftID,
    assignedAreaId: targetReg.AssignedAreaID,
    note: cleanNote || targetReg.Note || '',
    reviewedBy: actorUser.staffId,
    clearCancelReason: true,
  });

  await notificationService.createNotification({
    targetRole: null,
    targetStaffId: targetReg.StaffID,
    type: 'SHIFT_CANCEL_REJECTED',
    title: 'Yêu cầu xin hủy ca không được chấp thuận',
    message: `Quản lý không chấp thuận yêu cầu hủy ca ${targetReg.ShiftName} ngày ${targetReg.WorkDateStr} — Lịch làm việc của bạn được giữ nguyên.${cleanNote ? ` Lý do: ${cleanNote}` : ''}`,
    referenceType: 'ShiftRegistration',
    referenceId: Number(registrationId),
  });
  await activityLogService.logStaffAction(actorUser, {
    entityType: 'ShiftRegistration',
    entityId: Number(registrationId),
    action: 'SHIFT_CANCEL_REJECTED',
    severity: LOG_SEVERITY.INFO,
    description: `Từ chối yêu cầu xin hủy ca ngày ${targetReg.WorkDateStr} của ${targetReg.StaffName} — giữ nguyên ca làm.`,
  });
  emitToStaff('shift:updated', { type: 'CANCEL_REJECTED_KEPT', registrationId: Number(registrationId), workDate: targetReg.WorkDateStr });

  return { registrationId: Number(registrationId), deleted: false, status: 'APPROVED' };
};

const adminCancelApprovedShift = async (registrationId, { reason = '' } = {}, actorUser) => {
  await attendanceModel.ensureDailyCapacityColumns();
  const targetReg = await attendanceModel.findRegistrationWithRoleById(registrationId);
  if (!targetReg) {
    throw Object.assign(new Error('Không tìm thấy ca làm cần hủy.'), { statusCode: 404 });
  }
  if (!['APPROVED', 'CANCEL_REQUESTED'].includes(targetReg.Status)) {
    throw Object.assign(new Error('Chỉ dùng chức năng Hủy ca làm cho ca đã được duyệt.'), { statusCode: 400 });
  }
  const hasAtt = await attendanceModel.hasAttendanceRecordOnDate(targetReg.StaffID, targetReg.WorkDateStr);
  if (hasAtt) {
    throw Object.assign(
      new Error('Nhân viên đã phát sinh bản ghi chấm công trong ngày này, không thể xóa ca làm.'),
      { statusCode: 409 }
    );
  }

  const cleanReason = String(reason || '').trim();
  await attendanceModel.deleteRegistrationById(registrationId);

  await notificationService.createNotification({
    targetRole: null,
    targetStaffId: targetReg.StaffID,
    type: 'SHIFT_ADMIN_CANCELLED',
    title: 'Quản lý đã hủy ca làm của bạn',
    message: `Quản lý đã hủy ca ${targetReg.ShiftName} ngày ${targetReg.WorkDateStr} khỏi lịch làm việc.${cleanReason ? ` Lý do: ${cleanReason}` : ''}`,
    referenceType: 'ShiftRegistration',
    referenceId: Number(registrationId),
  });
  await activityLogService.logStaffAction(actorUser, {
    entityType: 'ShiftRegistration',
    entityId: Number(registrationId),
    action: 'SHIFT_ADMIN_CANCEL',
    severity: LOG_SEVERITY.WARNING,
    description: `Quản lý hủy & xóa ca ngày ${targetReg.WorkDateStr} (${targetReg.ShiftName}) của ${targetReg.StaffName}.${cleanReason ? ` Lý do: ${cleanReason}` : ''}`,
    oldValue: { workDate: targetReg.WorkDateStr, shiftName: targetReg.ShiftName, assignedAreaId: targetReg.AssignedAreaID },
  });
  emitToStaff('shift:updated', { type: 'ADMIN_CANCELLED_DELETED', registrationId: Number(registrationId), workDate: targetReg.WorkDateStr });

  return { registrationId: Number(registrationId), deleted: true, workDate: targetReg.WorkDateStr };
};

const getStaffCurrentAssignedAreas = async (staffId) => {
  if (!staffId) return [];
  const { datePart: todayStr } = getVnNowParts();
  const attRows = await attendanceModel.findActiveAttendanceAreasToday(staffId, todayStr);
  if (attRows.length > 0) return attRows;
  return await attendanceModel.findApprovedShiftAreasToday(staffId, todayStr);
};

const assignAndReviewRegistration = async (
  registrationId,
  { status = 'APPROVED', assignedAreaId = null, shiftId = null, forceOverride = false, note = null },
  actorUser
) => {
  await attendanceModel.ensureDailyCapacityColumns();
  if (!['APPROVED', 'REJECTED'].includes(status)) {
    throw Object.assign(new Error('Trạng thái không hợp lệ.'), { statusCode: 400 });
  }

  const targetReg = await attendanceModel.findRegistrationWithRoleById(registrationId);
  if (!targetReg) {
    throw Object.assign(new Error('Không tìm thấy lượt đăng ký ca.'), { statusCode: 404 });
  }

  // Nếu đang ở CANCEL_REQUESTED mà gọi qua API assign cũ với status = REJECTED -> chuyển sang xóa ca chuẩn
  if (targetReg.Status === 'CANCEL_REQUESTED' && status === 'REJECTED') {
    return await reviewCancelRequest(registrationId, { action: 'APPROVE_CANCEL', note }, actorUser);
  }
  if (targetReg.Status === 'CANCEL_REQUESTED' && status === 'APPROVED') {
    return await reviewCancelRequest(registrationId, { action: 'KEEP_SHIFT', note }, actorUser);
  }

  const isKitchen = targetReg.RoleCode === 'Kitchen';
  const finalAreaId = status === 'APPROVED'
    ? (isKitchen ? null : (assignedAreaId ? Number(assignedAreaId) : null))
    : null;

  // Bếp KHÔNG bắt buộc chọn khu vực bàn; các bộ phận khác khi APPROVED phải có khu vực
  if (status === 'APPROVED' && !isKitchen && !finalAreaId) {
    throw Object.assign(new Error('Vui lòng chọn Khu vực phân công cho nhân viên trước khi duyệt.'), { statusCode: 400 });
  }

  const nextShiftId = shiftId ? Number(shiftId) : Number(targetReg.ShiftID);
  let nextShiftObj = null;
  if (nextShiftId !== Number(targetReg.ShiftID)) {
    nextShiftObj = await attendanceModel.findWorkShiftById(nextShiftId);
    if (!nextShiftObj) {
      throw Object.assign(new Error('Khung ca điều phối không tồn tại.'), { statusCode: 404 });
    }
  }

  let areaName = isKitchen ? 'Bếp nhà hàng' : null;
  if (status === 'APPROVED' && !isKitchen && finalAreaId) {
    const areaRow = await attendanceModel.findAreaMaxStaffById(finalAreaId);
    if (!areaRow) {
      throw Object.assign(new Error('Khu vực phân công không tồn tại.'), { statusCode: 404 });
    }
    areaName = areaRow.Name;
    const maxStaff = Number(areaRow.MaxStaff || 4);
    const cnt = await attendanceModel.countApprovedNonKitchenInAreaOnDateShift({
      workDateStr: targetReg.WorkDateStr,
      shiftId: nextShiftId,
      areaId: finalAreaId,
      excludeRegistrationId: registrationId,
    });
    if (cnt >= maxStaff) {
      if (!forceOverride) {
        throw Object.assign(
          new Error(
            `Khu vực "${areaRow.Name}" trong ca này ngày ${targetReg.WorkDateStr} đã đủ tối đa ${maxStaff} nhân viên. Bạn có thể chuyển khu vực/đổi khung ca khác hoặc bật "Cho phép vượt định mức" kèm lý do.`
          ),
          { statusCode: 409 }
        );
      }
      if (!note || String(note).trim().length < 3) {
        throw Object.assign(new Error('Vui lòng nhập lý do (tối thiểu 3 ký tự) khi duyệt vượt định mức khu vực.'), { statusCode: 400 });
      }
    }
  }

  const finalNote = forceOverride && note
    ? `[Vượt định mức] ${String(note).trim()}`
    : (note ? String(note).trim() : '');

  await attendanceModel.updateShiftRegistrationReview(registrationId, {
    status,
    shiftId: nextShiftId,
    assignedAreaId: finalAreaId,
    note: finalNote,
    reviewedBy: actorUser.staffId,
    clearCancelReason: true,
  });

  const shiftLabel = nextShiftObj?.Name || targetReg.ShiftName;
  const shiftChanged = nextShiftId !== Number(targetReg.ShiftID);
  const wasCancelRequest = targetReg.Status === 'CANCEL_REQUESTED';

  let notifyTitle = status === 'APPROVED' ? 'Lịch làm việc đã được duyệt' : 'Lịch đăng ký ca bị từ chối';
  let notifyMsg = '';
  if (wasCancelRequest && status === 'REJECTED') {
    notifyTitle = 'Yêu cầu hủy ca đã được chấp thuận';
    notifyMsg = `Quản lý đã chấp thuận hủy ca ${targetReg.ShiftName} ngày ${targetReg.WorkDateStr}.`;
  } else if (wasCancelRequest && status === 'APPROVED') {
    notifyTitle = 'Yêu cầu hủy ca không được chấp thuận';
    notifyMsg = `Quản lý giữ nguyên lịch làm ngày ${targetReg.WorkDateStr} (${shiftLabel} · ${areaName || 'Bếp'}).${finalNote ? ` Ghi chú: ${finalNote}` : ''}`;
  } else if (status === 'APPROVED') {
    notifyMsg = shiftChanged
      ? `Quản lý đã điều phối bạn sang ${shiftLabel} (${areaName || 'Bếp'}) ngày ${targetReg.WorkDateStr}.${finalNote ? ` Ghi chú: ${finalNote}` : ''}`
      : `Ca ${shiftLabel} ngày ${targetReg.WorkDateStr} đã được duyệt — Khu vực: ${areaName || 'Bếp'}.`;
  } else {
    notifyMsg = `Lịch đăng ký ca ${targetReg.ShiftName} ngày ${targetReg.WorkDateStr} không được duyệt.${finalNote ? ` Lý do: ${finalNote}` : ' Bạn có thể đăng ký bù sang ngày khác hoặc chờ Quản lý xếp ca.'}`;
  }

  await notificationService.createNotification({
    targetRole: null,
    targetStaffId: targetReg.StaffID,
    type: 'SHIFT_REVIEWED',
    title: notifyTitle,
    message: notifyMsg,
    referenceType: 'ShiftRegistration',
    referenceId: Number(registrationId),
  });

  await activityLogService.logStaffAction(actorUser, {
    entityType: 'Attendance',
    entityId: Number(registrationId),
    action: forceOverride ? 'SHIFT_ASSIGN_OVERRIDE' : 'SHIFT_ASSIGN_REVIEW',
    severity: forceOverride ? LOG_SEVERITY.WARNING : LOG_SEVERITY.INFO,
    description: `${status === 'APPROVED' ? (shiftChanged ? 'Điều phối & duyệt' : 'Duyệt & phân công') : 'Từ chối'} lịch ca #${registrationId} (${targetReg.StaffName} - ${targetReg.WorkDateStr})${forceOverride ? ` [Vượt định mức: ${note}]` : ''}.`,
  });

  emitToStaff('shift:updated', { type: 'SHIFT_REVIEWED', registrationId: Number(registrationId), status });

  return {
    registrationId: Number(registrationId),
    status,
    shiftId: nextShiftId,
    assignedAreaId: finalAreaId,
    forceOverride: Boolean(forceOverride),
  };
};

const adminAssignShift = async (
  { staffId, shiftId, workDate, assignedAreaId = null, forceOverride = false, note = '' },
  actorUser
) => {
  await attendanceModel.ensureDailyCapacityColumns();
  await attendanceModel.ensureStandardWorkShifts(STANDARD_WORK_SHIFTS);

  if (!staffId || !shiftId || !/^\d{4}-\d{2}-\d{2}$/.test(String(workDate || '').trim())) {
    throw Object.assign(new Error('Vui lòng chọn đầy đủ nhân viên, ngày làm và khung ca.'), { statusCode: 400 });
  }
  const cleanDate = String(workDate).trim();
  const staff = await attendanceModel.findStaffWithRoleById(staffId);
  if (!staff || Number(staff.Status) !== 1) {
    throw Object.assign(new Error('Nhân viên không tồn tại hoặc đang bị khóa.'), { statusCode: 404 });
  }
  const shift = await attendanceModel.findWorkShiftById(shiftId);
  if (!shift) {
    throw Object.assign(new Error('Khung ca không tồn tại.'), { statusCode: 404 });
  }

  const isKitchen = staff.RoleCode === 'Kitchen';
  const finalAreaId = isKitchen ? null : (assignedAreaId ? Number(assignedAreaId) : null);
  if (!isKitchen && !finalAreaId) {
    throw Object.assign(new Error('Vui lòng chọn Khu vực phân công cho nhân viên Phục vụ/Thu ngân.'), { statusCode: 400 });
  }

  let areaName = isKitchen ? 'Bếp nhà hàng' : null;
  if (!isKitchen && finalAreaId) {
    const areaRow = await attendanceModel.findAreaMaxStaffById(finalAreaId);
    if (!areaRow) {
      throw Object.assign(new Error('Khu vực phân công không tồn tại.'), { statusCode: 404 });
    }
    areaName = areaRow.Name;
    const maxStaff = Number(areaRow.MaxStaff || 4);
    const cnt = await attendanceModel.countApprovedNonKitchenInAreaOnDateShift({
      workDateStr: cleanDate,
      shiftId: Number(shiftId),
      areaId: finalAreaId,
    });
    if (cnt >= maxStaff) {
      if (!forceOverride) {
        throw Object.assign(
          new Error(`Khu vực "${areaRow.Name}" trong ca này ngày ${cleanDate} đã đủ ${maxStaff} người. Hãy chọn khu vực/ca khác hoặc bật "Cho phép vượt định mức".`),
          { statusCode: 409 }
        );
      }
      if (!note || String(note).trim().length < 3) {
        throw Object.assign(new Error('Vui lòng nhập lý do khi xếp ca vượt định mức.'), { statusCode: 400 });
      }
    }
  }

  const conn = await pool.getConnection();
  let registrationId;
  try {
    await conn.beginTransaction();
    const existing = await attendanceModel.findStaffActiveRegistrationOnDate(staff.StaffID, cleanDate, null, conn);
    if (existing) {
      throw Object.assign(
        new Error(`${staff.FullName} đã có lịch ca (${existing.Status}) trong ngày ${cleanDate}.`),
        { statusCode: 409 }
      );
    }
    await attendanceModel.deleteRejectedRegistrationsOnDate(staff.StaffID, cleanDate, conn);
    const finalNote = forceOverride && note
      ? `[Quản lý xếp ca - Vượt định mức] ${String(note).trim()}`
      : (note ? `[Quản lý xếp ca] ${String(note).trim()}` : '[Quản lý xếp ca trực tiếp]');
    registrationId = await attendanceModel.insertAdminDirectShiftRegistration(
      {
        staffId: staff.StaffID,
        shiftId: Number(shiftId),
        workDate: cleanDate,
        assignedAreaId: finalAreaId,
        note: finalNote,
        reviewedBy: actorUser.staffId,
      },
      conn
    );
    await conn.commit();
  } catch (err) {
    await conn.rollback();
    throw err;
  } finally {
    conn.release();
  }

  await notificationService.createNotification({
    targetRole: null,
    targetStaffId: staff.StaffID,
    type: 'SHIFT_ADMIN_ASSIGNED',
    title: 'Quản lý đã xếp ca làm việc mới cho bạn',
    message: `Bạn được xếp lịch ngày ${cleanDate} · ${shift.Name} · Khu vực: ${areaName || 'Bếp'}.${note ? ` Ghi chú: ${note}` : ''}`,
    referenceType: 'ShiftRegistration',
    referenceId: registrationId,
  });

  await activityLogService.logStaffAction(actorUser, {
    entityType: 'ShiftRegistration',
    entityId: registrationId,
    action: 'SHIFT_ADMIN_DIRECT_ASSIGN',
    severity: forceOverride ? LOG_SEVERITY.WARNING : LOG_SEVERITY.INFO,
    description: `Quản lý xếp ca trực tiếp cho ${staff.FullName} ngày ${cleanDate} (${shift.Name} - ${areaName || 'Bếp'}).`,
  });

  emitToStaff('shift:updated', { type: 'ADMIN_DIRECT_ASSIGN', registrationId, workDate: cleanDate });

  return {
    registrationId,
    staffId: staff.StaffID,
    shiftId: Number(shiftId),
    workDate: cleanDate,
    assignedAreaId: finalAreaId,
    status: 'APPROVED',
  };
};

module.exports = {
  GRACE_MINUTES,
  EARLY_CHECKIN_MINUTES,
  OVERDUE_HOURS,
  MIN_CANCEL_ADVANCE_DAYS,
  computeDaysAhead,
  computeRoleCaps,
  getIsoWeekRange,
  parseShiftWindow,
  computeLateMinutes,
  computeEarlyLeaveMinutes,
  evaluateCheckInWindow,
  getClientIp,
  getDailyCapacityConfig,
  updateDailyCapacityConfig,
  getRegistrationWindowStatus,
  getCalendarSummary,
  listWifiIps,
  addWifiIp,
  updateWifiIp,
  deleteWifiIp,
  listShifts,
  listRegistrations,
  registerShift,
  cancelOwnRegistration,
  requestCancelRegistration,
  requestCancelRegistrationBatch,
  reviewCancelRequest,
  adminCancelApprovedShift,
  assignAndReviewRegistration,
  adminAssignShift,
  getStaffCurrentAssignedAreas,
  sweepOverdueOpenAttendance,
  startOverdueAttendanceJob,
  checkIn,
  checkOut,
  getMyAttendance,
  listAttendance,
  reviewAttendance,
  adjustAttendance,
  getAttendanceHistory,
};
