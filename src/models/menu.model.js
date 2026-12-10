'use strict';

const { pool } = require('../config/db');

/**
 * Lấy danh sách danh mục món của nhà hàng.
 */
const findAllTags = async (restaurantId = 1) => {
  const [rows] = await pool.execute(
    `SELECT TagID, Name, Slug, Color
     FROM menu_tag
     WHERE RestaurantID = ? AND COALESCE(IsActive, 1) = 1
     ORDER BY TagID ASC`,
    [restaurantId]
  );
  return rows;
};

const createTag = async ({ restaurantId = 1, name, slug, color = 'orange' }) => {
  const [result] = await pool.execute(
    `INSERT INTO menu_tag (RestaurantID, Name, Slug, Color, IsActive)
     VALUES (?, ?, ?, ?, 1)
     ON DUPLICATE KEY UPDATE Name = VALUES(Name), Color = VALUES(Color), IsActive = 1, TagID = LAST_INSERT_ID(TagID)`,
    [restaurantId, name, slug, color]
  );
  return result.insertId;
};

const setMenuItemTags = async (menuItemId, tagIds = []) => {
  const conn = await pool.getConnection();
  try {
    await conn.beginTransaction();
    await conn.execute(`DELETE FROM menuitem_tag WHERE MenuItemID = ?`, [menuItemId]);
    for (const tagId of tagIds) {
      await conn.execute(
        `INSERT IGNORE INTO menuitem_tag (MenuItemID, TagID) VALUES (?, ?)`,
        [menuItemId, parseInt(tagId, 10)]
      );
    }
    await conn.commit();
  } catch (err) {
    await conn.rollback();
    throw err;
  } finally {
    conn.release();
  }
};

const findAllCategories = async (restaurantId = 1) => {
  const [rows] = await pool.execute(
    `SELECT CategoryID, Name, Description, COALESCE(IsActive, 1) AS IsActive
     FROM category
     WHERE RestaurantID = ? AND COALESCE(IsActive, 1) = 1
     ORDER BY CategoryID ASC`,
    [restaurantId]
  );
  return rows;
};

const createCategory = async ({ restaurantId = 1, name, description = null }) => {
  const [result] = await pool.execute(
    `INSERT INTO category (RestaurantID, Name, Description, IsActive) VALUES (?, ?, ?, 1)`,
    [restaurantId, name, description]
  );
  return result.insertId;
};

/**
 * Lấy tất cả món ăn + thông tin định lượng nguyên liệu (kiểm tra còn đủ nguyên liệu hay không)
 * và nhóm tùy chọn (Size, Mức cay, Topping...).
 */
