'use strict';

const { pool } = require('../config/db');

let capacityColsEnsured = false;
let standardShiftsEnsured = false;

const ensureDailyCapacityColumns = async (conn = pool) => {
  if (capacityColsEnsured) return;
  const alts = [
    `ALTER TABLE restaurant ADD COLUMN MinStaffPerDay INT NOT NULL DEFAULT 5`,
    `ALTER TABLE restaurant ADD COLUMN MaxStaffPerDay INT NOT NULL DEFAULT 12`,
    `ALTER TABLE restaurant ADD COLUMN MinDaysPerWeek INT NOT NULL DEFAULT 4`,
    `ALTER TABLE restaurant ADD COLUMN ShiftRegMondayOnly TINYINT(1) NOT NULL DEFAULT 1`,
    `ALTER TABLE restaurant ADD COLUMN ShiftRegOpenStart VARCHAR(5) NOT NULL DEFAULT '06:00'`,
    `ALTER TABLE restaurant ADD COLUMN ShiftRegOpenEnd VARCHAR(5) NOT NULL DEFAULT '12:00'`,
    `ALTER TABLE restaurant ADD COLUMN ShiftRegForceOpen TINYINT(1) NOT NULL DEFAULT 0`,
    `ALTER TABLE attendance ADD COLUMN LateMinutes INT NOT NULL DEFAULT 0`,
    `ALTER TABLE attendance ADD COLUMN EarlyLeaveMinutes INT NOT NULL DEFAULT 0`,
    `ALTER TABLE staff_shift_registration MODIFY COLUMN Status ENUM('PENDING','APPROVED','REJECTED','CANCEL_REQUESTED') NOT NULL DEFAULT 'PENDING'`,
    `ALTER TABLE staff_shift_registration ADD COLUMN CancelReason VARCHAR(255) DEFAULT NULL`,
  ];
  for (const sql of alts) {
    try { await conn.execute(sql); } catch (_) { /* ignore if already exists */ }
  }
  capacityColsEnsured = true;
};

const findDailyCapacityConfig = async (restaurantId = 1, conn = pool) => {
  const [rows] = await conn.execute(
    `SELECT COALESCE(MinStaffPerDay, 5) AS minStaffPerDay,
            COALESCE(MaxStaffPerDay, 12) AS maxStaffPerDay,
            COALESCE(MinDaysPerWeek, 4) AS minDaysPerWeek,
            COALESCE(ShiftRegMondayOnly, 1) AS mondayOnly,
            COALESCE(ShiftRegOpenStart, '06:00') AS openStart,
            COALESCE(ShiftRegOpenEnd, '12:00') AS openEnd,
            COALESCE(ShiftRegForceOpen, 0) AS forceOpen
     FROM restaurant WHERE RestaurantID = ? LIMIT 1`,
    [restaurantId]
  );
  return rows[0] || {};
};

const updateDailyCapacityConfig = async (
  restaurantId,
  { minStaffPerDay, maxStaffPerDay, minDaysPerWeek, mondayOnly, openStart, openEnd, forceOpen },
  conn = pool
) => {
  await conn.execute(
    `UPDATE restaurant
     SET MinStaffPerDay = ?, MaxStaffPerDay = ?, MinDaysPerWeek = ?,
         ShiftRegMondayOnly = ?, ShiftRegOpenStart = ?, ShiftRegOpenEnd = ?, ShiftRegForceOpen = ?
     WHERE RestaurantID = ?`,
    [minStaffPerDay, maxStaffPerDay, minDaysPerWeek, mondayOnly, openStart, openEnd, forceOpen, restaurantId]
  );
};

