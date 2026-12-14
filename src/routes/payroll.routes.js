'use strict';

const express = require('express');
const router = express.Router();
const payrollController = require('../controllers/payroll.controller');
const { authenticate } = require('../middlewares/authMiddleware');
const { requireRole } = require('../middlewares/roleMiddleware');

// Nhân viên chỉ được xem bảng lương cá nhân (Read-only)
router.get('/my', authenticate, requireRole('Waiter', 'Cashier', 'Kitchen', 'RestaurantAdmin'), payrollController.getMyPayroll);

// Chỉ Quản lý nhà hàng (RestaurantAdmin) mới được xem tổng hợp & chỉnh sửa công thức/phép tính
router.get('/summary', authenticate, requireRole('RestaurantAdmin'), payrollController.getSummary);
router.put('/rules', authenticate, requireRole('RestaurantAdmin'), payrollController.updateRules);
router.put('/adjustments/:staffId', authenticate, requireRole('RestaurantAdmin'), payrollController.updateAdjustment);

module.exports = router;
