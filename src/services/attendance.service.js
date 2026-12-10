'use strict';

const { pool } = require('../config/db');
const activityLogService = require('./activityLog.service');
const notificationService = require('./notification.service');
const { ATTENDANCE_STATUS, LOG_SEVERITY } = require('../constants/status');

const normalizeIp = (rawIp) => {
  if (!rawIp) return '';
  return String(rawIp).trim().replace(/^::ffff:/i, '');
};

let capacityColsEnsured = false;
const ensureDailyCapacityColumns = async () => {
  if (capacityColsEnsured) return;
  try {
    await pool.execute(`ALTER TABLE restaurant ADD COLUMN MinStaffPerDay INT NOT NULL DEFAULT 5`);
  } catch (_) {}
  try {
    await pool.execute(`ALTER TABLE restaurant ADD COLUMN MaxStaffPerDay INT NOT NULL DEFAULT 12`);
  } catch (_) {}
  capacityColsEnsured = true;
};

const getDailyCapacityConfig = async (restaurantId = 1) => {
  await ensureDailyCapacityColumns();
  const [rows] = await pool.execute(
    `SELECT COALESCE(MinStaffPerDay, 5) AS minStaffPerDay, COALESCE(MaxStaffPerDay, 12) AS maxStaffPerDay
     FROM restaurant WHERE RestaurantID = ? LIMIT 1`,
    [restaurantId]
  );
  return {
    minStaffPerDay: Number(rows[0]?.minStaffPerDay ?? 5),
    maxStaffPerDay: Number(rows[0]?.maxStaffPerDay ?? 12),
  };
};

const updateDailyCapacityConfig = async ({ minStaffPerDay, maxStaffPerDay }, actorUser) => {
  await ensureDailyCapacityColumns();
  const minVal = parseInt(minStaffPerDay, 10);
  const maxVal = parseInt(maxStaffPerDay, 10);
  if (!Number.isFinite(minVal) || !Number.isFinite(maxVal) || minVal < 1 || maxVal < minVal || maxVal > 100) {
    throw Object.assign(new Error('Định mức nhân viên/ngày không hợp lệ (1 <= Tối thiểu <= Tối đa <= 100).'), { statusCode: 400 });
  }
  await pool.execute(
    `UPDATE restaurant SET MinStaffPerDay = ?, MaxStaffPerDay = ? WHERE RestaurantID = ?`,
    [minVal, maxVal, actorUser.restaurantId || 1]
  );
  await activityLogService.logStaffAction(actorUser, {
    entityType: 'Attendance',
    entityId: actorUser.restaurantId || 1,
    action: 'SHIFT_CAPACITY_UPDATE',
    severity: LOG_SEVERITY.INFO,
    description: `Cập nhật định mức nhân sự/ngày: tối thiểu ${minVal}, tối đa ${maxVal} nhân viên.`,
  });
  return { minStaffPerDay: minVal, maxStaffPerDay: maxVal };
};

const getClientIp = (req) => {
  // Rely on Express req.ip (with app.set('trust proxy', 1)), never trust arbitrary client body IP
  return normalizeIp(req.ip || req.socket?.remoteAddress || '');
};

const listWifiIps = async (restaurantId = 1) => {
  const [rows] = await pool.execute(
    `SELECT w.WifiIPID, w.Label, w.IPAddress, w.IsActive, w.CreatedAt, s.FullName AS CreatedByName
     FROM restaurant_wifi_ip w
     LEFT JOIN staff s ON w.CreatedBy = s.StaffID
     WHERE w.RestaurantID = ?
     ORDER BY w.WifiIPID DESC`,
    [restaurantId]
  );
  return rows;
};

const addWifiIp = async ({ label, ipAddress }, actorUser) => {
  const cleanIp = normalizeIp(ipAddress);
  if (!label || !cleanIp) {
    throw Object.assign(new Error('Tên điểm mạng và địa chỉ IP là bắt buộc.'), { statusCode: 400 });
  }
  const [result] = await pool.execute(
    `INSERT INTO restaurant_wifi_ip (RestaurantID, Label, IPAddress, IsActive, CreatedBy)
     VALUES (?, ?, ?, 1, ?)`,
    [actorUser.restaurantId || 1, String(label).trim(), cleanIp, actorUser.staffId]
  );
  await activityLogService.logStaffAction(actorUser, {
    entityType: 'WifiIP',
    entityId: result.insertId,
    action: 'WIFI_IP_ADD',
    severity: LOG_SEVERITY.WARNING,
    description: `Thêm IP Wi-Fi chấm công "${label}" (${cleanIp}).`,
  });
  return { wifiIpId: result.insertId, label, ipAddress: cleanIp };
};