const findCalendarSummaryByMonth = async (yearMonth, conn = pool) => {
  const [rows] = await conn.execute(
    `SELECT DATE_FORMAT(r.WorkDate, '%Y-%m-%d') AS workDate,
            COUNT(DISTINCT CASE WHEN r.Status != 'REJECTED' THEN r.StaffID END) AS totalCount,
            COUNT(DISTINCT CASE WHEN r.Status IN ('APPROVED', 'CANCEL_REQUESTED') THEN r.StaffID END) AS approvedCount,
            COUNT(DISTINCT CASE WHEN r.Status = 'PENDING' THEN r.StaffID END) AS pendingCount,
            COUNT(DISTINCT CASE WHEN r.Status = 'CANCEL_REQUESTED' THEN r.StaffID END) AS cancelRequestedCount,
            COUNT(DISTINCT CASE WHEN r.Status != 'REJECTED' AND rl.RoleCode = 'Kitchen' THEN r.StaffID END) AS kitchenCount,
            COUNT(DISTINCT CASE WHEN r.Status != 'REJECTED' AND rl.RoleCode = 'Waiter' THEN r.StaffID END) AS waiterCount,
            COUNT(DISTINCT CASE WHEN r.Status != 'REJECTED' AND rl.RoleCode = 'Cashier' THEN r.StaffID END) AS cashierCount,
            COUNT(DISTINCT CASE WHEN r.Status != 'REJECTED' AND rl.RoleCode != 'Kitchen' THEN r.StaffID END) AS serviceCount
     FROM staff_shift_registration r
     INNER JOIN staff s ON r.StaffID = s.StaffID
     INNER JOIN role rl ON s.RoleID = rl.RoleID
     WHERE DATE_FORMAT(r.WorkDate, '%Y-%m') = ?
     GROUP BY DATE_FORMAT(r.WorkDate, '%Y-%m-%d')`,
    [yearMonth]
  );
  return rows;
};

const findCalendarShiftCountsByMonth = async (yearMonth, conn = pool) => {
  const [rows] = await conn.execute(
    `SELECT DATE_FORMAT(WorkDate, '%Y-%m-%d') AS workDate,
            ShiftID AS shiftId,
            COUNT(DISTINCT StaffID) AS cnt
     FROM staff_shift_registration
     WHERE DATE_FORMAT(WorkDate, '%Y-%m') = ? AND Status != 'REJECTED'
     GROUP BY DATE_FORMAT(WorkDate, '%Y-%m-%d'), ShiftID`,
    [yearMonth]
  );
  return rows;
};

const findCalendarCountsInRange = async (startDate, endDate, excludeStaffId = null, conn = pool) => {
  const params = [startDate, endDate];
  let extra = '';
  if (excludeStaffId) {
    extra = ' AND r.StaffID != ?';
    params.push(Number(excludeStaffId));
  }
  const [rows] = await conn.execute(
    `SELECT DATE_FORMAT(r.WorkDate, '%Y-%m-%d') AS workDate,
            COUNT(DISTINCT r.StaffID) AS totalCount,
            COUNT(DISTINCT CASE WHEN rl.RoleCode = 'Kitchen' THEN r.StaffID END) AS kitchenCount,
            COUNT(DISTINCT CASE WHEN rl.RoleCode != 'Kitchen' THEN r.StaffID END) AS serviceCount
     FROM staff_shift_registration r
     INNER JOIN staff s ON r.StaffID = s.StaffID
     INNER JOIN role rl ON s.RoleID = rl.RoleID
     WHERE r.WorkDate BETWEEN ? AND ? AND r.Status != 'REJECTED'${extra}
     GROUP BY DATE_FORMAT(r.WorkDate, '%Y-%m-%d')`,
    params
  );
  return rows;
};

// ── Wi-Fi IPs ──────────────────────────────────────────────────
const findWifiIpsByRestaurant = async (restaurantId = 1, conn = pool) => {
  const [rows] = await conn.execute(
    `SELECT w.WifiIPID, w.Label, w.IPAddress, w.IsActive, w.CreatedAt, s.FullName AS CreatedByName
     FROM restaurant_wifi_ip w
     LEFT JOIN staff s ON w.CreatedBy = s.StaffID
     WHERE w.RestaurantID = ?
     ORDER BY w.WifiIPID DESC`,
    [restaurantId]
  );
  return rows;
};

const findActiveWifiIpsByRestaurant = async (restaurantId = 1, conn = pool) => {
  const [rows] = await conn.execute(
    `SELECT WifiIPID, Label, IPAddress FROM restaurant_wifi_ip WHERE RestaurantID = ? AND IsActive = 1`,
    [restaurantId]
  );
  return rows;
};

const insertWifiIp = async ({ restaurantId, label, ipAddress, createdBy }, conn = pool) => {
  const [result] = await conn.execute(
    `INSERT INTO restaurant_wifi_ip (RestaurantID, Label, IPAddress, IsActive, CreatedBy)
     VALUES (?, ?, ?, 1, ?)`,
    [restaurantId, label, ipAddress, createdBy]
  );
  return result.insertId;
};

