'use strict';

const { pool } = require('../config/db');

const findOptionGroupsByRestaurant = async (restaurantId = 1, conn = pool) => {
  const [rows] = await conn.execute(
    `SELECT OptionGroupID, Name, SelectionType, IsRequired, MinSelect, MaxSelect, IsActive
     FROM option_group WHERE RestaurantID = ? ORDER BY OptionGroupID ASC`,
    [restaurantId]
  );
  return rows;
};

const findAllOptionValues = async (conn = pool) => {
  const [rows] = await conn.execute(
    `SELECT OptionValueID, OptionGroupID, Name, ExtraPrice, IsActive, SortOrder
     FROM option_value ORDER BY SortOrder ASC, OptionValueID ASC`
  );
  return rows;
};

const createOptionGroup = async ({ restaurantId, name, selectionType, isRequired, minSelect, maxSelect }, conn = pool) => {
  const [result] = await conn.execute(
    `INSERT INTO option_group (RestaurantID, Name, SelectionType, IsRequired, MinSelect, MaxSelect, IsActive)
     VALUES (?, ?, ?, ?, ?, ?, 1)`,
    [restaurantId, name, selectionType, isRequired ? 1 : 0, minSelect, maxSelect]
  );
  return result.insertId;
};

const updateOptionGroup = async (groupId, { name, selectionType, isRequired, minSelect, maxSelect, isActive }, conn = pool) => {
  const [result] = await conn.execute(
    `UPDATE option_group
     SET Name = COALESCE(?, Name),
         SelectionType = COALESCE(?, SelectionType),
         IsRequired = COALESCE(?, IsRequired),
         MinSelect = COALESCE(?, MinSelect),
         MaxSelect = COALESCE(?, MaxSelect),
         IsActive = COALESCE(?, IsActive)
     WHERE OptionGroupID = ?`,
    [
      name ?? null,
      selectionType ?? null,
      isRequired !== undefined ? (isRequired ? 1 : 0) : null,
      minSelect !== undefined ? minSelect : null,
      maxSelect !== undefined ? maxSelect : null,
      isActive !== undefined ? (isActive ? 1 : 0) : null,
      groupId,
    ]
  );
  return result.affectedRows;
};

const deactivateOptionGroup = async (groupId, conn = pool) => {
  const [result] = await conn.execute(
    `UPDATE option_group SET IsActive = 0 WHERE OptionGroupID = ?`,
    [groupId]
  );
  return result.affectedRows;
};

const createOptionValue = async ({ optionGroupId, name, extraPrice, sortOrder }, conn = pool) => {
  const [result] = await conn.execute(
    `INSERT INTO option_value (OptionGroupID, Name, ExtraPrice, IsActive, SortOrder) VALUES (?, ?, ?, 1, ?)`,
    [optionGroupId, name, extraPrice, sortOrder]
  );
  return result.insertId;
};

const updateOptionValue = async (valueId, { name, extraPrice, isActive, sortOrder }, conn = pool) => {
  const [result] = await conn.execute(
    `UPDATE option_value
     SET Name = COALESCE(?, Name),
         ExtraPrice = COALESCE(?, ExtraPrice),
         IsActive = COALESCE(?, IsActive),
         SortOrder = COALESCE(?, SortOrder)
     WHERE OptionValueID = ?`,
    [
      name ?? null,
      extraPrice !== undefined ? extraPrice : null,
      isActive !== undefined ? (isActive ? 1 : 0) : null,
      sortOrder !== undefined ? sortOrder : null,
      valueId,
    ]
  );
  return result.affectedRows;
};

const deactivateOptionValue = async (valueId, conn = pool) => {
  const [result] = await conn.execute(
    `UPDATE option_value SET IsActive = 0 WHERE OptionValueID = ?`,
    [valueId]
  );
  return result.affectedRows;
};

module.exports = {
  findOptionGroupsByRestaurant,
  findAllOptionValues,
  createOptionGroup,
  updateOptionGroup,
  deactivateOptionGroup,
  createOptionValue,
  updateOptionValue,
  deactivateOptionValue,
};
