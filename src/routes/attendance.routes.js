'use strict';

const express = require('express');
const router = express.Router();
const attendanceController = require('../controllers/attendance.controller');
const { authenticate } = require('../middlewares/authMiddleware');
const { requireRole } = require('../middlewares/roleMiddleware');

const ALL_STAFF = ['Waiter', 'Cashier', 'Kitchen', 'RestaurantAdmin'];

// Wi-Fi IP config (RestaurantAdmin)
router.get('/wifi-ips', authenticate, requireRole('RestaurantAdmin'), attendanceController.listWifiIps);
router.post('/wifi-ips', authenticate, requireRole('RestaurantAdmin'), attendanceController.addWifiIp);
router.put('/wifi-ips/:wifiIpId', authenticate, requireRole('RestaurantAdmin'), attendanceController.updateWifiIp);
router.delete('/wifi-ips/:wifiIpId', authenticate, requireRole('RestaurantAdmin'), attendanceController.deleteWifiIp);

// Ca làm việc & Đăng ký lịch làm + Phân công khu vực
router.get('/capacity', authenticate, requireRole(...ALL_STAFF), attendanceController.getCapacity);
router.put('/capacity', authenticate, requireRole('RestaurantAdmin'), attendanceController.updateCapacity);
router.get('/calendar-summary', authenticate, requireRole(...ALL_STAFF), attendanceController.getCalendarSummary);
router.get('/shifts', authenticate, requireRole(...ALL_STAFF), attendanceController.listShifts);
router.get('/registrations', authenticate, requireRole(...ALL_STAFF), attendanceController.listRegistrations);
router.post('/shifts/register', authenticate, requireRole(...ALL_STAFF), attendanceController.registerShift);
router.post('/registrations/admin-assign', authenticate, requireRole('RestaurantAdmin'), attendanceController.adminAssignShift);
router.patch('/registrations/:registrationId/assign', authenticate, requireRole('RestaurantAdmin'), attendanceController.assignRegistration);
router.delete('/registrations/:registrationId', authenticate, requireRole(...ALL_STAFF), attendanceController.cancelOwnRegistration);
router.post('/registrations/request-cancel-batch', authenticate, requireRole(...ALL_STAFF), attendanceController.requestCancelBatch);
router.post('/registrations/:registrationId/request-cancel', authenticate, requireRole(...ALL_STAFF), attendanceController.requestCancelRegistration);
router.post('/registrations/:registrationId/review-cancel', authenticate, requireRole('RestaurantAdmin'), attendanceController.reviewCancelRegistration);
router.delete('/registrations/:registrationId/admin-cancel', authenticate, requireRole('RestaurantAdmin'), attendanceController.adminCancelRegistration);
router.get('/my-assignment', authenticate, requireRole(...ALL_STAFF), attendanceController.getMyAssignment);

// Chấm công cá nhân
router.get('/my', authenticate, requireRole(...ALL_STAFF), attendanceController.getMyAttendance);
router.post('/check-in', authenticate, requireRole(...ALL_STAFF), attendanceController.checkIn);
router.post('/check-out', authenticate, requireRole(...ALL_STAFF), attendanceController.checkOut);

// Quản lý duyệt & điều chỉnh chấm công
router.get('/', authenticate, requireRole('RestaurantAdmin'), attendanceController.listAttendance);
router.patch('/:attendanceId/review', authenticate, requireRole('RestaurantAdmin'), attendanceController.reviewAttendance);
router.put('/:attendanceId/adjust', authenticate, requireRole('RestaurantAdmin'), attendanceController.adjustAttendance);
router.get('/:attendanceId/history', authenticate, requireRole('RestaurantAdmin'), attendanceController.getAttendanceHistory);

module.exports = router;