const updateWifiIpById = async (wifiIpId, { label, ipAddress, isActive }, conn = pool) => {
  await conn.execute(
    `UPDATE restaurant_wifi_ip
     SET Label = COALESCE(?, Label),
         IPAddress = COALESCE(?, IPAddress),
         IsActive = COALESCE(?, IsActive)
     WHERE WifiIPID = ?`,
    [label, ipAddress, isActive, wifiIpId]
  );
};

const deleteWifiIpById = async (wifiIpId, conn = pool) => {
  await conn.execute(`DELETE FROM restaurant_wifi_ip WHERE WifiIPID = ?`, [wifiIpId]);
};

// ── Attendance Check-in / Check-out / Overdue / Review / Adjust ──────────
const findOpenAttendanceByStaff = async (staffId, conn = pool) => {
  const [rows] = await conn.execute(
    `SELECT a.AttendanceID, a.CheckInTime, DATE_FORMAT(a.WorkDate, '%Y-%m-%d') AS WorkDateStr,
            a.ShiftID, a.AssignedAreaID, ws.Name AS ShiftName, ws.StartTime, ws.EndTime
     FROM attendance a
     LEFT JOIN work_shift ws ON a.ShiftID = ws.ShiftID
     WHERE a.StaffID = ? AND a.CheckOutTime IS NULL AND a.Status = 'PENDING'
     ORDER BY a.AttendanceID DESC LIMIT 1`,
    [staffId]
  );
  return rows;
};

const findOverdueOpenAttendance = async ({ hours = 12, staffId = null } = {}, conn = pool) => {
  const params = [Number(hours) * 60];
  let staffClause = '';
  if (staffId) {
    staffClause = ' AND a.StaffID = ?';
    params.push(Number(staffId));
  }
  const [rows] = await conn.execute(
    `SELECT a.AttendanceID, a.StaffID, a.CheckInTime, DATE_FORMAT(a.WorkDate, '%Y-%m-%d') AS WorkDateStr,
            a.Note, s.FullName AS StaffName, rl.RoleCode
     FROM attendance a
     INNER JOIN staff s ON a.StaffID = s.StaffID
     INNER JOIN role rl ON s.RoleID = rl.RoleID
     WHERE a.CheckOutTime IS NULL
       AND a.Status = 'PENDING'
       AND TIMESTAMPDIFF(MINUTE, a.CheckInTime, NOW()) >= ?${staffClause}
     ORDER BY a.AttendanceID ASC`,
    params
  );
  return rows;
};

const markAttendanceNeedsAdjustment = async (attendanceId, note, conn = pool) => {
  const [res] = await conn.execute(
    `UPDATE attendance
     SET Status = 'NEEDS_ADJUSTMENT',
         Note = CASE
           WHEN Note IS NULL OR Note = '' THEN ?
           ELSE CONCAT(Note, ' | ', ?)
         END
     WHERE AttendanceID = ? AND CheckOutTime IS NULL AND Status = 'PENDING'`,
    [note, note, attendanceId]
  );
  return res.affectedRows;
};

const findApprovedShiftForStaffOnDate = async (staffId, workDateStr, conn = pool) => {
  const [rows] = await conn.execute(
    `SELECT r.RegistrationID, r.AssignedAreaID, r.ShiftID,
            DATE_FORMAT(r.WorkDate, '%Y-%m-%d') AS WorkDateStr,
            ws.Name AS ShiftName, ws.Code AS ShiftCode, ws.StartTime, ws.EndTime,
            ar.Name AS AssignedAreaName
     FROM staff_shift_registration r
     INNER JOIN work_shift ws ON r.ShiftID = ws.ShiftID
     LEFT JOIN area ar ON r.AssignedAreaID = ar.AreaID
     WHERE r.StaffID = ? AND r.WorkDate = ? AND r.Status IN ('APPROVED', 'CANCEL_REQUESTED')
     ORDER BY r.RegistrationID DESC LIMIT 1`,
    [staffId, workDateStr]
  );
  return rows[0] || null;
};

