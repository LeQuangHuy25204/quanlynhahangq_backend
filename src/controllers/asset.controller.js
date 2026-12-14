'use strict';

const assetService = require('../services/asset.service');

const listCategories = async (_req, res, next) => {
  try {
    const data = await assetService.listCategories();
    res.status(200).json({ success: true, data });
  } catch (err) {
    next(err);
  }
};

const listAssets = async (_req, res, next) => {
  try {
    const data = await assetService.listAssets();
    res.status(200).json({ success: true, data });
  } catch (err) {
    next(err);
  }
};

const createAsset = async (req, res, next) => {
  try {
    const data = await assetService.createAsset(req.body, req.user);
    res.status(201).json({ success: true, message: 'Thêm dụng cụ/tài sản thành công.', data });
  } catch (err) {
    next(err);
  }
};

const recordTransaction = async (req, res, next) => {
  try {
    await assetService.recordAssetTransaction(req.params.assetId, req.body, req.user);
    res.status(200).json({ success: true, message: 'Cập nhật biến động dụng cụ/tài sản thành công.' });
  } catch (err) {
    next(err);
  }
};

const listTransactions = async (_req, res, next) => {
  try {
    const data = await assetService.listTransactions();
    res.status(200).json({ success: true, data });
  } catch (err) {
    next(err);
  }
};

const listMaintenance = async (_req, res, next) => {
  try {
    const data = await assetService.listMaintenance();
    res.status(200).json({ success: true, data });
  } catch (err) {
    next(err);
  }
};

const createMaintenance = async (req, res, next) => {
  try {
    const data = await assetService.createMaintenance(req.body, req.user);
    res.status(201).json({ success: true, message: 'Đã ghi nhận phiếu báo hỏng / bảo trì.', data });
  } catch (err) {
    next(err);
  }
};

const updateMaintenance = async (req, res, next) => {
  try {
    await assetService.updateMaintenance(req.params.maintenanceId, req.body, req.user);
    res.status(200).json({ success: true, message: 'Đã cập nhật trạng thái bảo trì.' });
  } catch (err) {
    next(err);
  }
};

module.exports = {
  listCategories,
  listAssets,
  createAsset,
  recordTransaction,
  listTransactions,
  listMaintenance,
  createMaintenance,
  updateMaintenance,
};
