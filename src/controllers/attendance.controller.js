'use strict';

const attendanceService = require('../services/attendance.service');

const listWifiIps = async (req, res, next) => {
  try {
    const ips = await attendanceService.listWifiIps(req.user.restaurantId || 1);
    res.status(200).json({ success: true, data: { ips, currentIp: attendanceService.getClientIp(req) } });
  } catch (err) {
    next(err);
  }
};

const addWifiIp = async (req, res, next) => {
  try {
    const data = await attendanceService.addWifiIp(req.body, req.user);
    res.status(201).json({ success: true, message: 'Thêm IP Wi-Fi thành công.', data });
  } catch (err) {
    next(err);
  }
};

const updateWifiIp = async (req, res, next) => {
  try {
    const data = await attendanceService.updateWifiIp(req.params.wifiIpId, req.body, req.user);
    res.status(200).json({ success: true, message: 'Cập nhật IP Wi-Fi thành công.', data });
  } catch (err) {
    next(err);
  }
};

const deleteWifiIp = async (req, res, next) => {
  try {
    await attendanceService.deleteWifiIp(req.params.wifiIpId);
    res.status(200).json({ success: true, message: 'Đã xóa IP Wi-Fi.' });
  } catch (err) {
    next(err);
  }
};

const getCapacity = async (req, res, next) => {
  try {
    const data = await attendanceService.getDailyCapacityConfig(req.user.restaurantId || 1);
    res.status(200).json({ success: true, data });
  } catch (err) {
    next(err);
  }
};

const updateCapacity = async (req, res, next) => {
  try {
    const data = await attendanceService.updateDailyCapacityConfig(req.body, req.user);
    res.status(200).json({ success: true, message: 'Đã cập nhật định mức & cổng đăng ký ca!', data });
  } catch (err) {
    next(err);
  }
};

const getCalendarSummary = async (req, res, next) => {
  try {
    const data = await attendanceService.getCalendarSummary(req.query.month, req.user);
    res.status(200).json({ success: true, data });
  } catch (err) {
    next(err);
  }
};

const listShifts = async (req, res, next) => {
  try {
    const data = await attendanceService.listShifts(req.user);
    res.status(200).json({ success: true, data });
  } catch (err) {
    next(err);
  }
};

const listRegistrations = async (req, res, next) => {
  try {
    const data = await attendanceService.listRegistrations(req.query, req.user);
    res.status(200).json({ success: true, data });
  } catch (err) {
    next(err);
  }
};

const registerShift = async (req, res, next) => {
  try {
    const data = await attendanceService.registerShift(req.body, req.user);
    res.status(201).json({ success: true, message: 'Đã gửi đăng ký lịch làm việc!', data });
  } catch (err) {
    next(err);
  }
};

const assignRegistration = async (req, res, next) => {
  try {
    const data = await attendanceService.assignAndReviewRegistration(req.params.registrationId, req.body, req.user);
    res.status(200).json({ success: true, message: 'Đã cập nhật phân công khu vực và duyệt lịch!', data });
  } catch (err) {
    next(err);
  }
};

const cancelOwnRegistration = async (req, res, next) => {
  try {
    const data = await attendanceService.cancelOwnRegistration(req.params.registrationId, req.user);
    res.status(200).json({ success: true, message: 'Đã hủy lịch đăng ký chờ duyệt.', data });
  } catch (err) {
    next(err);
  }
};

const requestCancelRegistration = async (req, res, next) => {
  try {
    const data = await attendanceService.requestCancelRegistration(req.params.registrationId, req.body, req.user);
    res.status(200).json({ success: true, message: 'Đã gửi yêu cầu xin hủy ca cho Quản lý.', data });
  } catch (err) {
    next(err);
  }
};

const requestCancelBatch = async (req, res, next) => {
  try {
    const data = await attendanceService.requestCancelRegistrationBatch(req.body, req.user);
    res.status(200).json({ success: true, message: `Đã gửi yêu cầu xin hủy ${data.count} ca cho Quản lý.`, data });
  } catch (err) {
    next(err);
  }
};

