'use strict';

const express = require('express');
const router = express.Router();
const { pool } = require('../config/db');
const { authenticate } = require('../middlewares/authMiddleware');
const { requireRole } = require('../middlewares/roleMiddleware');
const activityLogService = require('../services/activityLog.service');
const { LOG_SEVERITY } = require('../constants/status');

const STANDARD_ASSET_CATEGORIES = [
  { AssetCategoryID: 1, Name: 'Dụng cụ phục vụ', GroupType: 'SERVING_TOOL' },
  { AssetCategoryID: 2, Name: 'Dụng cụ bếp', GroupType: 'KITCHEN_TOOL' },
  { AssetCategoryID: 3, Name: 'Thiết bị nhà hàng', GroupType: 'EQUIPMENT' },
];

let assetSchemaEnsured = false;
const ensureSimplifiedAssetSchema = async () => {
  if (assetSchemaEnsured) return;
  const [cols] = await pool.execute(
    `SELECT COLUMN_NAME FROM INFORMATION_SCHEMA.COLUMNS
     WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = 'restaurant_asset'
       AND COLUMN_NAME IN ('CategoryName', 'GroupType')`
  );
  const colSet = new Set(cols.map((c) => c.COLUMN_NAME));
  if (!colSet.has('CategoryName')) {
    await pool.execute(`ALTER TABLE restaurant_asset ADD COLUMN CategoryName varchar(100) NOT NULL DEFAULT 'Dụng cụ phục vụ' AFTER AssetID`);
    try {
      await pool.execute(`UPDATE restaurant_asset a INNER JOIN asset_category c ON a.CategoryID = c.AssetCategoryID SET a.CategoryName = c.Name`);
    } catch (_) {}
  }
  if (!colSet.has('GroupType')) {
    await pool.execute(`ALTER TABLE restaurant_asset ADD COLUMN GroupType varchar(50) NOT NULL DEFAULT 'SERVING_TOOL' AFTER CategoryName`);
    try {
      await pool.execute(`UPDATE restaurant_asset a INNER JOIN asset_category c ON a.CategoryID = c.AssetCategoryID SET a.GroupType = c.GroupType`);
    } catch (_) {}
  }
  try {
    await pool.execute(`ALTER TABLE restaurant_asset MODIFY COLUMN CategoryID bigint(20) DEFAULT NULL`);
  } catch (_) {}
  assetSchemaEnsured = true;
};

router.get('/categories', authenticate, requireRole('RestaurantAdmin', 'Kitchen'), async (_req, res, next) => {
  try {
    await ensureSimplifiedAssetSchema();
    res.status(200).json({ success: true, data: STANDARD_ASSET_CATEGORIES });
  } catch (err) { next(err); }
});

router.get('/', authenticate, requireRole('RestaurantAdmin', 'Kitchen', 'Waiter'), async (_req, res, next) => {
  try {
    await ensureSimplifiedAssetSchema();
    const [rows] = await pool.execute(
      `SELECT a.*, ar.Name AS AreaName
       FROM restaurant_asset a
       LEFT JOIN area ar ON a.LocationAreaID = ar.AreaID
       ORDER BY a.GroupType ASC, a.Name ASC`
    );
    res.status(200).json({ success: true, data: rows });
  } catch (err) { next(err); }
});