const updateWifiIp = async (wifiIpId, { label, ipAddress, isActive }, actorUser) => {
  const cleanIp = ipAddress !== undefined ? normalizeIp(ipAddress) : null;
  await pool.execute(
    `UPDATE restaurant_wifi_ip
     SET Label = COALESCE(?, Label),
         IPAddress = COALESCE(?, IPAddress),
         IsActive = COALESCE(?, IsActive)
     WHERE WifiIPID = ?`,
    [label ? String(label).trim() : null, cleanIp, isActive !== undefined ? (isActive ? 1 : 0) : null, wifiIpId]
  );
  await activityLogService.logStaffAction(actorUser, {
    entityType: 'WifiIP',
    entityId: Number(wifiIpId),
    action: 'WIFI_IP_UPDATE',
    severity: LOG_SEVERITY.WARNING,
    description: `Cập nhật cấu hình IP Wi-Fi #${wifiIpId}.`,
  });
  return { wifiIpId: Number(wifiIpId) };
};

const verifyAllowedIp = async (clientIp, restaurantId = 1) => {
  const [rows] = await pool.execute(
    `SELECT WifiIPID, Label, IPAddress FROM restaurant_wifi_ip WHERE RestaurantID = ? AND IsActive = 1`,
    [restaurantId]
  );
  const matched = rows.find((r) => normalizeIp(r.IPAddress) === clientIp);
  if (!matched) {
    const err = new Error(`IP mạng hiện tại (${clientIp || 'không xác định'}) không thuộc Wi-Fi hợp lệ của nhà hàng. Không thể chấm công!`);
    err.statusCode = 403;
    throw err;
  }
  return matched;
};

const checkIn = async (req, actorUser) => {
  const clientIp = getClientIp(req);
  await verifyAllowedIp(clientIp, actorUser.restaurantId || 1);

  const [openRows] = await pool.execute(
    `SELECT AttendanceID, CheckInTime FROM attendance WHERE StaffID = ? AND CheckOutTime IS NULL ORDER BY AttendanceID DESC LIMIT 1`,
    [actorUser.staffId]
  );
  if (openRows.length > 0) {
    throw Object.assign(new Error('Bạn đang trong ca làm việc (đã check-in và chưa check-out).'), { statusCode: 409 });
  }

  // Tự động gắn Khu vực & Ca làm được duyệt cho ngày hôm nay (nếu có)
  const [shiftRows] = await pool.execute(
    `SELECT AssignedAreaID, ShiftID
     FROM staff_shift_registration
     WHERE StaffID = ? AND WorkDate = CURDATE() AND Status = 'APPROVED'
     ORDER BY RegistrationID DESC LIMIT 1`,
    [actorUser.staffId]
  );
  const assignedAreaId = shiftRows[0]?.AssignedAreaID || null;
  const shiftId = shiftRows[0]?.ShiftID || null;

  const [result] = await pool.execute(
    `INSERT INTO attendance (StaffID, AssignedAreaID, ShiftID, WorkDate, CheckInTime, CheckInIP, Status, Note)
     VALUES (?, ?, ?, CURDATE(), NOW(), ?, 'PENDING', ?)`,
    [actorUser.staffId, assignedAreaId, shiftId, clientIp, req.body?.note ? String(req.body.note).trim() : null]
  );

  await pool.execute(
    `INSERT INTO attendance_history (AttendanceID, ChangedBy, Action, Reason, NewValue, IPAddress)
     VALUES (?, ?, 'CHECK_IN', 'Nhân viên check-in ca làm việc', ?, ?)`,
    [result.insertId, actorUser.staffId, JSON.stringify({ checkInIP: clientIp }), clientIp]
  );

  await activityLogService.logStaffAction(actorUser, {
    entityType: 'Attendance',
    entityId: result.insertId,
    action: 'ATTENDANCE_CHECK_IN',
    severity: LOG_SEVERITY.INFO,
    description: `Check-in ca làm việc (IP: ${clientIp}).`,
  });

  return { attendanceId: result.insertId, checkInIP: clientIp, status: ATTENDANCE_STATUS.PENDING };
};