const findAllMenuItems = async (restaurantId = 1, { includeInactive = false } = {}) => {
  const activeCond = includeInactive ? '' : 'AND m.IsActive = 1';
  const [items] = await pool.execute(
    `SELECT
       m.MenuItemID, m.CategoryID, c.Name AS CategoryName,
       m.Name, m.Unit, m.Description, m.BasePrice, m.url_Image AS ImageURL,
       m.IsActive, COALESCE(m.IsAvailable, 1) AS IsAvailable,
       m.StockQuantity, COALESCE(m.LowStockThreshold, 5.000) AS LowStockThreshold,
       m.IsWeightBased, m.OutOfStockReason,
       (SELECT COUNT(*)
        FROM recipe r
        INNER JOIN recipe_ingredient ri ON ri.RecipeID = r.RecipeID AND ri.OptionValueID IS NULL
        INNER JOIN ingredient i ON i.IngredientID = ri.IngredientID
        WHERE r.MenuItemID = m.MenuItemID
          AND (i.ActualStock - i.ReservedStock) < ri.QuantityRequired) AS MissingIngredientCount
     FROM menuitem m
     INNER JOIN category c ON m.CategoryID = c.CategoryID
     WHERE m.RestaurantID = ? ${activeCond}
     ORDER BY c.CategoryID ASC, m.Name ASC`,
    [restaurantId]
  );

  if (items.length === 0) return [];

  const [groupLinks] = await pool.execute(
    `SELECT mog.MenuItemID, og.OptionGroupID, og.Name, og.SelectionType, og.IsRequired, og.MinSelect, og.MaxSelect
     FROM menuitem_option_group mog
     INNER JOIN option_group og ON mog.OptionGroupID = og.OptionGroupID AND og.IsActive = 1
     ORDER BY mog.SortOrder ASC, og.OptionGroupID ASC`
  );

  const [optValues] = await pool.execute(
    `SELECT OptionValueID, OptionGroupID, Name, ExtraPrice, SortOrder
     FROM option_value
     WHERE IsActive = 1
     ORDER BY SortOrder ASC, OptionValueID ASC`
  );

  const valuesByGroup = new Map();
  for (const v of optValues) {
    if (!valuesByGroup.has(v.OptionGroupID)) valuesByGroup.set(v.OptionGroupID, []);
    valuesByGroup.get(v.OptionGroupID).push({
      optionValueId: v.OptionValueID,
      optionGroupId: v.OptionGroupID,
      name: v.Name,
      extraPrice: parseFloat(v.ExtraPrice) || 0,
    });
  }

  const groupsByItem = new Map();
  for (const g of groupLinks) {
    if (!groupsByItem.has(g.MenuItemID)) groupsByItem.set(g.MenuItemID, []);
    groupsByItem.get(g.MenuItemID).push({
      optionGroupId: g.OptionGroupID,
      name: g.Name,
      selectionType: g.SelectionType,
      isRequired: g.IsRequired === 1,
      minSelect: g.MinSelect,
      maxSelect: g.MaxSelect,
      values: valuesByGroup.get(g.OptionGroupID) || [],
    });
  }

  const tagsByItem = new Map();
  try {
    const [tagLinks] = await pool.execute(
      `SELECT mt.MenuItemID, t.TagID, t.Name, t.Slug, t.Color
       FROM menuitem_tag mt
       INNER JOIN menu_tag t ON mt.TagID = t.TagID AND COALESCE(t.IsActive, 1) = 1
       ORDER BY t.TagID ASC`
    );
    for (const tl of tagLinks) {
      if (!tagsByItem.has(tl.MenuItemID)) tagsByItem.set(tl.MenuItemID, []);
      tagsByItem.get(tl.MenuItemID).push({
        tagId: tl.TagID,
        name: tl.Name,
        slug: tl.Slug,
        color: tl.Color || 'orange',
      });
    }
  } catch (_) {
    // Bỏ qua nếu bảng menu_tag chưa được migrate
  }

  return items.map((m) => ({
    ...m,
    optionGroups: groupsByItem.get(m.MenuItemID) || [],
    tags: tagsByItem.get(m.MenuItemID) || [],
  }));
};

const findMenuItemById = async (menuItemId) => {
  const [rows] = await pool.execute(
    `SELECT m.*, c.Name AS CategoryName,
       (SELECT COUNT(*)
        FROM recipe r
        INNER JOIN recipe_ingredient ri ON ri.RecipeID = r.RecipeID AND ri.OptionValueID IS NULL
        INNER JOIN ingredient i ON i.IngredientID = ri.IngredientID
        WHERE r.MenuItemID = m.MenuItemID
          AND (i.ActualStock - i.ReservedStock) < ri.QuantityRequired) AS MissingIngredientCount
     FROM menuitem m
     INNER JOIN category c ON m.CategoryID = c.CategoryID
     WHERE m.MenuItemID = ? LIMIT 1`,
    [menuItemId]
  );
  const item = rows[0];
  if (!item) return null;

  const [groupLinks] = await pool.execute(
    `SELECT og.OptionGroupID, og.Name, og.SelectionType, og.IsRequired, og.MinSelect, og.MaxSelect
     FROM menuitem_option_group mog
     INNER JOIN option_group og ON mog.OptionGroupID = og.OptionGroupID AND og.IsActive = 1
     WHERE mog.MenuItemID = ?
     ORDER BY mog.SortOrder ASC, og.OptionGroupID ASC`,
    [menuItemId]
  );
  if (groupLinks.length === 0) return { ...item, optionGroups: [] };

  const gIds = groupLinks.map((g) => g.OptionGroupID);
  const ph = gIds.map(() => '?').join(', ');
  const [optValues] = await pool.execute(
    `SELECT OptionValueID, OptionGroupID, Name, ExtraPrice, SortOrder
     FROM option_value
     WHERE IsActive = 1 AND OptionGroupID IN (${ph})
     ORDER BY SortOrder ASC, OptionValueID ASC`,
    gIds
  );

  const valuesByGroup = new Map();
  for (const v of optValues) {
    if (!valuesByGroup.has(v.OptionGroupID)) valuesByGroup.set(v.OptionGroupID, []);
    valuesByGroup.get(v.OptionGroupID).push({
      optionValueId: v.OptionValueID,
      optionGroupId: v.OptionGroupID,
      name: v.Name,
      extraPrice: parseFloat(v.ExtraPrice) || 0,
    });
  }

  return {
    ...item,
    optionGroups: groupLinks.map((g) => ({
      optionGroupId: g.OptionGroupID,
      name: g.Name,
      selectionType: g.SelectionType,
      isRequired: g.IsRequired === 1,
      minSelect: g.MinSelect,
      maxSelect: g.MaxSelect,
      values: valuesByGroup.get(g.OptionGroupID) || [],
    })),
  };
};