const insertAttendanceCheckIn = async (
  { staffId, assignedAreaId, shiftId, workDateStr, checkInIp, lateMinutes = 0, note },
  conn = pool
) => {
  const [result] = await conn.execute(
    `INSERT INTO attendance (StaffID, AssignedAreaID, ShiftID, WorkDate, CheckInTime, CheckInIP, LateMinutes, EarlyLeaveMinutes, Status, Note)
     VALUES (?, ?, ?, ?, NOW(), ?, ?, 0, 'PENDING', ?)`,
    [staffId, assignedAreaId, shiftId, workDateStr, checkInIp, Number(lateMinutes || 0), note]
  );
  return result.insertId;
};

const updateAttendanceCheckOut = async (attendanceId, checkOutIp, earlyLeaveMinutes = 0, conn = pool) => {
  await conn.execute(
    `UPDATE attendance
     SET CheckOutTime = NOW(),
         CheckOutIP = ?,
         TotalMinutes = GREATEST(0, TIMESTAMPDIFF(MINUTE, CheckInTime, NOW())),
         EarlyLeaveMinutes = ?
     WHERE AttendanceID = ?`,
    [checkOutIp, Number(earlyLeaveMinutes || 0), attendanceId]
  );
};

const findAttendanceSummaryById = async (attendanceId, conn = pool) => {
  const [rows] = await conn.execute(
    `SELECT TotalMinutes, LateMinutes, EarlyLeaveMinutes, CheckOutTime FROM attendance WHERE AttendanceID = ?`,
    [attendanceId]
  );
  return rows[0] || null;
};

const findAttendanceById = async (attendanceId, conn = pool) => {
  const [rows] = await conn.execute(
    `SELECT a.*, DATE_FORMAT(a.WorkDate, '%Y-%m-%d') AS WorkDateStr,
            ws.StartTime, ws.EndTime, ws.Name AS ShiftName
     FROM attendance a
     LEFT JOIN work_shift ws ON a.ShiftID = ws.ShiftID
     WHERE a.AttendanceID = ? LIMIT 1`,
    [attendanceId]
  );
  return rows[0] || null;
};

const findMyAttendanceRecords = async (staffId, conn = pool) => {
  const [rows] = await conn.execute(
    `SELECT a.*, r.FullName AS ReviewedByName, ar.Name AS AssignedAreaName,
            ws.Name AS ShiftName, ws.StartTime, ws.EndTime,
            ROUND(COALESCE(a.TotalMinutes, 0) / 60, 2) AS TotalHours
     FROM attendance a
     LEFT JOIN staff r ON a.ReviewedBy = r.StaffID
     LEFT JOIN area ar ON a.AssignedAreaID = ar.AreaID
     LEFT JOIN work_shift ws ON a.ShiftID = ws.ShiftID
     WHERE a.StaffID = ?
     ORDER BY a.AttendanceID DESC
     LIMIT 60`,
    [staffId]
  );
  return rows;
};

const findAllAttendanceRecords = async ({ staffId = null, status = null, month = null, date = null } = {}, conn = pool) => {
  const where = ['1=1'];
  const params = [];
  if (staffId) { where.push('a.StaffID = ?'); params.push(Number(staffId)); }
  if (status) { where.push('a.Status = ?'); params.push(status); }
  if (date) { where.push('a.WorkDate = ?'); params.push(date); }
  if (month) { where.push("DATE_FORMAT(a.WorkDate, '%Y-%m') = ?"); params.push(month); }

  const [rows] = await conn.execute(
    `SELECT a.*, s.FullName AS StaffName, s.FullName, s.Username, rl.RoleName, rl.RoleCode,
            rev.FullName AS ReviewedByName, ar.Name AS AssignedAreaName,
            ws.Name AS ShiftName, ws.StartTime, ws.EndTime,
            ROUND(COALESCE(a.TotalMinutes, 0) / 60, 2) AS TotalHours
     FROM attendance a
     INNER JOIN staff s ON a.StaffID = s.StaffID
     INNER JOIN role rl ON s.RoleID = rl.RoleID
     LEFT JOIN staff rev ON a.ReviewedBy = rev.StaffID
     LEFT JOIN area ar ON a.AssignedAreaID = ar.AreaID
     LEFT JOIN work_shift ws ON a.ShiftID = ws.ShiftID
     WHERE ${where.join(' AND ')}
     ORDER BY a.WorkDate DESC, a.AttendanceID DESC
     LIMIT 200`,
    params
  );
  return rows;
};

