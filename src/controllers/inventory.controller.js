'use strict';

const inventoryService = require('../services/inventory.service');

const getMeta = async (_req, res, next) => {
  try {
    const data = await inventoryService.listUnitsAndCategories();
    res.status(200).json({ success: true, data });
  } catch (err) {
    next(err);
  }
};

const listIngredients = async (_req, res, next) => {
  try {
    const data = await inventoryService.listIngredients();
    res.status(200).json({ success: true, data });
  } catch (err) {
    next(err);
  }
};

const createIngredient = async (req, res, next) => {
  try {
    const data = await inventoryService.createIngredient(req.body, req.user);
    res.status(201).json({ success: true, message: 'Thêm nguyên liệu thành công.', data });
  } catch (err) {
    next(err);
  }
};

const updateIngredient = async (req, res, next) => {
  try {
    const data = await inventoryService.updateIngredient(req.params.ingredientId, req.body);
    res.status(200).json({ success: true, message: 'Cập nhật nguyên liệu thành công.', data });
  } catch (err) {
    next(err);
  }
};

const stockChange = async (req, res, next) => {
  try {
    const data = await inventoryService.adjustOrImportStock(req.body, req.user);
    res.status(200).json({ success: true, message: 'Cập nhật tồn kho thành công.', data });
  } catch (err) {
    next(err);
  }
};

const recordWastage = async (req, res, next) => {
  try {
    const data = await inventoryService.recordWastage(req.body, req.user);
    res.status(201).json({ success: true, message: 'Đã ghi nhận hao hụt / hủy nguyên liệu.', data });
  } catch (err) {
    next(err);
  }
};

const listSuppliers = async (_req, res, next) => {
  try {
    const data = await inventoryService.listSuppliers();
    res.status(200).json({ success: true, data });
  } catch (err) {
    next(err);
  }
};

const createSupplier = async (req, res, next) => {
  try {
    const data = await inventoryService.createSupplier(req.body, req.user);
    res.status(201).json({ success: true, message: 'Thêm nhà cung cấp thành công.', data });
  } catch (err) {
    next(err);
  }
};

const updateSupplier = async (req, res, next) => {
  try {
    const data = await inventoryService.updateSupplier(req.params.supplierId, req.body, req.user);
    res.status(200).json({ success: true, message: 'Cập nhật nhà cung cấp thành công.', data });
  } catch (err) {
    next(err);
  }
};

const listTransactions = async (req, res, next) => {
  try {
    const data = await inventoryService.listTransactions(req.query.ingredientId || null);
    res.status(200).json({ success: true, data });
  } catch (err) {
    next(err);
  }
};

const getRecipe = async (req, res, next) => {
  try {
    const data = await inventoryService.getRecipeByMenuItem(req.params.menuItemId);
    res.status(200).json({ success: true, data });
  } catch (err) {
    next(err);
  }
};

const saveRecipe = async (req, res, next) => {
  try {
    const data = await inventoryService.saveRecipe(req.params.menuItemId, req.body, req.user);
    res.status(200).json({ success: true, message: 'Lưu định lượng nguyên liệu thành công.', data });
  } catch (err) {
    next(err);
  }
};

const listPurchaseRequests = async (_req, res, next) => {
  try {
    const data = await inventoryService.listPurchaseRequests();
    res.status(200).json({ success: true, data });
  } catch (err) {
    next(err);
  }
};

const createPurchaseRequest = async (req, res, next) => {
  try {
    const data = await inventoryService.createPurchaseRequest(req.body, req.user);
    res.status(201).json({ success: true, message: 'Đã gửi yêu cầu bổ sung nguyên liệu.', data });
  } catch (err) {
    next(err);
  }
};

const reviewPurchaseRequest = async (req, res, next) => {
  try {
    const data = await inventoryService.reviewPurchaseRequest(req.params.requestId, req.body, req.user);
    res.status(200).json({ success: true, message: 'Đã cập nhật duyệt yêu cầu nhập kho.', data });
  } catch (err) {
    next(err);
  }
};

const completePurchaseRequest = async (req, res, next) => {
  try {
    const data = await inventoryService.completePurchaseRequestImport(req.params.requestId, req.body, req.user);
    res.status(200).json({ success: true, message: 'Đã nhập kho hoàn tất và cập nhật tồn kho!', data });
  } catch (err) {
    next(err);
  }
};

module.exports = {
  getMeta,
  listIngredients,
  createIngredient,
  updateIngredient,
  stockChange,
  recordWastage,
  listSuppliers,
  createSupplier,
  updateSupplier,
  listTransactions,
  getRecipe,
  saveRecipe,
  listPurchaseRequests,
  createPurchaseRequest,
  reviewPurchaseRequest,
  completePurchaseRequest,
};
