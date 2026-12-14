'use strict';

const { pool } = require('../config/db');
const assetModel = require('../models/asset.model');
const activityLogService = require('./activityLog.service');
const { LOG_SEVERITY } = require('../constants/status');

const STANDARD_ASSET_CATEGORIES = [
  { AssetCategoryID: 1, Name: 'Dụng cụ phục vụ', GroupType: 'SERVING_TOOL' },
  { AssetCategoryID: 2, Name: 'Dụng cụ bếp', GroupType: 'KITCHEN_TOOL' },
  { AssetCategoryID: 3, Name: 'Thiết bị nhà hàng', GroupType: 'EQUIPMENT' },
];

const ALLOWED_ASSET_TX_TYPES = ['IMPORT', 'ALLOCATE', 'RETURN', 'DAMAGE', 'LOST', 'AUDIT_ADJUST'];
const ALLOWED_MAINTENANCE_STATUSES = ['OPEN', 'IN_PROGRESS', 'COMPLETED', 'CANCELLED'];

const listCategories = async () => {
  await assetModel.ensureSimplifiedAssetSchema();
  return STANDARD_ASSET_CATEGORIES;
};

const listAssets = async () => {
  await assetModel.ensureSimplifiedAssetSchema();
  return await assetModel.findAllAssets();
};

const createAsset = async (
  {
    categoryId,
    categoryName,
    groupType,
    assetCode,
    name,
    unit = 'Cái',
    totalQuantity = 0,
    unitValue = 0,
    locationAreaId = null,
    purchaseDate = null,
    note = null,
  },
  actorUser
) => {
  await assetModel.ensureSimplifiedAssetSchema();
  if ((!categoryId && !categoryName) || !assetCode || !name) {
    throw Object.assign(new Error('Phân loại, assetCode và name là bắt buộc.'), { statusCode: 400 });
  }
  const matchedCat =
    STANDARD_ASSET_CATEGORIES.find((c) => c.AssetCategoryID === Number(categoryId) || c.Name === categoryName) ||
    STANDARD_ASSET_CATEGORIES[0];
  const finalCatName = categoryName ? String(categoryName).trim() : matchedCat.Name;
  const finalGroupType = groupType || matchedCat.GroupType;
  const qty = Math.max(0, parseInt(totalQuantity, 10) || 0);
  const parsedValue = Math.max(0, parseFloat(unitValue) || 0);

  const assetId = await assetModel.createAsset({
    categoryName: finalCatName,
    groupType: finalGroupType,
    assetCode: String(assetCode).trim(),
    name: String(name).trim(),
    unit,
    totalQuantity: qty,
    purchaseDate: purchaseDate || null,
    unitValue: parsedValue,
    locationAreaId: locationAreaId || null,
    note,
  });

  await activityLogService.logStaffAction(actorUser, {
    entityType: 'Asset',
    entityId: assetId,
    action: 'ASSET_CREATE',
    severity: LOG_SEVERITY.INFO,
    description: `Thêm dụng cụ/tài sản "${name}" (${assetCode}, SL: ${qty} ${unit}).`,
  });

  return { assetId };
};