router.post('/', authenticate, requireRole('RestaurantAdmin'), async (req, res, next) => {
  try {
    await ensureSimplifiedAssetSchema();
    const { categoryId, categoryName, groupType, assetCode, name, unit = 'Cái', totalQuantity = 0, unitValue = 0, locationAreaId = null, purchaseDate = null, note = null } = req.body;
    if ((!categoryId && !categoryName) || !assetCode || !name) {
      return res.status(400).json({ success: false, message: 'Phân loại, assetCode và name là bắt buộc.' });
    }
    const matchedCat = STANDARD_ASSET_CATEGORIES.find((c) => c.AssetCategoryID === Number(categoryId) || c.Name === categoryName) || STANDARD_ASSET_CATEGORIES[0];
    const finalCatName = categoryName ? String(categoryName).trim() : matchedCat.Name;
    const finalGroupType = groupType || matchedCat.GroupType;
    const qty = parseInt(totalQuantity, 10) || 0;
    const [resIns] = await pool.execute(
      `INSERT INTO restaurant_asset (CategoryName, GroupType, AssetCode, Name, Unit, TotalQuantity, AvailableQuantity, BrokenQuantity, Status, PurchaseDate, UnitValue, LocationAreaID, Note)
       VALUES (?, ?, ?, ?, ?, ?, ?, 0, 'GOOD', ?, ?, ?, ?)`,
      [finalCatName, finalGroupType, String(assetCode).trim(), String(name).trim(), unit, qty, qty, purchaseDate || null, parseFloat(unitValue) || 0, locationAreaId || null, note]
    );
    await activityLogService.logStaffAction(req.user, {
      entityType: 'Asset',
      entityId: resIns.insertId,
      action: 'ASSET_CREATE',
      severity: LOG_SEVERITY.INFO,
      description: `Thêm dụng cụ/tài sản "${name}" (${assetCode}, SL: ${qty} ${unit}).`,
    });
    res.status(201).json({ success: true, message: 'Thêm dụng cụ/tài sản thành công.', data: { assetId: resIns.insertId } });
  } catch (err) { next(err); }
});

router.post('/:assetId/transaction', authenticate, requireRole('RestaurantAdmin'), async (req, res, next) => {
  const conn = await pool.getConnection();
  try {
    await conn.beginTransaction();
    const { assetId } = req.params;
    const { txType, quantity, locationNote = '', note = '' } = req.body;
    const qty = parseInt(quantity, 10);
    if (!txType || !qty || qty <= 0) {
      throw Object.assign(new Error('Loại giao dịch và số lượng > 0 là bắt buộc.'), { statusCode: 400 });
    }
    const [rows] = await conn.execute(`SELECT * FROM restaurant_asset WHERE AssetID = ? FOR UPDATE`, [assetId]);
    const asset = rows[0];
    if (!asset) throw Object.assign(new Error('Không tìm thấy dụng cụ/tài sản.'), { statusCode: 404 });

    let total = asset.TotalQuantity;
    let avail = asset.AvailableQuantity;
    let broken = asset.BrokenQuantity;

    if (txType === 'IMPORT') { total += qty; avail += qty; }
    else if (txType === 'ALLOCATE') { avail = Math.max(0, avail - qty); }
    else if (txType === 'RETURN') { avail = Math.min(total - broken, avail + qty); }
    else if (txType === 'DAMAGE') { avail = Math.max(0, avail - qty); broken += qty; }
    else if (txType === 'LOST') { total = Math.max(0, total - qty); avail = Math.max(0, avail - qty); }
    else if (txType === 'AUDIT_ADJUST') { avail = Math.min(total, qty); }

    await conn.execute(
      `UPDATE restaurant_asset SET TotalQuantity = ?, AvailableQuantity = ?, BrokenQuantity = ? WHERE AssetID = ?`,
      [total, avail, broken, assetId]
    );
    await conn.execute(
      `INSERT INTO asset_transaction (AssetID, TxType, Quantity, StaffID, LocationNote, Note) VALUES (?, ?, ?, ?, ?, ?)`,
      [assetId, txType, qty, req.user.staffId, locationNote || null, note || null]
    );
    await conn.commit();
    await activityLogService.logStaffAction(req.user, {
      entityType: 'Asset',
      entityId: Number(assetId),
      action: 'ASSET_TRANSACTION',
      severity: ['DAMAGE', 'LOST'].includes(txType) ? LOG_SEVERITY.WARNING : LOG_SEVERITY.INFO,
      description: `Biến động tài sản "${asset.Name}" (${txType}, SL: ${qty}).`,
      oldValue: { total: asset.TotalQuantity, available: asset.AvailableQuantity, broken: asset.BrokenQuantity },
      newValue: { total, available: avail, broken },
    });
    res.status(200).json({ success: true, message: 'Cập nhật biến động dụng cụ/tài sản thành công.' });
  } catch (err) {
    await conn.rollback();
    next(err);
  } finally {
    conn.release();
  }
});