const checkOut = async (req, actorUser) => {
  const clientIp = getClientIp(req);
  await verifyAllowedIp(clientIp, actorUser.restaurantId || 1);

  const [openRows] = await pool.execute(
    `SELECT AttendanceID, CheckInTime FROM attendance WHERE StaffID = ? AND CheckOutTime IS NULL ORDER BY AttendanceID DESC LIMIT 1`,
    [actorUser.staffId]
  );
  if (openRows.length === 0) {
    throw Object.assign(new Error('Không tìm thấy ca làm việc đang mở để check-out.'), { statusCode: 409 });
  }

  const att = openRows[0];
  await pool.execute(
    `UPDATE attendance
     SET CheckOutTime = NOW(),
         CheckOutIP = ?,
         TotalMinutes = GREATEST(0, TIMESTAMPDIFF(MINUTE, CheckInTime, NOW()))
     WHERE AttendanceID = ?`,
    [clientIp, att.AttendanceID]
  );

  const [updated] = await pool.execute(`SELECT TotalMinutes, CheckOutTime FROM attendance WHERE AttendanceID = ?`, [att.AttendanceID]);
  await pool.execute(
    `INSERT INTO attendance_history (AttendanceID, ChangedBy, Action, Reason, NewValue, IPAddress)
     VALUES (?, ?, 'CHECK_OUT', 'Nhân viên check-out kết thúc ca', ?, ?)`,
    [att.AttendanceID, actorUser.staffId, JSON.stringify({ checkOutIP: clientIp, totalMinutes: updated[0]?.TotalMinutes || 0 }), clientIp]
  );

  await activityLogService.logStaffAction(actorUser, {
    entityType: 'Attendance',
    entityId: att.AttendanceID,
    action: 'ATTENDANCE_CHECK_OUT',
    severity: LOG_SEVERITY.INFO,
    description: `Check-out ca làm việc (${updated[0]?.TotalMinutes || 0} phút, IP: ${clientIp}).`,
  });

  return { attendanceId: att.AttendanceID, checkOutIP: clientIp, totalMinutes: updated[0]?.TotalMinutes || 0 };
};

const getMyAttendance = async (actorUser) => {
  const [rows] = await pool.execute(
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
    [actorUser.staffId]
  );
  const totalMinutes = rows.reduce((sum, r) => sum + Number(r.TotalMinutes || 0), 0);
  return { records: rows, totalMinutes, totalHours: Math.round((totalMinutes / 60) * 100) / 100 };
};