const updateAttendanceReview = async (attendanceId, { status, note, reviewedBy }, conn = pool) => {
  await conn.execute(
    `UPDATE attendance SET Status = ?, Note = COALESCE(NULLIF(?, ''), Note), ReviewedBy = ?, ReviewedAt = NOW() WHERE AttendanceID = ?`,
    [status, note, reviewedBy, attendanceId]
  );
};

const updateAttendanceAdjustment = async (
  attendanceId,
  { checkInTime, checkOutTime, lateMinutes = 0, earlyLeaveMinutes = 0, note, reviewedBy },
  conn = pool
) => {
  await conn.execute(
    `UPDATE attendance
     SET CheckInTime = ?,
         CheckOutTime = ?,
         TotalMinutes = CASE WHEN ? IS NOT NULL THEN GREATEST(0, TIMESTAMPDIFF(MINUTE, ?, ?)) ELSE TotalMinutes END,
         LateMinutes = ?,
         EarlyLeaveMinutes = ?,
         Status = 'ADJUSTED',
         Note = COALESCE(NULLIF(?, ''), Note),
         ReviewedBy = ?,
         ReviewedAt = NOW()
     WHERE AttendanceID = ?`,
    [
      checkInTime,
      checkOutTime,
      checkOutTime,
      checkInTime,
      checkOutTime,
      Number(lateMinutes || 0),
      Number(earlyLeaveMinutes || 0),
      note,
      reviewedBy,
      attendanceId,
    ]
  );
};

const insertAttendanceHistory = async (
  { attendanceId, changedBy, action, reason, oldValue = undefined, newValue, ipAddress },
  conn = pool
) => {
  if (oldValue !== undefined) {
    await conn.execute(
      `INSERT INTO attendance_history (AttendanceID, ChangedBy, Action, Reason, OldValue, NewValue, IPAddress)
       VALUES (?, ?, ?, ?, ?, ?, ?)`,
      [attendanceId, changedBy, action, reason, oldValue, newValue, ipAddress]
    );
    return;
  }
  await conn.execute(
    `INSERT INTO attendance_history (AttendanceID, ChangedBy, Action, Reason, NewValue, IPAddress)
     VALUES (?, ?, ?, ?, ?, ?)`,
    [attendanceId, changedBy, action, reason, newValue, ipAddress]
  );
};

const findAttendanceHistoryById = async (attendanceId, conn = pool) => {
  const [rows] = await conn.execute(
    `SELECT h.*, s.FullName AS ChangedByName
     FROM attendance_history h
     LEFT JOIN staff s ON h.ChangedBy = s.StaffID
     WHERE h.AttendanceID = ?
     ORDER BY h.HistoryID DESC`,
    [attendanceId]
  );
  return rows;
};

// ── Shifts & Shift Registrations ───────────────────────────────
const ensureStandardWorkShifts = async (standardShifts, conn = pool) => {
  if (standardShiftsEnsured) return;
  try {
    for (const s of standardShifts) {
      await conn.execute(
        `INSERT INTO work_shift (Code, Name, StartTime, EndTime, RoleScope, Description, IsActive)
         VALUES (?, ?, ?, ?, ?, ?, 1)
         ON DUPLICATE KEY UPDATE
           Name = VALUES(Name),
           StartTime = VALUES(StartTime),
           EndTime = VALUES(EndTime),
           RoleScope = VALUES(RoleScope),
           Description = VALUES(Description),
           IsActive = 1`,
        [s.code, s.name, s.start, s.end, s.scope, s.desc]
      );
    }
    standardShiftsEnsured = true;
  } catch (err) {
    console.error('[SHIFT] ensureStandardWorkShifts error:', err.message);
  }
};

const findActiveWorkShifts = async (roleCode = null, conn = pool) => {
  let where = 'IsActive = 1';
  if (roleCode === 'Kitchen') {
    where += " AND RoleScope = 'Kitchen'";
  } else if (roleCode === 'Waiter' || roleCode === 'Cashier') {
    where += " AND RoleScope IN ('Service', 'ALL')";
  }
  const [rows] = await conn.execute(`SELECT * FROM work_shift WHERE ${where} ORDER BY ShiftID ASC`);
  return rows;
};

const findWorkShiftById = async (shiftId, conn = pool) => {
  const [rows] = await conn.execute(`SELECT * FROM work_shift WHERE ShiftID = ? LIMIT 1`, [Number(shiftId)]);
  return rows[0] || null;
};

