'use strict';

const optionService = require('../services/option.service');

const listGroups = async (req, res, next) => {
  try {
    const data = await optionService.listOptionGroups(req.user);
    res.status(200).json({ success: true, data });
  } catch (err) {
    next(err);
  }
};

const createGroup = async (req, res, next) => {
  try {
    const data = await optionService.createOptionGroup(req.body, req.user);
    res.status(201).json({ success: true, message: 'Tạo nhóm tùy chọn thành công.', data });
  } catch (err) {
    next(err);
  }
};

const updateGroup = async (req, res, next) => {
  try {
    await optionService.updateOptionGroup(req.params.groupId, req.body, req.user);
    res.status(200).json({ success: true, message: 'Cập nhật nhóm tùy chọn thành công.' });
  } catch (err) {
    next(err);
  }
};

const deleteGroup = async (req, res, next) => {
  try {
    await optionService.deleteOptionGroup(req.params.groupId, req.user);
    res.status(200).json({ success: true, message: 'Đã ngừng kích hoạt nhóm tùy chọn.' });
  } catch (err) {
    next(err);
  }
};

const createValue = async (req, res, next) => {
  try {
    const data = await optionService.createOptionValue(req.body, req.user);
    res.status(201).json({ success: true, message: 'Thêm tùy chọn thành công.', data });
  } catch (err) {
    next(err);
  }
};

const updateValue = async (req, res, next) => {
  try {
    await optionService.updateOptionValue(req.params.valueId, req.body, req.user);
    res.status(200).json({ success: true, message: 'Cập nhật tùy chọn thành công.' });
  } catch (err) {
    next(err);
  }
};

const deleteValue = async (req, res, next) => {
  try {
    await optionService.deleteOptionValue(req.params.valueId, req.user);
    res.status(200).json({ success: true, message: 'Đã ngừng kích hoạt tùy chọn.' });
  } catch (err) {
    next(err);
  }
};

module.exports = {
  listGroups,
  createGroup,
  updateGroup,
  deleteGroup,
  createValue,
  updateValue,
  deleteValue,
};
