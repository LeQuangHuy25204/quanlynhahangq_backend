'use strict';

const express = require('express');
const router = express.Router();
const { pool } = require('../config/db');
const { authenticate } = require('../middlewares/authMiddleware');
const { requireRole } = require('../middlewares/roleMiddleware');
const activityLogService = require('../services/activityLog.service');
const { LOG_SEVERITY } = require('../constants/status');

/**
 * GET /api/options/groups
 * Lấy danh sách nhóm tùy chọn kèm các giá trị tùy chọn con.
 */
router.get('/groups', authenticate, requireRole('RestaurantAdmin', 'Kitchen', 'Waiter'), async (req, res, next) => {
  try {
    const restaurantId = req.user.restaurantId || 1;
    const [groups] = await pool.execute(
      `SELECT OptionGroupID, Name, SelectionType, IsRequired, MinSelect, MaxSelect, IsActive
       FROM option_group WHERE RestaurantID = ? ORDER BY OptionGroupID ASC`,
      [restaurantId]
    );
    const [values] = await pool.execute(
      `SELECT OptionValueID, OptionGroupID, Name, ExtraPrice, IsActive, SortOrder
       FROM option_value ORDER BY SortOrder ASC, OptionValueID ASC`
    );

    const valMap = new Map();
    for (const v of values) {
      if (!valMap.has(v.OptionGroupID)) valMap.set(v.OptionGroupID, []);
      valMap.get(v.OptionGroupID).push({
        optionValueId: v.OptionValueID,
        optionGroupId: v.OptionGroupID,
        name: v.Name,
        extraPrice: parseFloat(v.ExtraPrice) || 0,
        isActive: v.IsActive === 1,
        sortOrder: v.SortOrder,
      });
    }

    const data = groups.map((g) => ({
      optionGroupId: g.OptionGroupID,
      name: g.Name,
      selectionType: g.SelectionType,
      isRequired: g.IsRequired === 1,
      minSelect: g.MinSelect,
      maxSelect: g.MaxSelect,
      isActive: g.IsActive === 1,
      values: valMap.get(g.OptionGroupID) || [],
    }));
    res.status(200).json({ success: true, data });
  } catch (err) { next(err); }
});

router.post('/groups', authenticate, requireRole('RestaurantAdmin'), async (req, res, next) => {
  try {
    const { name, selectionType = 'SINGLE', isRequired = false, minSelect = 0, maxSelect = 1 } = req.body;
    if (!name) return res.status(400).json({ success: false, message: 'Tên nhóm tùy chọn là bắt buộc.' });
    const [result] = await pool.execute(
      `INSERT INTO option_group (RestaurantID, Name, SelectionType, IsRequired, MinSelect, MaxSelect, IsActive)
       VALUES (?, ?, ?, ?, ?, ?, 1)`,
      [req.user.restaurantId || 1, String(name).trim(), selectionType, isRequired ? 1 : 0, Number(minSelect) || 0, Number(maxSelect) || 1]
    );
    await activityLogService.logStaffAction(req.user, {
      entityType: 'OptionGroup',
      entityId: result.insertId,
      action: 'OPTION_GROUP_CREATE',
      severity: LOG_SEVERITY.INFO,
      description: `Tạo nhóm tùy chọn "${name}" (${selectionType}).`,
    });
    res.status(201).json({ success: true, message: 'Tạo nhóm tùy chọn thành công.', data: { optionGroupId: result.insertId } });
  } catch (err) { next(err); }
});

router.put('/groups/:groupId', authenticate, requireRole('RestaurantAdmin'), async (req, res, next) => {
  try {
    const { groupId } = req.params;
    const { name, selectionType, isRequired, minSelect, maxSelect, isActive } = req.body;
    await pool.execute(
      `UPDATE option_group
       SET Name = COALESCE(?, Name),
           SelectionType = COALESCE(?, SelectionType),
           IsRequired = COALESCE(?, IsRequired),
           MinSelect = COALESCE(?, MinSelect),
           MaxSelect = COALESCE(?, MaxSelect),
           IsActive = COALESCE(?, IsActive)
       WHERE OptionGroupID = ?`,
      [
        name ? String(name).trim() : null,
        selectionType || null,
        isRequired !== undefined ? (isRequired ? 1 : 0) : null,
        minSelect !== undefined ? Number(minSelect) : null,
        maxSelect !== undefined ? Number(maxSelect) : null,
        isActive !== undefined ? (isActive ? 1 : 0) : null,
        groupId,
      ]
    );
    res.status(200).json({ success: true, message: 'Cập nhật nhóm tùy chọn thành công.' });
  } catch (err) { next(err); }
});

router.delete('/groups/:groupId', authenticate, requireRole('RestaurantAdmin'), async (req, res, next) => {
  try {
    await pool.execute(`UPDATE option_group SET IsActive = 0 WHERE OptionGroupID = ?`, [req.params.groupId]);
    res.status(200).json({ success: true, message: 'Đã ngừng kích hoạt nhóm tùy chọn.' });
  } catch (err) { next(err); }
});

router.post('/values', authenticate, requireRole('RestaurantAdmin'), async (req, res, next) => {
  try {
    const { optionGroupId, name, extraPrice = 0, sortOrder = 0 } = req.body;
    if (!optionGroupId || !name) {
      return res.status(400).json({ success: false, message: 'optionGroupId và name là bắt buộc.' });
    }
    const [result] = await pool.execute(
      `INSERT INTO option_value (OptionGroupID, Name, ExtraPrice, IsActive, SortOrder) VALUES (?, ?, ?, 1, ?)`,
      [optionGroupId, String(name).trim(), parseFloat(extraPrice) || 0, Number(sortOrder) || 0]
    );
    res.status(201).json({ success: true, message: 'Thêm tùy chọn thành công.', data: { optionValueId: result.insertId } });
  } catch (err) { next(err); }
});

router.put('/values/:valueId', authenticate, requireRole('RestaurantAdmin'), async (req, res, next) => {
  try {
    const { name, extraPrice, isActive, sortOrder } = req.body;
    await pool.execute(
      `UPDATE option_value
       SET Name = COALESCE(?, Name),
           ExtraPrice = COALESCE(?, ExtraPrice),
           IsActive = COALESCE(?, IsActive),
           SortOrder = COALESCE(?, SortOrder)
       WHERE OptionValueID = ?`,
      [
        name ? String(name).trim() : null,
        extraPrice !== undefined ? parseFloat(extraPrice) : null,
        isActive !== undefined ? (isActive ? 1 : 0) : null,
        sortOrder !== undefined ? Number(sortOrder) : null,
        req.params.valueId,
      ]
    );
    res.status(200).json({ success: true, message: 'Cập nhật tùy chọn thành công.' });
  } catch (err) { next(err); }
});

router.delete('/values/:valueId', authenticate, requireRole('RestaurantAdmin'), async (req, res, next) => {
  try {
    await pool.execute(`UPDATE option_value SET IsActive = 0 WHERE OptionValueID = ?`, [req.params.valueId]);
    res.status(200).json({ success: true, message: 'Đã ngừng kích hoạt tùy chọn.' });
  } catch (err) { next(err); }
});

module.exports = router;