const recordAssetTransaction = async (assetId, { txType, quantity, locationNote = '', note = '' }, actorUser) => {
  const normalizedTxType = String(txType || '').toUpperCase();
  const qty = parseInt(quantity, 10);
  if (!ALLOWED_ASSET_TX_TYPES.includes(normalizedTxType)) {
    throw Object.assign(
      new Error(`Loại giao dịch không hợp lệ. Chỉ chấp nhận: ${ALLOWED_ASSET_TX_TYPES.join(', ')}.`),
      { statusCode: 400 }
    );
  }
  if (!qty || qty <= 0) {
    throw Object.assign(new Error('Loại giao dịch và số lượng > 0 là bắt buộc.'), { statusCode: 400 });
  }

  const conn = await pool.getConnection();
  try {
    await conn.beginTransaction();
    const asset = await assetModel.findAssetForUpdate(assetId, conn);
    if (!asset) {
      throw Object.assign(new Error('Không tìm thấy dụng cụ/tài sản.'), { statusCode: 404 });
    }

    let total = asset.TotalQuantity;
    let avail = asset.AvailableQuantity;
    let broken = asset.BrokenQuantity;

    if (normalizedTxType === 'IMPORT') {
      total += qty;
      avail += qty;
    } else if (normalizedTxType === 'ALLOCATE') {
      avail = Math.max(0, avail - qty);
    } else if (normalizedTxType === 'RETURN') {
      avail = Math.min(Math.max(0, total - broken), avail + qty);
    } else if (normalizedTxType === 'DAMAGE') {
      const actualDamaged = Math.min(qty, Math.max(0, total - broken));
      avail = Math.max(0, avail - actualDamaged);
      broken += actualDamaged;
    } else if (normalizedTxType === 'LOST') {
      total = Math.max(0, total - qty);
      avail = Math.min(total, Math.max(0, avail - qty));
      broken = Math.min(broken, total);
    } else if (normalizedTxType === 'AUDIT_ADJUST') {
      avail = Math.min(Math.max(0, total - broken), qty);
    }

    await assetModel.updateAssetQuantities(assetId, { total, available: avail, broken }, conn);
    await assetModel.insertAssetTransaction(
      {
        assetId,
        txType: normalizedTxType,
        quantity: qty,
        staffId: actorUser.staffId,
        locationNote: locationNote || null,
        note: note || null,
      },
      conn
    );

    await conn.commit();
    await activityLogService.logStaffAction(actorUser, {
      entityType: 'Asset',
      entityId: Number(assetId),
      action: 'ASSET_TRANSACTION',
      severity: ['DAMAGE', 'LOST'].includes(normalizedTxType) ? LOG_SEVERITY.WARNING : LOG_SEVERITY.INFO,
      description: `Biến động tài sản "${asset.Name}" (${normalizedTxType}, SL: ${qty}).`,
      oldValue: { total: asset.TotalQuantity, available: asset.AvailableQuantity, broken: asset.BrokenQuantity },
      newValue: { total, available: avail, broken },
    });
    return { assetId: Number(assetId), total, available: avail, broken };
  } catch (err) {
    await conn.rollback();
    throw err;
  } finally {
    conn.release();
  }
};

const listTransactions = async () => {
  return await assetModel.findAssetTransactions();
};

const listMaintenance = async () => {
  return await assetModel.findMaintenanceRecords();
};

const createMaintenance = async ({ assetId, quantity = 1, issueDescription, cost = 0 }, actorUser) => {
  if (!assetId || !issueDescription || !String(issueDescription).trim()) {
    throw Object.assign(new Error('assetId và mô tả sự cố là bắt buộc.'), { statusCode: 400 });
  }
  const parsedCost = parseFloat(cost) || 0;
  if (parsedCost < 0) {
    throw Object.assign(new Error('Chi phí bảo trì không được âm.'), { statusCode: 400 });
  }

  const maintenanceId = await assetModel.createMaintenanceRecord({
    assetId,
    quantity: Math.max(1, parseInt(quantity, 10) || 1),
    issueDescription: String(issueDescription).trim(),
    cost: parsedCost,
    reportedBy: actorUser.staffId,
  });

  await activityLogService.logStaffAction(actorUser, {
    entityType: 'Asset',
    entityId: Number(assetId),
    action: 'ASSET_MAINTENANCE_CREATE',
    severity: LOG_SEVERITY.WARNING,
    description: `Báo hỏng / yêu cầu bảo trì tài sản #${assetId}: ${issueDescription}`,
  });

  return { maintenanceId };
};

const updateMaintenance = async (maintenanceId, { status, cost }, actorUser) => {
  let normalizedStatus;
  if (status !== undefined && status !== null && status !== '') {
    normalizedStatus = String(status).toUpperCase();
    if (!ALLOWED_MAINTENANCE_STATUSES.includes(normalizedStatus)) {
      throw Object.assign(
        new Error(`Trạng thái bảo trì không hợp lệ. Chỉ chấp nhận: ${ALLOWED_MAINTENANCE_STATUSES.join(', ')}.`),
        { statusCode: 400 }
      );
    }
  }
  let parsedCost;
  if (cost !== undefined) {
    parsedCost = parseFloat(cost);
    if (isNaN(parsedCost) || parsedCost < 0) {
      throw Object.assign(new Error('Chi phí bảo trì không được âm.'), { statusCode: 400 });
    }
  }

  await assetModel.updateMaintenanceRecord(maintenanceId, { status: normalizedStatus, cost: parsedCost });
  await activityLogService.logStaffAction(actorUser, {
    entityType: 'Asset',
    entityId: Number(maintenanceId),
    action: 'ASSET_MAINTENANCE_UPDATE',
    severity: LOG_SEVERITY.INFO,
    description: `Cập nhật phiếu bảo trì #${maintenanceId} sang trạng thái ${normalizedStatus || 'UPDATED'}.`,
  });

  return { maintenanceId: Number(maintenanceId) };
};

module.exports = {
  listCategories,
  listAssets,
  createAsset,
  recordAssetTransaction,
  listTransactions,
  listMaintenance,
  createMaintenance,
  updateMaintenance,
};
