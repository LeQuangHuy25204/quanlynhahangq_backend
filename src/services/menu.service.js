'use strict';

const menuModel = require('../models/menu.model');
const activityLogService = require('./activityLog.service');
const notificationService = require('./notification.service');
const { emitToStaff } = require('../utils/socket');
const { LOG_SEVERITY } = require('../constants/status');

const getCategories = async (restaurantId = 1) => {
  const rows = await menuModel.findAllCategories(restaurantId);
  return rows.map((c) => ({
    categoryId: c.CategoryID,
    name: c.Name,
    description: c.Description,
    isActive: c.IsActive === 1,
  }));
};

const createCategory = async ({ name, description }, actorUser) => {
  if (!name) {
    const err = new Error('Tên danh mục là bắt buộc.');
    err.statusCode = 400;
    throw err;
  }
  const categoryId = await menuModel.createCategory({
    restaurantId: actorUser.restaurantId || 1,
    name: String(name).trim(),
    description: description ? String(description).trim() : null,
  });
  await activityLogService.logStaffAction(actorUser, {
    entityType: 'Category',
    entityId: categoryId,
    action: 'CATEGORY_CREATE',
    severity: LOG_SEVERITY.INFO,
    description: `Tạo danh mục món "${name}".`,
  });
  return { categoryId, name };
};

const getPublicMenu = async (restaurantId = 1) => {
  const [items, allCategories] = await Promise.all([
    menuModel.findAllMenuItems(restaurantId, { includeInactive: false }),
    menuModel.findAllCategories(restaurantId),
  ]);
  const categoriesMap = new Map();
  for (const c of allCategories) {
    categoriesMap.set(c.CategoryID, {
      categoryId: c.CategoryID,
      categoryName: c.Name,
      items: [],
    });
  }

  for (const item of items) {
    const isIngredientBlocked = Number(item.MissingIngredientCount || 0) > 0;
    const isStockZero = item.StockQuantity !== null && parseFloat(item.StockQuantity) <= 0;
    const effectiveAvailable = item.IsAvailable === 1 && !isIngredientBlocked && !isStockZero;
    const itemCats = item.categories && item.categories.length > 0
      ? item.categories
      : [{ categoryId: item.CategoryID, name: item.CategoryName }];

    const formatted = {
      menuItemId: item.MenuItemID,
      categoryId: item.CategoryID,
      categoryName: item.CategoryName,
      categoryIds: item.categoryIds || [item.CategoryID],
      categories: itemCats,
      name: item.Name,
      unit: item.Unit,
      description: item.Description,
      basePrice: parseFloat(item.BasePrice),
      finalPrice: parseFloat(item.BasePrice),
      imageUrl: item.ImageURL,
      isAvailable: effectiveAvailable,
      isOutOfStock: !effectiveAvailable,
      isIngredientBlocked,
      outOfStockReason: item.OutOfStockReason || (isIngredientBlocked ? 'Hết nguyên liệu chế biến' : null),
      stockQuantity: item.StockQuantity !== null ? parseFloat(item.StockQuantity) : null,
      isLowStock: item.StockQuantity !== null && parseFloat(item.StockQuantity) <= parseFloat(item.LowStockThreshold || 5),
      isWeightBased: item.IsWeightBased === 1,
      optionGroups: item.optionGroups || [],
    };

    for (const c of itemCats) {
      if (!categoriesMap.has(c.categoryId)) {
        categoriesMap.set(c.categoryId, {
          categoryId: c.categoryId,
          categoryName: c.name,
          items: [],
        });
      }
      categoriesMap.get(c.categoryId).items.push(formatted);
    }
  }

  return {
    restaurantId,
    categories: Array.from(categoriesMap.values()).filter((c) => c.items.length > 0),
  };
};

const getAdminMenu = async (actorUser) => {
  const rid = actorUser.restaurantId || 1;
  const items = await menuModel.findAllMenuItems(rid, { includeInactive: true });
  return {
    items: items.map((item) => ({
      menuItemId: item.MenuItemID,
      categoryId: item.CategoryID,
      categoryName: item.CategoryName,
      categoryIds: item.categoryIds || [item.CategoryID],
      categories: item.categories || [{ categoryId: item.CategoryID, name: item.CategoryName }],
      name: item.Name,
      unit: item.Unit,
      description: item.Description,
      basePrice: parseFloat(item.BasePrice),
      imageUrl: item.ImageURL,
      isActive: item.IsActive,
      isAvailable: item.IsAvailable,
      stockQuantity: item.StockQuantity !== null ? parseFloat(item.StockQuantity) : null,
      lowStockThreshold: parseFloat(item.LowStockThreshold || 5),
      isWeightBased: item.IsWeightBased === 1,
      missingIngredientCount: Number(item.MissingIngredientCount || 0),
      outOfStockReason: item.OutOfStockReason || null,
      optionGroups: item.optionGroups || [],
    })),
  };
};

