'use strict';

const { pool } = require('../config/db');

let assetSchemaEnsured = false;

const ensureSimplifiedAssetSchema = async (conn = pool) => {
  if (assetSchemaEnsured) return;
  const [cols] = await conn.execute(
    `SELECT COLUMN_NAME FROM INFORMATION_SCHEMA.COLUMNS
     WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = 'restaurant_asset'
       AND COLUMN_NAME IN ('CategoryName', 'GroupType')`
  );
  const colSet = new Set(cols.map((c) => c.COLUMN_NAME));
  if (!colSet.has('CategoryName')) {
    await conn.execute(`ALTER TABLE restaurant_asset ADD COLUMN CategoryName varchar(100) NOT NULL DEFAULT 'Dụng cụ phục vụ' AFTER AssetID`);
    try {
      await conn.execute(`UPDATE restaurant_asset a INNER JOIN asset_category c ON a.CategoryID = c.AssetCategoryID SET a.CategoryName = c.Name`);
    } catch (_) { /* ignore */ }
  }
  if (!colSet.has('GroupType')) {
    await conn.execute(`ALTER TABLE restaurant_asset ADD COLUMN GroupType varchar(50) NOT NULL DEFAULT 'SERVING_TOOL' AFTER CategoryName`);
    try {
      await conn.execute(`UPDATE restaurant_asset a INNER JOIN asset_category c ON a.CategoryID = c.AssetCategoryID SET a.GroupType = c.GroupType`);
    } catch (_) { /* ignore */ }
  }
  try {
    await conn.execute(`ALTER TABLE restaurant_asset MODIFY COLUMN CategoryID bigint(20) DEFAULT NULL`);
  } catch (_) { /* ignore */ }
  assetSchemaEnsured = true;
};

const findAllAssets = async (conn = pool) => {
  const [rows] = await conn.execute(
    `SELECT a.*, ar.Name AS AreaName
     FROM restaurant_asset a
     LEFT JOIN area ar ON a.LocationAreaID = ar.AreaID
     ORDER BY a.GroupType ASC, a.Name ASC`
  );
  return rows;
};

const createAsset = async ({ categoryName, groupType, assetCode, name, unit, totalQuantity, purchaseDate, unitValue, locationAreaId, note }, conn = pool) => {
  const [resIns] = await conn.execute(
    `INSERT INTO restaurant_asset (CategoryName, GroupType, AssetCode, Name, Unit, TotalQuantity, AvailableQuantity, BrokenQuantity, Status, PurchaseDate, UnitValue, LocationAreaID, Note)
     VALUES (?, ?, ?, ?, ?, ?, ?, 0, 'GOOD', ?, ?, ?, ?)`,
    [categoryName, groupType, assetCode, name, unit, totalQuantity, totalQuantity, purchaseDate, unitValue, locationAreaId, note]
  );
  return resIns.insertId;
};

const findAssetForUpdate = async (assetId, conn) => {
  const [rows] = await conn.execute(
    `SELECT * FROM restaurant_asset WHERE AssetID = ? FOR UPDATE`,
    [assetId]
  );
  return rows[0] || null;
};

const updateAssetQuantities = async (assetId, { total, available, broken }, conn) => {
  const [result] = await conn.execute(
    `UPDATE restaurant_asset SET TotalQuantity = ?, AvailableQuantity = ?, BrokenQuantity = ? WHERE AssetID = ?`,
    [total, available, broken, assetId]
  );
  return result.affectedRows;
};

const insertAssetTransaction = async ({ assetId, txType, quantity, staffId, locationNote, note }, conn) => {
  const [result] = await conn.execute(
    `INSERT INTO asset_transaction (AssetID, TxType, Quantity, StaffID, LocationNote, Note) VALUES (?, ?, ?, ?, ?, ?)`,
    [assetId, txType, quantity, staffId, locationNote, note]
  );
  return result.insertId;
};

const findAssetTransactions = async (conn = pool) => {
  const [rows] = await conn.execute(
    `SELECT t.*, a.Name AS AssetName, a.AssetCode, a.Unit, s.FullName AS StaffName
     FROM asset_transaction t
     INNER JOIN restaurant_asset a ON t.AssetID = a.AssetID
     LEFT JOIN staff s ON t.StaffID = s.StaffID
     ORDER BY t.AssetTxID DESC
     LIMIT 200`
  );
  return rows;
};

const findMaintenanceRecords = async (conn = pool) => {
  const [rows] = await conn.execute(
    `SELECT m.*, a.Name AS AssetName, a.AssetCode, s.FullName AS ReportedByName
     FROM asset_maintenance m
     INNER JOIN restaurant_asset a ON m.AssetID = a.AssetID
     LEFT JOIN staff s ON m.ReportedBy = s.StaffID
     ORDER BY m.MaintenanceID DESC`
  );
  return rows;
};

const createMaintenanceRecord = async ({ assetId, quantity, issueDescription, cost, reportedBy }, conn = pool) => {
  const [ins] = await conn.execute(
    `INSERT INTO asset_maintenance (AssetID, Quantity, IssueDescription, Cost, Status, ReportedBy) VALUES (?, ?, ?, ?, 'OPEN', ?)`,
    [assetId, quantity, issueDescription, cost, reportedBy]
  );
  return ins.insertId;
};

const updateMaintenanceRecord = async (maintenanceId, { status, cost }, conn = pool) => {
  const [result] = await conn.execute(
    `UPDATE asset_maintenance
     SET Status = COALESCE(?, Status),
         Cost = COALESCE(?, Cost),
         CompletedAt = CASE WHEN ? = 'COMPLETED' THEN NOW() ELSE CompletedAt END
     WHERE MaintenanceID = ?`,
    [status ?? null, cost !== undefined ? cost : null, status || '', maintenanceId]
  );
  return result.affectedRows;
};

module.exports = {
  ensureSimplifiedAssetSchema,
  findAllAssets,
  createAsset,
  findAssetForUpdate,
  updateAssetQuantities,
  insertAssetTransaction,
  findAssetTransactions,
  findMaintenanceRecords,
  createMaintenanceRecord,
  updateMaintenanceRecord,
};