router.get('/transactions', authenticate, requireRole('RestaurantAdmin', 'Kitchen', 'Waiter'), async (_req, res, next) => {
  try {
    const [rows] = await pool.execute(
      `SELECT t.*, a.Name AS AssetName, a.AssetCode, a.Unit, s.FullName AS StaffName
       FROM asset_transaction t
       INNER JOIN restaurant_asset a ON t.AssetID = a.AssetID
       LEFT JOIN staff s ON t.StaffID = s.StaffID
       ORDER BY t.AssetTxID DESC
       LIMIT 200`
    );
    res.status(200).json({ success: true, data: rows });
  } catch (err) { next(err); }
});

router.get('/maintenance', authenticate, requireRole('RestaurantAdmin', 'Kitchen'), async (_req, res, next) => {
  try {
    const [rows] = await pool.execute(
      `SELECT m.*, a.Name AS AssetName, a.AssetCode, s.FullName AS ReportedByName
       FROM asset_maintenance m
       INNER JOIN restaurant_asset a ON m.AssetID = a.AssetID
       LEFT JOIN staff s ON m.ReportedBy = s.StaffID
       ORDER BY m.MaintenanceID DESC`
    );
    res.status(200).json({ success: true, data: rows });
  } catch (err) { next(err); }
});

router.post('/maintenance', authenticate, requireRole('RestaurantAdmin', 'Kitchen', 'Waiter'), async (req, res, next) => {
  try {
    const { assetId, quantity = 1, issueDescription, cost = 0 } = req.body;
    if (!assetId || !issueDescription) {
      return res.status(400).json({ success: false, message: 'assetId và mô tả sự cố là bắt buộc.' });
    }
    const [ins] = await pool.execute(
      `INSERT INTO asset_maintenance (AssetID, Quantity, IssueDescription, Cost, Status, ReportedBy) VALUES (?, ?, ?, ?, 'OPEN', ?)`,
      [assetId, parseInt(quantity, 10) || 1, String(issueDescription).trim(), parseFloat(cost) || 0, req.user.staffId]
    );
    await activityLogService.logStaffAction(req.user, {
      entityType: 'Asset',
      entityId: Number(assetId),
      action: 'ASSET_MAINTENANCE_CREATE',
      severity: LOG_SEVERITY.WARNING,
      description: `Báo hỏng / yêu cầu bảo trì tài sản #${assetId}: ${issueDescription}`,
    });
    res.status(201).json({ success: true, message: 'Đã ghi nhận phiếu báo hỏng / bảo trì.', data: { maintenanceId: ins.insertId } });
  } catch (err) { next(err); }
});

router.patch('/maintenance/:maintenanceId', authenticate, requireRole('RestaurantAdmin'), async (req, res, next) => {
  try {
    const { status, cost } = req.body;
    await pool.execute(
      `UPDATE asset_maintenance
       SET Status = COALESCE(?, Status),
           Cost = COALESCE(?, Cost),
           CompletedAt = CASE WHEN ? = 'COMPLETED' THEN NOW() ELSE CompletedAt END
       WHERE MaintenanceID = ?`,
      [status || null, cost !== undefined ? parseFloat(cost) : null, status || '', req.params.maintenanceId]
    );
    await activityLogService.logStaffAction(req.user, {
      entityType: 'Asset',
      entityId: Number(req.params.maintenanceId),
      action: 'ASSET_MAINTENANCE_UPDATE',
      severity: LOG_SEVERITY.INFO,
      description: `Cập nhật phiếu bảo trì #${req.params.maintenanceId} sang trạng thái ${status || 'UPDATED'}.`,
    });
    res.status(200).json({ success: true, message: 'Đã cập nhật trạng thái bảo trì.' });
  } catch (err) { next(err); }
});

module.exports = router;