const addMenuItem = async (data, actorUser) => {
  const { categoryId, name, unit, description, basePrice, imageUrl, isWeightBased, stockQuantity, lowStockThreshold, optionGroupIds } = data;
  if (!categoryId || !name || basePrice === undefined) {
    const err = new Error('categoryId, name và basePrice là bắt buộc.');
    err.statusCode = 400;
    throw err;
  }

  const menuItemId = await menuModel.createMenuItem({
    restaurantId: actorUser.restaurantId || 1,
    categoryId: parseInt(categoryId, 10),
    name: String(name).trim(),
    unit: unit || 'Phần',
    description: description || null,
    basePrice: parseFloat(basePrice),
    imageUrl: imageUrl || null,
    isWeightBased: isWeightBased ? 1 : 0,
    stockQuantity: stockQuantity !== undefined && stockQuantity !== '' && stockQuantity !== null ? parseFloat(stockQuantity) : null,
    lowStockThreshold: lowStockThreshold !== undefined ? parseFloat(lowStockThreshold) : 5,
  });

  if (Array.isArray(optionGroupIds) && optionGroupIds.length > 0) {
    await menuModel.setMenuItemOptionGroups(menuItemId, optionGroupIds);
  }
  await menuModel.setMenuItemCategories(menuItemId, data.categoryIds || [], categoryId);

  await activityLogService.logStaffAction(actorUser, {
    entityType: 'MenuItem',
    entityId: menuItemId,
    action: 'MENU_ITEM_CREATE',
    severity: LOG_SEVERITY.INFO,
    description: `Thêm món mới "${name}" (giá ${basePrice}đ).`,
  });
  emitToStaff('menu:updated', { menuItemId });
  return { menuItemId, name };
};

const updateMenuItem = async (menuItemId, data, actorUser) => {
  const current = await menuModel.findMenuItemById(menuItemId);
  if (!current) {
    const err = new Error('Không tìm thấy món ăn.');
    err.statusCode = 404;
    throw err;
  }
  await menuModel.updateMenuItem(menuItemId, {
    categoryId: data.categoryId !== undefined ? parseInt(data.categoryId, 10) : undefined,
    name: data.name !== undefined ? String(data.name).trim() : undefined,
    unit: data.unit,
    description: data.description,
    basePrice: data.basePrice !== undefined ? parseFloat(data.basePrice) : undefined,
    imageUrl: data.imageUrl,
    isActive: data.isActive !== undefined ? (data.isActive ? 1 : 0) : undefined,
    isAvailable: data.isAvailable !== undefined ? (data.isAvailable ? 1 : 0) : undefined,
    stockQuantity: data.stockQuantity !== undefined ? (data.stockQuantity === '' || data.stockQuantity === null ? null : parseFloat(data.stockQuantity)) : undefined,
    lowStockThreshold: data.lowStockThreshold !== undefined ? parseFloat(data.lowStockThreshold) : undefined,
    isWeightBased: data.isWeightBased !== undefined ? (data.isWeightBased ? 1 : 0) : undefined,
  });
  if (Array.isArray(data.optionGroupIds)) {
    await menuModel.setMenuItemOptionGroups(menuItemId, data.optionGroupIds);
  }
  if (Array.isArray(data.categoryIds) || data.categoryId !== undefined) {
    await menuModel.setMenuItemCategories(
      menuItemId,
      data.categoryIds || current.categoryIds || [],
      data.categoryId !== undefined ? parseInt(data.categoryId, 10) : current.CategoryID
    );
  }
  await activityLogService.logStaffAction(actorUser, {
    entityType: 'MenuItem',
    entityId: parseInt(menuItemId, 10),
    action: 'MENU_ITEM_UPDATE',
    severity: LOG_SEVERITY.WARNING,
    description: `Cập nhật món "${data.name || current.Name}".`,
    oldValue: { basePrice: Number(current.BasePrice), isAvailable: current.IsAvailable, stockQuantity: current.StockQuantity },
    newValue: { basePrice: data.basePrice ?? Number(current.BasePrice), isAvailable: data.isAvailable ?? current.IsAvailable },
  });
  emitToStaff('menu:updated', { menuItemId });
  return { menuItemId: parseInt(menuItemId, 10) };
};

const setAvailability = async (menuItemId, { isAvailable, reason }, actorUser) => {
  const current = await menuModel.findMenuItemById(menuItemId);
  if (!current) {
    const err = new Error('Không tìm thấy món ăn.');
    err.statusCode = 404;
    throw err;
  }
  await menuModel.setMenuItemAvailability(menuItemId, {
    isAvailable: Boolean(isAvailable),
    reason: reason ? String(reason).trim() : null,
    staffId: actorUser.staffId,
  });
  await activityLogService.logStaffAction(actorUser, {
    entityType: 'MenuItem',
    entityId: parseInt(menuItemId, 10),
    action: 'MENU_AVAILABILITY_CHANGE',
    severity: LOG_SEVERITY.WARNING,
    description: `${isAvailable ? 'Mở bán lại' : 'Tạm ngưng bán'} món "${current.Name}"${reason ? ` (${reason})` : ''}.`,
    oldValue: { isAvailable: current.IsAvailable, outOfStockReason: current.OutOfStockReason },
    newValue: { isAvailable: isAvailable ? 1 : 0, reason: reason || null },
  });
  emitToStaff('menu:updated', { menuItemId, isAvailable: Boolean(isAvailable) });
  if (!isAvailable) {
    await notificationService.createNotification({
      targetRole: 'RestaurantAdmin',
      type: 'MENU_OUT_OF_STOCK',
      title: 'Món ăn tạm ngưng phục vụ',
      message: `${actorUser.fullName} đã tạm ngưng món "${current.Name}"${reason ? ` (${reason})` : ''}.`,
      referenceType: 'MenuItem',
      referenceId: parseInt(menuItemId, 10),
    });
  }
  return { menuItemId: parseInt(menuItemId, 10), isAvailable: Boolean(isAvailable) };
};

module.exports = {
  getCategories,
  createCategory,
  getPublicMenu,
  getAdminMenu,
  addMenuItem,
  updateMenuItem,
  setAvailability,
};