const reviewCancelRegistration = async (req, res, next) => {
  try {
    const data = await attendanceService.reviewCancelRequest(req.params.registrationId, req.body, req.user);
    const msg = data.deleted
      ? 'Đã duyệt yêu cầu hủy và xóa ca khỏi lịch làm việc!'
      : 'Đã từ chối yêu cầu hủy — giữ nguyên ca làm việc.';
    res.status(200).json({ success: true, message: msg, data });
  } catch (err) {
    next(err);
  }
};

const adminCancelRegistration = async (req, res, next) => {
  try {
    const data = await attendanceService.adminCancelApprovedShift(req.params.registrationId, req.body || {}, req.user);
    res.status(200).json({ success: true, message: 'Đã hủy và xóa ca khỏi lịch làm việc!', data });
  } catch (err) {
    next(err);
  }
};

const adminAssignShift = async (req, res, next) => {
  try {
    const data = await attendanceService.adminAssignShift(req.body, req.user);
    res.status(201).json({ success: true, message: 'Đã xếp ca trực tiếp cho nhân viên!', data });
  } catch (err) {
    next(err);
  }
};

const getMyAssignment = async (req, res, next) => {
  try {
    const areas = await attendanceService.getStaffCurrentAssignedAreas(req.user.staffId);
    res.status(200).json({ success: true, data: areas });
  } catch (err) {
    next(err);
  }
};

const getMyAttendance = async (req, res, next) => {
  try {
    const data = await attendanceService.getMyAttendance(req.user);
    res.status(200).json({ success: true, data: { ...data, currentIp: attendanceService.getClientIp(req) } });
  } catch (err) {
    next(err);
  }
};

const checkIn = async (req, res, next) => {
  try {
    const data = await attendanceService.checkIn(req, req.user);
    res.status(201).json({ success: true, message: 'Check-in thành công!', data });
  } catch (err) {
    next(err);
  }
};

const checkOut = async (req, res, next) => {
  try {
    const data = await attendanceService.checkOut(req, req.user);
    res.status(200).json({ success: true, message: 'Check-out thành công!', data });
  } catch (err) {
    next(err);
  }
};

const listAttendance = async (req, res, next) => {
  try {
    const data = await attendanceService.listAttendance(req.query);
    res.status(200).json({ success: true, data });
  } catch (err) {
    next(err);
  }
};

const reviewAttendance = async (req, res, next) => {
  try {
    const data = await attendanceService.reviewAttendance(req.params.attendanceId, req.body, req.user, req);
    res.status(200).json({ success: true, message: 'Đã cập nhật trạng thái duyệt chấm công.', data });
  } catch (err) {
    next(err);
  }
};

const adjustAttendance = async (req, res, next) => {
  try {
    const data = await attendanceService.adjustAttendance(req.params.attendanceId, req.body, req.user, req);
    res.status(200).json({ success: true, message: 'Đã điều chỉnh giờ công và lưu lịch sử.', data });
  } catch (err) {
    next(err);
  }
};

const getAttendanceHistory = async (req, res, next) => {
  try {
    const data = await attendanceService.getAttendanceHistory(req.params.attendanceId);
    res.status(200).json({ success: true, data });
  } catch (err) {
    next(err);
  }
};

module.exports = {
  listWifiIps,
  addWifiIp,
  updateWifiIp,
  deleteWifiIp,
  getCapacity,
  updateCapacity,
  getCalendarSummary,
  listShifts,
  listRegistrations,
  registerShift,
  assignRegistration,
  cancelOwnRegistration,
  requestCancelRegistration,
  requestCancelBatch,
  reviewCancelRegistration,
  adminCancelRegistration,
  adminAssignShift,
  getMyAssignment,
  getMyAttendance,
  checkIn,
  checkOut,
  listAttendance,
  reviewAttendance,
  adjustAttendance,
  getAttendanceHistory,
};
