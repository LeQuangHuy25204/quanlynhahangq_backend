'use strict';

const menuService = require('../services/menu.service');
const menuModel = require('../models/menu.model');

const getMenu = async (_req, res, next) => {
  try {
    const data = await menuService.getPublicMenu(1);
    res.status(200).json({ success: true, data });
  } catch (err) { next(err); }
};

const getAdminMenu = async (req, res, next) => {
  try {
    const data = await menuService.getAdminMenu(req.user);
    res.status(200).json({ success: true, data });
  } catch (err) { next(err); }
};

const getCategories = async (req, res, next) => {
  try {
    const data = await menuService.getCategories(req.user?.restaurantId || 1);
    res.status(200).json({ success: true, data });
  } catch (err) { next(err); }
};

const createCategory = async (req, res, next) => {
  try {
    const data = await menuService.createCategory(req.body, req.user);
    res.status(201).json({ success: true, message: 'Tạo danh mục thành công.', data });
  } catch (err) { next(err); }
};

const addMenuItem = async (req, res, next) => {
  try {
    const data = await menuService.addMenuItem(req.body, req.user);
    res.status(201).json({ success: true, message: 'Thêm món mới thành công.', data });
  } catch (err) { next(err); }
};

const updateMenuItem = async (req, res, next) => {
  try {
    const data = await menuService.updateMenuItem(req.params.menuItemId, req.body, req.user);
    res.status(200).json({ success: true, message: 'Cập nhật món ăn thành công.', data });
  } catch (err) { next(err); }
};

const setAvailability = async (req, res, next) => {
  try {
    const data = await menuService.setAvailability(req.params.menuItemId, req.body, req.user);
    res.status(200).json({ success: true, message: 'Cập nhật trạng thái món thành công.', data });
  } catch (err) { next(err); }
};

const setItemOptions = async (req, res, next) => {
  try {
    await menuModel.setMenuItemOptionGroups(req.params.menuItemId, req.body.optionGroupIds || []);
    res.status(200).json({ success: true, message: 'Cập nhật nhóm tùy chọn cho món thành công.' });
  } catch (err) { next(err); }
};

const getTags = async (req, res, next) => {
  try {
    const data = await menuService.getTags(req.user?.restaurantId || 1);
    res.status(200).json({ success: true, data });
  } catch (err) { next(err); }
};

const createTag = async (req, res, next) => {
  try {
    const data = await menuService.createTag(req.body, req.user);
    res.status(201).json({ success: true, message: 'Tạo tag thành công.', data });
  } catch (err) { next(err); }
};

const setItemTags = async (req, res, next) => {
  try {
    await menuModel.setMenuItemTags(req.params.menuItemId, req.body.tagIds || []);
    res.status(200).json({ success: true, message: 'Cập nhật tag cho món thành công.' });
  } catch (err) { next(err); }
};

module.exports = {
  getTags,
  createTag,
  setItemTags,
  getMenu,
  getAdminMenu,
  getCategories,
  createCategory,
  addMenuItem,
  updateMenuItem,
  setAvailability,
  setItemOptions,
};
