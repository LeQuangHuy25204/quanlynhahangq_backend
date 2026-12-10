'use strict';

const express = require('express');
const router = express.Router();
const payrollService = require('../services/payroll.service');
const { authenticate } = require('../middlewares/authMiddleware');
const { requireRole } = require('../middlewares/roleMiddleware');

// Nhân viên chỉ được xem bảng lương cá nhân (Read-only)
router.get('/my', authenticate, requireRole('Waiter', 'Cashier', 'Kitchen', 'RestaurantAdmin'), async (req, res, next) => {
  try {
    const data = await payrollService.getMyPayroll(req.query.month, req.user);
    res.status(200).json({ success: true, data });
  } catch (err) { next(err); }
});

// Chỉ Quản lý nhà hàng (RestaurantAdmin) mới được xem tổng hợp & chỉnh sửa công thức/phép tính
router.get('/summary', authenticate, requireRole('RestaurantAdmin'), async (req, res, next) => {
  try {
    const data = await payrollService.getAdminPayrollSummary(req.query.month, req.user);
    res.status(200).json({ success: true, data });
  } catch (err) { next(err); }
});

router.put('/rules', authenticate, requireRole('RestaurantAdmin'), async (req, res, next) => {
  try {
    const data = await payrollService.updatePayrollRules(req.body.rules, req.user);
    res.status(200).json({ success: true, message: 'Đã cập nhật công thức tính lương!', data });
  } catch (err) { next(err); }
});

router.put('/adjustments/:staffId', authenticate, requireRole('RestaurantAdmin'), async (req, res, next) => {
  try {
    const data = await payrollService.updateStaffAdjustment(req.params.staffId, req.body, req.user);
    res.status(200).json({ success: true, message: 'Đã cập nhật bảng lương nhân viên!', data });
  } catch (err) { next(err); }
});

module.exports = router;
