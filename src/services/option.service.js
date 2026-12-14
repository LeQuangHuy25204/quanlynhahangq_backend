'use strict';

const optionModel = require('../models/option.model');
const activityLogService = require('./activityLog.service');
const { getIO } = require('../utils/socket');
const { LOG_SEVERITY } = require('../constants/status');

const ALLOWED_SELECTION_TYPES = ['SINGLE', 'MULTIPLE'];

const listOptionGroups = async (actorUser) => {
  const restaurantId = actorUser?.restaurantId || 1;
  const groups = await optionModel.findOptionGroupsByRestaurant(restaurantId);
  const values = await optionModel.findAllOptionValues();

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

  return groups.map((g) => ({
    optionGroupId: g.OptionGroupID,
    name: g.Name,
    selectionType: g.SelectionType,
    isRequired: g.IsRequired === 1,
    minSelect: g.MinSelect,
    maxSelect: g.MaxSelect,
    isActive: g.IsActive === 1,
    values: valMap.get(g.OptionGroupID) || [],
  }));
};

const createOptionGroup = async ({ name, selectionType = 'SINGLE', isRequired = false, minSelect = 0, maxSelect = 1 }, actorUser) => {
  if (!name || !String(name).trim()) {
    throw Object.assign(new Error('Tên nhóm tùy chọn là bắt buộc.'), { statusCode: 400 });
  }
  const normalizedType = String(selectionType).toUpperCase();
  if (!ALLOWED_SELECTION_TYPES.includes(normalizedType)) {
    throw Object.assign(new Error('selectionType phải là SINGLE hoặc MULTIPLE.'), { statusCode: 400 });
  }
  const minVal = Math.max(0, Number(minSelect) || 0);
  const maxVal = Math.max(1, Number(maxSelect) || 1);
  if (minVal > maxVal) {
    throw Object.assign(new Error('minSelect không được lớn hơn maxSelect.'), { statusCode: 400 });
  }

  const optionGroupId = await optionModel.createOptionGroup({
    restaurantId: actorUser?.restaurantId || 1,
    name: String(name).trim(),
    selectionType: normalizedType,
    isRequired: Boolean(isRequired),
    minSelect: minVal,
    maxSelect: maxVal,
  });

  await activityLogService.logStaffAction(actorUser, {
    entityType: 'OptionGroup',
    entityId: optionGroupId,
    action: 'OPTION_GROUP_CREATE',
    severity: LOG_SEVERITY.INFO,
    description: `Tạo nhóm tùy chọn "${String(name).trim()}" (${normalizedType}).`,
  });
  getIO()?.emit('menu:updated', { optionGroupId });
  return { optionGroupId };
};

const updateOptionGroup = async (groupId, { name, selectionType, isRequired, minSelect, maxSelect, isActive }, actorUser) => {
  let normalizedType;
  if (selectionType !== undefined && selectionType !== null) {
    normalizedType = String(selectionType).toUpperCase();
    if (!ALLOWED_SELECTION_TYPES.includes(normalizedType)) {
      throw Object.assign(new Error('selectionType phải là SINGLE hoặc MULTIPLE.'), { statusCode: 400 });
    }
  }
  const parsedMin = minSelect !== undefined ? Math.max(0, Number(minSelect)) : undefined;
  const parsedMax = maxSelect !== undefined ? Math.max(1, Number(maxSelect)) : undefined;
  if (parsedMin !== undefined && parsedMax !== undefined && parsedMin > parsedMax) {
    throw Object.assign(new Error('minSelect không được lớn hơn maxSelect.'), { statusCode: 400 });
  }

  await optionModel.updateOptionGroup(groupId, {
    name: name ? String(name).trim() : undefined,
    selectionType: normalizedType,
    isRequired,
    minSelect: parsedMin,
    maxSelect: parsedMax,
    isActive,
  });

  await activityLogService.logStaffAction(actorUser, {
    entityType: 'OptionGroup',
    entityId: Number(groupId),
    action: 'OPTION_GROUP_UPDATE',
    severity: LOG_SEVERITY.INFO,
    description: `Cập nhật nhóm tùy chọn #${groupId}.`,
  });
  getIO()?.emit('menu:updated', { optionGroupId: Number(groupId) });
  return { optionGroupId: Number(groupId) };
};