const findShiftRegistrations = async ({ staffId = null, workDate = null, status = null } = {}, conn = pool) => {
  const where = ['1=1'];
  const params = [];
  if (staffId) { where.push('r.StaffID = ?'); params.push(staffId); }
  if (workDate) { where.push('r.WorkDate = ?'); params.push(workDate); }
  if (status) { where.push('r.Status = ?'); params.push(status); }

  const [rows] = await conn.execute(
    `SELECT r.*, DATE_FORMAT(r.WorkDate, '%Y-%m-%d') AS WorkDateStr,
            s.FullName AS StaffName, s.Username, rl.RoleCode, rl.RoleName,
            ws.Name AS ShiftName, ws.Code AS ShiftCode, ws.StartTime, ws.EndTime, ws.RoleScope,
            ar.Name AS AssignedAreaName, rev.FullName AS ReviewedByName
     FROM staff_shift_registration r
     INNER JOIN staff s ON r.StaffID = s.StaffID
     INNER JOIN role rl ON s.RoleID = rl.RoleID
     INNER JOIN work_shift ws ON r.ShiftID = ws.ShiftID
     LEFT JOIN area ar ON r.AssignedAreaID = ar.AreaID
     LEFT JOIN staff rev ON r.ReviewedBy = rev.StaffID
     WHERE ${where.join(' AND ')}
     ORDER BY r.WorkDate DESC, r.RegistrationID DESC
     LIMIT 250`,
    params
  );
  return rows;
};

const findActiveRegistrationsForStaffInRange = async (staffId, startDate, endDate, conn = pool) => {
  const [rows] = await conn.execute(
    `SELECT r.RegistrationID, DATE_FORMAT(r.WorkDate, '%Y-%m-%d') AS workDate,
            r.ShiftID AS shiftId, r.AssignedAreaID AS assignedAreaId, r.Status AS status, r.Note AS note
     FROM staff_shift_registration r
     WHERE r.StaffID = ? AND r.WorkDate BETWEEN ? AND ? AND r.Status != 'REJECTED'`,
    [staffId, startDate, endDate]
  );
  return rows;
};

const findStaffActiveRegistrationOnDate = async (staffId, workDate, excludeRegistrationId = null, conn = pool) => {
  const params = [staffId, workDate];
  let extra = '';
  if (excludeRegistrationId) {
    extra = ' AND RegistrationID != ?';
    params.push(Number(excludeRegistrationId));
  }
  const [rows] = await conn.execute(
    `SELECT RegistrationID, ShiftID, Status
     FROM staff_shift_registration
     WHERE StaffID = ? AND WorkDate = ? AND Status != 'REJECTED'${extra}
     LIMIT 1`,
    params
  );
  return rows[0] || null;
};

const deleteRejectedRegistrationsOnDate = async (staffId, workDate, conn) => {
  await conn.execute(
    `DELETE FROM staff_shift_registration WHERE StaffID = ? AND WorkDate = ? AND Status = 'REJECTED'`,
    [staffId, workDate]
  );
};

const countRegisteredStaffOnDateByRoleGroupExcluding = async (workDate, roleGroup, excludeStaffId, conn) => {
  const roleCond = roleGroup === 'Kitchen'
    ? "rl.RoleCode = 'Kitchen'"
    : "rl.RoleCode != 'Kitchen'";
  const [rows] = await conn.execute(
    `SELECT COUNT(DISTINCT r.StaffID) AS groupCnt,
            (SELECT COUNT(DISTINCT r2.StaffID)
             FROM staff_shift_registration r2
             WHERE r2.WorkDate = ? AND r2.Status != 'REJECTED' AND r2.StaffID != ?) AS totalCnt
     FROM staff_shift_registration r
     INNER JOIN staff s ON r.StaffID = s.StaffID
     INNER JOIN role rl ON s.RoleID = rl.RoleID
     WHERE r.WorkDate = ? AND r.Status != 'REJECTED' AND r.StaffID != ? AND ${roleCond}`,
    [workDate, excludeStaffId, workDate, excludeStaffId]
  );
  return {
    groupCount: Number(rows[0]?.groupCnt || 0),
    totalCount: Number(rows[0]?.totalCnt || 0),
  };
};

const insertShiftRegistration = async ({ staffId, shiftId, workDate, assignedAreaId, note }, conn) => {
  const [res] = await conn.execute(
    `INSERT INTO staff_shift_registration (StaffID, ShiftID, WorkDate, AssignedAreaID, Status, Note)
     VALUES (?, ?, ?, ?, 'PENDING', ?)`,
    [staffId, shiftId, workDate, assignedAreaId, note]
  );
  return res.insertId;
};