const createMenuItem = async ({
  restaurantId = 1,
  categoryId,
  name,
  unit = 'Phần',
  description = null,
  basePrice,
  imageUrl = null,
  isWeightBased = 0,
  stockQuantity = null,
  lowStockThreshold = 5,
}) => {
  const [result] = await pool.execute(
    `INSERT INTO menuitem
       (RestaurantID, CategoryID, Name, Unit, Description, BasePrice, url_Image, IsActive, IsAvailable, StockQuantity, LowStockThreshold, IsWeightBased)
     VALUES (?, ?, ?, ?, ?, ?, ?, 1, 1, ?, ?, ?)`,
    [restaurantId, categoryId, name, unit, description, basePrice, imageUrl, stockQuantity, lowStockThreshold, isWeightBased ? 1 : 0]
  );
  return result.insertId;
};

const updateMenuItem = async (menuItemId, data) => {
  const fields = [];
  const params = [];
  const map = {
    categoryId: 'CategoryID',
    name: 'Name',
    unit: 'Unit',
    description: 'Description',
    basePrice: 'BasePrice',
    imageUrl: 'url_Image',
    isActive: 'IsActive',
    isAvailable: 'IsAvailable',
    stockQuantity: 'StockQuantity',
    lowStockThreshold: 'LowStockThreshold',
    isWeightBased: 'IsWeightBased',
    outOfStockReason: 'OutOfStockReason',
  };
  for (const [key, col] of Object.entries(map)) {
    if (data[key] !== undefined) {
      fields.push(`\`${col}\` = ?`);
      params.push(data[key]);
    }
  }
  if (fields.length === 0) return;
  params.push(menuItemId);
  await pool.execute(`UPDATE menuitem SET ${fields.join(', ')} WHERE MenuItemID = ?`, params);
};

const setMenuItemOptionGroups = async (menuItemId, optionGroupIds = []) => {
  const conn = await pool.getConnection();
  try {
    await conn.beginTransaction();
    await conn.execute(`DELETE FROM menuitem_option_group WHERE MenuItemID = ?`, [menuItemId]);
    for (let idx = 0; idx < optionGroupIds.length; idx++) {
      await conn.execute(
        `INSERT INTO menuitem_option_group (MenuItemID, OptionGroupID, SortOrder) VALUES (?, ?, ?)`,
        [menuItemId, optionGroupIds[idx], idx + 1]
      );
    }
    await conn.commit();
  } catch (err) {
    await conn.rollback();
    throw err;
  } finally {
    conn.release();
  }
};

const setMenuItemAvailability = async (menuItemId, { isAvailable, reason = null, staffId = null }) => {
  await pool.execute(
    `UPDATE menuitem
     SET IsAvailable = ?, OutOfStockReason = ?, OutOfStockUpdatedBy = ?, OutOfStockUpdatedAt = NOW()
     WHERE MenuItemID = ?`,
    [isAvailable ? 1 : 0, reason, staffId, menuItemId]
  );
};

module.exports = {
  findAllTags,
  createTag,
  setMenuItemTags,
  findAllCategories,
  createCategory,
  findAllMenuItems,
  findMenuItemById,
  createMenuItem,
  updateMenuItem,
  setMenuItemOptionGroups,
  setMenuItemAvailability,
};
