'use strict';

const express = require('express');
const router = express.Router();
const attendanceService = require('../services/attendance.service');
const { authenticate } = require('../middlewares/authMiddleware');
const { requireRole } = require('../middlewares/roleMiddleware');

// Wi-Fi IP config (RestaurantAdmin)
router.get('/wifi-ips', authenticate, requireRole('RestaurantAdmin'), async (req, res, next) => {
  try {
    const data = await attendanceService.listWifiIps(req.user.restaurantId || 1);
    res.status(200).json({ success: true, data, currentClientIp: attendanceService.getClientIp(req) });
  } catch (err) { next(err); }
});

router.post('/wifi-ips', authenticate, requireRole('RestaurantAdmin'), async (req, res, next) => {
  try {
    const data = await attendanceService.addWifiIp(req.body, req.user);
    res.status(201).json({ success: true, message: 'Thêm IP Wi-Fi thành công.', data });
  } catch (err) { next(err); }
});

router.put('/wifi-ips/:wifiIpId', authenticate, requireRole('RestaurantAdmin'), async (req, res, next) => {
  try {
    const data = await attendanceService.updateWifiIp(req.params.wifiIpId, req.body, req.user);
    res.status(200).json({ success: true, message: 'Cập nhật IP Wi-Fi thành công.', data });
  } catch (err) { next(err); }
});

// Staff personal attendance (Waiter, Cashier, Kitchen, RestaurantAdmin)
router.get('/my', authenticate, requireRole('Waiter', 'Cashier', 'Kitchen', 'RestaurantAdmin'), async (req, res, next) => {
  try {
    const data = await attendanceService.getMyAttendance(req.user);
    res.status(200).json({ success: true, data: { ...data, currentClientIp: attendanceService.getClientIp(req) } });
  } catch (err) { next(err); }
});

router.post('/check-in', authenticate, requireRole('Waiter', 'Cashier', 'Kitchen', 'RestaurantAdmin'), async (req, res, next) => {
  try {
    const data = await attendanceService.checkIn(req, req.user);
    res.status(201).json({ success: true, message: 'Check-in thành công!', data });
  } catch (err) { next(err); }
});

router.post('/check-out', authenticate, requireRole('Waiter', 'Cashier', 'Kitchen', 'RestaurantAdmin'), async (req, res, next) => {
  try {
    const data = await attendanceService.checkOut(req, req.user);
    res.status(200).json({ success: true, message: 'Check-out thành công!', data });
  } catch (err) { next(err); }
});

// Manager review & adjustment
router.get('/', authenticate, requireRole('RestaurantAdmin'), async (req, res, next) => {
  try {
    const data = await attendanceService.listAttendance(req.query);
    res.status(200).json({ success: true, data });
  } catch (err) { next(err); }
});

router.patch('/:attendanceId/review', authenticate, requireRole('RestaurantAdmin'), async (req, res, next) => {
  try {
    const data = await attendanceService.reviewAttendance(req.params.attendanceId, req.body, req.user, req);
    res.status(200).json({ success: true, message: 'Đã cập nhật trạng thái duyệt chấm công.', data });
  } catch (err) { next(err); }
});

router.put('/:attendanceId/adjust', authenticate, requireRole('RestaurantAdmin'), async (req, res, next) => {
  try {
    const data = await attendanceService.adjustAttendance(req.params.attendanceId, req.body, req.user, req);
    res.status(200).json({ success: true, message: 'Đã điều chỉnh giờ công và lưu lịch sử.', data });
  } catch (err) { next(err); }
});

router.get('/:attendanceId/history', authenticate, requireRole('RestaurantAdmin'), async (req, res, next) => {
  try {
    const data = await attendanceService.getAttendanceHistory(req.params.attendanceId);
    res.status(200).json({ success: true, data });
  } catch (err) { next(err); }
});

module.exports = router;
