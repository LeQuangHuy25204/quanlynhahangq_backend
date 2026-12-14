'use strict';

const payrollService = require('../services/payroll.service');

const getMyPayroll = async (req, res, next) => {
  try {
    const data = await payrollService.getMyPayroll(req.query.month, req.user);
    res.status(200).json({ success: true, data });
  } catch (err) {
    next(err);
  }
};

const getSummary = async (req, res, next) => {
  try {
    const data = await payrollService.getAdminPayrollSummary(req.query.month, req.user);
    res.status(200).json({ success: true, data });
  } catch (err) {
    next(err);
  }
};

const updateRules = async (req, res, next) => {
  try {
    const data = await payrollService.updatePayrollRules(req.body.rules, req.user);
    res.status(200).json({ success: true, message: 'Đã cập nhật công thức tính lương!', data });
  } catch (err) {
    next(err);
  }
};

const updateAdjustment = async (req, res, next) => {
  try {
    const data = await payrollService.updateStaffAdjustment(req.params.staffId, req.body, req.user);
    res.status(200).json({ success: true, message: 'Đã cập nhật bảng lương nhân viên!', data });
  } catch (err) {
    next(err);
  }
};

module.exports = {
  getMyPayroll,
  getSummary,
  updateRules,
  updateAdjustment,
};