const deleteOptionGroup = async (groupId, actorUser) => {
  await optionModel.deactivateOptionGroup(groupId);
  await activityLogService.logStaffAction(actorUser, {
    entityType: 'OptionGroup',
    entityId: Number(groupId),
    action: 'OPTION_GROUP_DEACTIVATE',
    severity: LOG_SEVERITY.WARNING,
    description: `Ngừng kích hoạt nhóm tùy chọn #${groupId}.`,
  });
  getIO()?.emit('menu:updated', { optionGroupId: Number(groupId) });
  return { optionGroupId: Number(groupId) };
};

const createOptionValue = async ({ optionGroupId, name, extraPrice = 0, sortOrder = 0 }, actorUser) => {
  if (!optionGroupId || !name || !String(name).trim()) {
    throw Object.assign(new Error('optionGroupId và name là bắt buộc.'), { statusCode: 400 });
  }
  const parsedPrice = parseFloat(extraPrice);
  if (isNaN(parsedPrice) || parsedPrice < 0) {
    throw Object.assign(new Error('Giá phụ thu (extraPrice) không được âm.'), { statusCode: 400 });
  }

  const optionValueId = await optionModel.createOptionValue({
    optionGroupId,
    name: String(name).trim(),
    extraPrice: parsedPrice,
    sortOrder: Number(sortOrder) || 0,
  });

  await activityLogService.logStaffAction(actorUser, {
    entityType: 'OptionValue',
    entityId: optionValueId,
    action: 'OPTION_VALUE_CREATE',
    severity: LOG_SEVERITY.INFO,
    description: `Thêm tùy chọn "${String(name).trim()}" (+${parsedPrice}đ) vào nhóm #${optionGroupId}.`,
  });
  getIO()?.emit('menu:updated', { optionValueId });
  return { optionValueId };
};

const updateOptionValue = async (valueId, { name, extraPrice, isActive, sortOrder }, actorUser) => {
  let parsedPrice;
  if (extraPrice !== undefined) {
    parsedPrice = parseFloat(extraPrice);
    if (isNaN(parsedPrice) || parsedPrice < 0) {
      throw Object.assign(new Error('Giá phụ thu (extraPrice) không được âm.'), { statusCode: 400 });
    }
  }

  await optionModel.updateOptionValue(valueId, {
    name: name ? String(name).trim() : undefined,
    extraPrice: parsedPrice,
    isActive,
    sortOrder: sortOrder !== undefined ? Number(sortOrder) : undefined,
  });

  await activityLogService.logStaffAction(actorUser, {
    entityType: 'OptionValue',
    entityId: Number(valueId),
    action: 'OPTION_VALUE_UPDATE',
    severity: LOG_SEVERITY.INFO,
    description: `Cập nhật tùy chọn #${valueId}.`,
  });
  getIO()?.emit('menu:updated', { optionValueId: Number(valueId) });
  return { optionValueId: Number(valueId) };
};

const deleteOptionValue = async (valueId, actorUser) => {
  await optionModel.deactivateOptionValue(valueId);
  await activityLogService.logStaffAction(actorUser, {
    entityType: 'OptionValue',
    entityId: Number(valueId),
    action: 'OPTION_VALUE_DEACTIVATE',
    severity: LOG_SEVERITY.WARNING,
    description: `Ngừng kích hoạt tùy chọn #${valueId}.`,
  });
  getIO()?.emit('menu:updated', { optionValueId: Number(valueId) });
  return { optionValueId: Number(valueId) };
};

module.exports = {
  listOptionGroups,
  createOptionGroup,
  updateOptionGroup,
  deleteOptionGroup,
  createOptionValue,
  updateOptionValue,
  deleteOptionValue,
};
