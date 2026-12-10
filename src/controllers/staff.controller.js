'use strict';

const staffService = require('../services/staff.service');

const createStaff = async (req, res, next) => {
  try {
    const data = await staffService.createStaff(req.body, req.user);
    res.status(201).json({ success: true, message: 'Tạo tài khoản nhân viên thành công.', data });
  } catch (err) { next(err); }
};

const getAllStaff = async (req, res, next) => {
  try {
    const data = await staffService.getAllStaff(req.user);
    res.status(200).json({ success: true, message: 'Lấy danh sách nhân viên thành công.', data });
  } catch (err) { next(err); }
};

const updateStaff = async (req, res, next) => {
  try {
    const data = await staffService.updateStaff(req.params.staffId, req.body, req.user);
    res.status(200).json({ success: true, message: 'Cập nhật thông tin nhân viên thành công.', data });
  } catch (err) { next(err); }
};

const toggleStaffStatus = async (req, res, next) => {
  try {
    const data = await staffService.toggleStaffStatus(req.params.staffId, req.body.status, req.user);
    res.status(200).json({ success: true, message: data.message, data });
  } catch (err) { next(err); }
};

const getMyProfile = async (req, res, next) => {
  try {
    const data = await staffService.getMyProfile(req.user);
    res.status(200).json({ success: true, data });
  } catch (err) { next(err); }
};

const updateMyProfile = async (req, res, next) => {
  try {
    const data = await staffService.updateMyProfile(req.body, req.user);
    res.status(200).json({ success: true, message: 'Đã cập nhật hồ sơ cá nhân!', data });
  } catch (err) { next(err); }
};

module.exports = { createStaff, getAllStaff, updateStaff, toggleStaffStatus, getMyProfile, updateMyProfile };