const insertAdminDirectShiftRegistration = async (
  { staffId, shiftId, workDate, assignedAreaId, note, reviewedBy },
  conn
) => {
  const [res] = await conn.execute(
    `INSERT INTO staff_shift_registration (StaffID, ShiftID, WorkDate, AssignedAreaID, Status, Note, ReviewedBy, ReviewedAt)
     VALUES (?, ?, ?, ?, 'APPROVED', ?, ?, NOW())`,
    [staffId, shiftId, workDate, assignedAreaId, note, reviewedBy]
  );
  return res.insertId;
};

const findActiveAttendanceAreasToday = async (staffId, workDateStr, conn = pool) => {
  const [rows] = await conn.execute(
    `SELECT DISTINCT a.AssignedAreaID AS AreaID, ar.Name AS AreaName
     FROM attendance a
     INNER JOIN area ar ON a.AssignedAreaID = ar.AreaID
     WHERE a.StaffID = ? AND a.WorkDate = ? AND a.CheckOutTime IS NULL AND a.Status = 'PENDING' AND a.AssignedAreaID IS NOT NULL`,
    [staffId, workDateStr]
  );
  return rows;
};

const findApprovedShiftAreasToday = async (staffId, workDateStr, conn = pool) => {
  const [rows] = await conn.execute(
    `SELECT DISTINCT r.AssignedAreaID AS AreaID, ar.Name AS AreaName
     FROM staff_shift_registration r
     INNER JOIN area ar ON r.AssignedAreaID = ar.AreaID
     WHERE r.StaffID = ? AND r.WorkDate = ? AND r.Status IN ('APPROVED', 'CANCEL_REQUESTED') AND r.AssignedAreaID IS NOT NULL`,
    [staffId, workDateStr]
  );
  return rows;
};

const findRegistrationWithRoleById = async (registrationId, conn = pool) => {
  const [rows] = await conn.execute(
    `SELECT r.RegistrationID, r.StaffID, r.ShiftID, r.AssignedAreaID, r.Status, r.Note, r.CancelReason,
            DATE_FORMAT(r.WorkDate, '%Y-%m-%d') AS WorkDateStr,
            rl.RoleCode, rl.RoleName, s.FullName AS StaffName,
            ws.Name AS ShiftName, ws.StartTime, ws.EndTime
     FROM staff_shift_registration r
     INNER JOIN staff s ON r.StaffID = s.StaffID
     INNER JOIN role rl ON s.RoleID = rl.RoleID
     INNER JOIN work_shift ws ON r.ShiftID = ws.ShiftID
     WHERE r.RegistrationID = ?
     LIMIT 1`,
    [registrationId]
  );
  return rows[0] || null;
};

const findStaffWithRoleById = async (staffId, conn = pool) => {
  const [rows] = await conn.execute(
    `SELECT s.StaffID, s.FullName, s.Status, rl.RoleCode, rl.RoleName
     FROM staff s
     INNER JOIN role rl ON s.RoleID = rl.RoleID
     WHERE s.StaffID = ? LIMIT 1`,
    [Number(staffId)]
  );
  return rows[0] || null;
};

const findAreaMaxStaffById = async (areaId, conn = pool) => {
  const [areaCols] = await conn.execute(`SHOW COLUMNS FROM area LIKE 'MaxStaff'`);
  const maxStaffExpr = areaCols.length > 0 ? 'COALESCE(MaxStaff, 4)' : '4';
  const [rows] = await conn.execute(
    `SELECT AreaID, Name, ${maxStaffExpr} AS MaxStaff FROM area WHERE AreaID = ? LIMIT 1`,
    [Number(areaId)]
  );
  return rows[0] || null;
};

const countApprovedNonKitchenInAreaOnDateShift = async (
  { workDateStr, shiftId, areaId, excludeRegistrationId = 0 },
  conn = pool
) => {
  const [rows] = await conn.execute(
    `SELECT COUNT(*) AS cnt
     FROM staff_shift_registration r
     INNER JOIN staff s ON r.StaffID = s.StaffID
     INNER JOIN role rl ON s.RoleID = rl.RoleID
     WHERE r.WorkDate = ? AND r.ShiftID = ? AND r.AssignedAreaID = ?
       AND r.Status IN ('APPROVED', 'CANCEL_REQUESTED')
       AND rl.RoleCode != 'Kitchen' AND r.RegistrationID != ?`,
    [workDateStr, Number(shiftId), Number(areaId), Number(excludeRegistrationId || 0)]
  );
  return Number(rows[0]?.cnt || 0);
};