const listAttendance = async ({ staffId = null, status = null, month = null, date = null } = {}) => {
  const where = ['1=1'];
  const params = [];
  if (staffId) { where.push('a.StaffID = ?'); params.push(Number(staffId)); }
  if (status) { where.push('a.Status = ?'); params.push(status); }
  if (date) { where.push('a.WorkDate = ?'); params.push(date); }
  if (month) { where.push("DATE_FORMAT(a.WorkDate, '%Y-%m') = ?"); params.push(month); }

  const [rows] = await pool.execute(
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

const reviewAttendance = async (attendanceId, { status, note = '' }, actorUser, req) => {
  const valid = [ATTENDANCE_STATUS.CONFIRMED, ATTENDANCE_STATUS.REJECTED, ATTENDANCE_STATUS.NEEDS_ADJUSTMENT];
  if (!valid.includes(status)) {
    throw Object.assign(new Error('Trạng thái duyệt chấm công không hợp lệ.'), { statusCode: 400 });
  }

  const [rows] = await pool.execute(`SELECT * FROM attendance WHERE AttendanceID = ? LIMIT 1`, [attendanceId]);
  const current = rows[0];
  if (!current) throw Object.assign(new Error('Không tìm thấy bản ghi chấm công.'), { statusCode: 404 });

  await pool.execute(
    `UPDATE attendance SET Status = ?, Note = COALESCE(NULLIF(?, ''), Note), ReviewedBy = ?, ReviewedAt = NOW() WHERE AttendanceID = ?`,
    [status, note, actorUser.staffId, attendanceId]
  );
  await activityLogService.logStaffAction(actorUser, {
    entityType: 'Attendance',
    entityId: Number(attendanceId),
    action: 'ATTENDANCE_REVIEW',
    severity: status === ATTENDANCE_STATUS.REJECTED ? LOG_SEVERITY.WARNING : LOG_SEVERITY.INFO,
    description: `${status === ATTENDANCE_STATUS.CONFIRMED ? 'Xác nhận' : status === ATTENDANCE_STATUS.REJECTED ? 'Từ chối' : 'Yêu cầu điều chỉnh'} chấm công #${attendanceId}.`,
    oldValue: { status: current.Status },
    newValue: { status, note },
  });

  await pool.execute(
    `INSERT INTO attendance_history (AttendanceID, ChangedBy, Action, Reason, OldValue, NewValue, IPAddress)
     VALUES (?, ?, 'REVIEW', ?, ?, ?, ?)`,
    [
      attendanceId, actorUser.staffId, note || `Chuyển trạng thái sang ${status}`,
      JSON.stringify({ status: current.Status }),
      JSON.stringify({ status }),
      getClientIp(req),
    ]
  );
  return { attendanceId: Number(attendanceId), status };
};

const adjustAttendance = async (attendanceId, { checkInTime, checkOutTime, reason, note }, actorUser, req) => {
  if (!reason || String(reason).trim().length < 3) {
    throw Object.assign(new Error('Bắt buộc nhập lý do khi điều chỉnh giờ chấm công.'), { statusCode: 400 });
  }
  const [rows] = await pool.execute(`SELECT * FROM attendance WHERE AttendanceID = ? LIMIT 1`, [attendanceId]);
  const current = rows[0];
  if (!current) throw Object.assign(new Error('Không tìm thấy bản ghi chấm công.'), { statusCode: 404 });

  const nextIn = checkInTime || current.CheckInTime;
  const nextOut = checkOutTime || current.CheckOutTime;

  await pool.execute(
    `UPDATE attendance
     SET CheckInTime = ?,
         CheckOutTime = ?,
         TotalMinutes = CASE WHEN ? IS NOT NULL THEN GREATEST(0, TIMESTAMPDIFF(MINUTE, ?, ?)) ELSE TotalMinutes END,
         Status = 'ADJUSTED',
         Note = COALESCE(NULLIF(?, ''), Note),
         ReviewedBy = ?,
         ReviewedAt = NOW()
     WHERE AttendanceID = ?`,
    [nextIn, nextOut, nextOut, nextIn, nextOut, note || reason, actorUser.staffId, attendanceId]
  );

  await pool.execute(
    `INSERT INTO attendance_history (AttendanceID, ChangedBy, Action, Reason, OldValue, NewValue, IPAddress)
     VALUES (?, ?, 'ADJUST', ?, ?, ?, ?)`,
    [
      attendanceId, actorUser.staffId, String(reason).trim(),
      JSON.stringify({ checkInTime: current.CheckInTime, checkOutTime: current.CheckOutTime, status: current.Status }),
      JSON.stringify({ checkInTime: nextIn, checkOutTime: nextOut, status: 'ADJUSTED' }),
      getClientIp(req),
    ]
  );

  await activityLogService.logStaffAction(actorUser, {
    entityType: 'Attendance',
    entityId: Number(attendanceId),
    action: 'ATTENDANCE_ADJUST',
    severity: LOG_SEVERITY.WARNING,
    description: `Điều chỉnh giờ công #${attendanceId}: ${reason}`,
  });

  return { attendanceId: Number(attendanceId), status: ATTENDANCE_STATUS.ADJUSTED };
};

const getAttendanceHistory = async (attendanceId) => {
  const [rows] = await pool.execute(
    `SELECT h.*, s.FullName AS ChangedByName
     FROM attendance_history h
     LEFT JOIN staff s ON h.ChangedBy = s.StaffID
     WHERE h.AttendanceID = ?
     ORDER BY h.HistoryID DESC`,
    [attendanceId]
  );
  return rows;
};

const deleteWifiIp = async (wifiIpId) => {
  await pool.execute(`DELETE FROM restaurant_wifi_ip WHERE WifiIPID = ?`, [wifiIpId]);
};

let standardShiftsEnsured = false;
const ensureStandardWorkShifts = async () => {
  if (standardShiftsEnsured) return;
  try {
    const standardShifts = [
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
    for (const s of standardShifts) {
      await pool.execute(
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

const listShifts = async (actorUser = null) => {
  await ensureStandardWorkShifts();
  const roleCode = actorUser?.roleCode;
  let where = 'IsActive = 1';
  if (roleCode === 'Kitchen') {
    where += " AND RoleScope = 'Kitchen'";
  } else if (roleCode === 'Waiter' || roleCode === 'Cashier') {
    where += " AND RoleScope IN ('Service', 'ALL')";
  }
  const [rows] = await pool.execute(`SELECT * FROM work_shift WHERE ${where} ORDER BY ShiftID ASC`);
  return rows;
};

const listRegistrations = async ({ workDate = null, status = null } = {}, actorUser) => {
  const isAdmin = actorUser.roleCode === 'RestaurantAdmin';
  const where = ['1=1'];
  const params = [];
  if (!isAdmin) {
    where.push('r.StaffID = ?');
    params.push(actorUser.staffId);
  }
  if (workDate) {
    where.push('r.WorkDate = ?');
    params.push(workDate);
  }
  if (status) {
    where.push('r.Status = ?');
    params.push(status);
  }
  const [rows] = await pool.execute(
    `SELECT r.*, s.FullName AS StaffName, s.Username, rl.RoleCode, rl.RoleName,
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
     LIMIT 150`,
    params
  );
  return rows;
};

const registerShift = async ({ shiftId, workDate, assignedAreaId = null, note = null }, actorUser) => {
  if (!shiftId || !workDate) {
    throw Object.assign(new Error('Vui lòng chọn ca làm việc và ngày làm.'), { statusCode: 400 });
  }
  const { maxStaffPerDay } = await getDailyCapacityConfig(actorUser.restaurantId || 1);
  const [cntRows] = await pool.execute(
    `SELECT COUNT(DISTINCT StaffID) AS cnt
     FROM staff_shift_registration
     WHERE WorkDate = ? AND Status != 'REJECTED' AND StaffID != ?`,
    [workDate, actorUser.staffId]
  );
  if (Number(cntRows[0]?.cnt || 0) >= maxStaffPerDay) {
    throw Object.assign(
      new Error(`Ngày ${workDate} đã đủ tối đa ${maxStaffPerDay} nhân viên đăng ký.`),
      { statusCode: 409 }
    );
  }
  try {
    const [res] = await pool.execute(
      `INSERT INTO staff_shift_registration (StaffID, ShiftID, WorkDate, AssignedAreaID, Status, Note)
       VALUES (?, ?, ?, ?, 'PENDING', ?)`,
      [actorUser.staffId, Number(shiftId), workDate, assignedAreaId ? Number(assignedAreaId) : null, note ? String(note).trim() : null]
    );
    await notificationService.createNotification({
      targetRole: 'RestaurantAdmin',
      type: 'SHIFT_REGISTRATION',
      title: 'Đăng ký ca làm việc mới',
      message: `${actorUser.fullName} đã đăng ký ca làm ngày ${workDate}.`,
      referenceType: 'ShiftRegistration',
      referenceId: res.insertId,
    });
    await activityLogService.logStaffAction(actorUser, {
      entityType: 'ShiftRegistration',
      entityId: res.insertId,
      action: 'SHIFT_REGISTER',
      severity: LOG_SEVERITY.INFO,
      description: `${actorUser.fullName} đăng ký ca làm việc ngày ${workDate}.`,
      newValue: { shiftId: Number(shiftId), workDate },
    });
    return { registrationId: res.insertId, status: 'PENDING' };
  } catch (err) {
    if (err.code === 'ER_DUP_ENTRY') {
      throw Object.assign(new Error('Bạn đã đăng ký ca này trong ngày rồi.'), { statusCode: 409 });
    }
    throw err;
  }
};

const assignAndReviewRegistration = async (registrationId, { status = 'APPROVED', assignedAreaId = null, note = null }, actorUser) => {
  if (!['APPROVED', 'REJECTED'].includes(status)) {
    throw Object.assign(new Error('Trạng thái không hợp lệ.'), { statusCode: 400 });
  }
  if (status === 'APPROVED' && !assignedAreaId) {
    throw Object.assign(new Error('Vui lòng chọn Khu vực phân công cho nhân viên trước khi duyệt.'), { statusCode: 400 });
  }
  await pool.execute(
    `UPDATE staff_shift_registration
     SET Status = ?, AssignedAreaID = ?, Note = COALESCE(NULLIF(?, ''), Note), ReviewedBy = ?, ReviewedAt = NOW()
     WHERE RegistrationID = ?`,
    [status, assignedAreaId ? Number(assignedAreaId) : null, note || '', actorUser.staffId, registrationId]
  );
  await activityLogService.logStaffAction(actorUser, {
    entityType: 'Attendance',
    entityId: Number(registrationId),
    action: 'SHIFT_ASSIGN_REVIEW',
    severity: LOG_SEVERITY.INFO,
    description: `${status === 'APPROVED' ? 'Duyệt & phân công khu vực' : 'Từ chối'} lịch đăng ký ca #${registrationId}.`,
  });
  return { registrationId: Number(registrationId), status, assignedAreaId };
};

module.exports = {
  getClientIp,
  getDailyCapacityConfig,
  updateDailyCapacityConfig,
  listWifiIps,
  addWifiIp,
  updateWifiIp,
  deleteWifiIp,
  listShifts,
  listRegistrations,
  registerShift,
  assignAndReviewRegistration,
  checkIn,
  checkOut,
  getMyAttendance,
  listAttendance,
  reviewAttendance,
  adjustAttendance,
  getAttendanceHistory,
};