const updateShiftRegistrationReview = async (
  registrationId,
  { status, shiftId, assignedAreaId, note, reviewedBy, clearCancelReason = false },
  conn = pool
) => {
  await conn.execute(
    `UPDATE staff_shift_registration
     SET Status = ?,
         ShiftID = COALESCE(?, ShiftID),
         AssignedAreaID = ?,
         Note = COALESCE(NULLIF(?, ''), Note),
         CancelReason = CASE WHEN ? = 1 THEN NULL ELSE CancelReason END,
         ReviewedBy = ?,
         ReviewedAt = NOW()
     WHERE RegistrationID = ?`,
    [status, shiftId || null, assignedAreaId, note, clearCancelReason ? 1 : 0, reviewedBy, registrationId]
  );
};

const deleteOwnPendingRegistration = async (registrationId, staffId, conn = pool) => {
  const [res] = await conn.execute(
    `DELETE FROM staff_shift_registration WHERE RegistrationID = ? AND StaffID = ? AND Status = 'PENDING'`,
    [Number(registrationId), Number(staffId)]
  );
  return res.affectedRows;
};

const markRegistrationCancelRequested = async (registrationId, staffId, cancelReason, conn = pool) => {
  const [res] = await conn.execute(
    `UPDATE staff_shift_registration
     SET Status = 'CANCEL_REQUESTED', CancelReason = ?
     WHERE RegistrationID = ? AND StaffID = ? AND Status = 'APPROVED'`,
    [cancelReason, Number(registrationId), Number(staffId)]
  );
  return res.affectedRows;
};

const deleteRegistrationById = async (registrationId, conn = pool) => {
  const [res] = await conn.execute(
    `DELETE FROM staff_shift_registration WHERE RegistrationID = ?`,
    [Number(registrationId)]
  );
  return res.affectedRows;
};

const hasAttendanceRecordOnDate = async (staffId, workDateStr, conn = pool) => {
  const [rows] = await conn.execute(
    `SELECT AttendanceID FROM attendance WHERE StaffID = ? AND WorkDate = ? LIMIT 1`,
    [Number(staffId), workDateStr]
  );
  return rows.length > 0;
};

module.exports = {
  ensureDailyCapacityColumns,
  findDailyCapacityConfig,
  updateDailyCapacityConfig,
  findCalendarSummaryByMonth,
  findCalendarShiftCountsByMonth,
  findCalendarCountsInRange,
  findWifiIpsByRestaurant,
  findActiveWifiIpsByRestaurant,
  insertWifiIp,
  updateWifiIpById,
  deleteWifiIpById,
  findOpenAttendanceByStaff,
  findOverdueOpenAttendance,
  markAttendanceNeedsAdjustment,
  findApprovedShiftForStaffOnDate,
  insertAttendanceCheckIn,
  updateAttendanceCheckOut,
  findAttendanceSummaryById,
  findAttendanceById,
  findMyAttendanceRecords,
  findAllAttendanceRecords,
  updateAttendanceReview,
  updateAttendanceAdjustment,
  insertAttendanceHistory,
  findAttendanceHistoryById,
  ensureStandardWorkShifts,
  findActiveWorkShifts,
  findWorkShiftById,
  findShiftRegistrations,
  findActiveRegistrationsForStaffInRange,
  findStaffActiveRegistrationOnDate,
  deleteRejectedRegistrationsOnDate,
  countRegisteredStaffOnDateByRoleGroupExcluding,
  insertShiftRegistration,
  insertAdminDirectShiftRegistration,
  findActiveAttendanceAreasToday,
  findApprovedShiftAreasToday,
  findRegistrationWithRoleById,
  findStaffWithRoleById,
  findAreaMaxStaffById,
  countApprovedNonKitchenInAreaOnDateShift,
  updateShiftRegistrationReview,
  deleteOwnPendingRegistration,
  markRegistrationCancelRequested,
  deleteRegistrationById,
  hasAttendanceRecordOnDate,
};
