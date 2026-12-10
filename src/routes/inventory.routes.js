'use strict';

const express = require('express');
const router = express.Router();
const inventoryService = require('../services/inventory.service');
const { authenticate } = require('../middlewares/authMiddleware');
const { requireRole } = require('../middlewares/roleMiddleware');

router.get('/meta', authenticate, requireRole('Kitchen', 'RestaurantAdmin'), async (_req, res, next) => {
  try {
    const data = await inventoryService.listUnitsAndCategories();
    res.status(200).json({ success: true, data });
  } catch (err) { next(err); }
});

router.get('/ingredients', authenticate, requireRole('Kitchen', 'Waiter', 'RestaurantAdmin'), async (_req, res, next) => {
  try {
    const data = await inventoryService.listIngredients();
    res.status(200).json({ success: true, data });
  } catch (err) { next(err); }
});

router.post('/ingredients', authenticate, requireRole('RestaurantAdmin'), async (req, res, next) => {
  try {
    const data = await inventoryService.createIngredient(req.body, req.user);
    res.status(201).json({ success: true, message: 'Thêm nguyên liệu thành công.', data });
  } catch (err) { next(err); }
});

router.put('/ingredients/:ingredientId', authenticate, requireRole('RestaurantAdmin'), async (req, res, next) => {
  try {
    const data = await inventoryService.updateIngredient(req.params.ingredientId, req.body);
    res.status(200).json({ success: true, message: 'Cập nhật nguyên liệu thành công.', data });
  } catch (err) { next(err); }
});

router.post('/stock-change', authenticate, requireRole('RestaurantAdmin'), async (req, res, next) => {
  try {
    const data = await inventoryService.adjustOrImportStock(req.body, req.user);
    res.status(200).json({ success: true, message: 'Cập nhật tồn kho thành công.', data });
  } catch (err) { next(err); }
});

router.post('/wastage', authenticate, requireRole('Kitchen', 'RestaurantAdmin'), async (req, res, next) => {
  try {
    const data = await inventoryService.recordWastage(req.body, req.user);
    res.status(201).json({ success: true, message: 'Đã ghi nhận hao hụt / hủy nguyên liệu.', data });
  } catch (err) { next(err); }
});

// Suppliers
router.get('/suppliers', authenticate, requireRole('Kitchen', 'RestaurantAdmin'), async (_req, res, next) => {
  try {
    const data = await inventoryService.listSuppliers();
    res.status(200).json({ success: true, data });
  } catch (err) { next(err); }
});

router.post('/suppliers', authenticate, requireRole('RestaurantAdmin'), async (req, res, next) => {
  try {
    const data = await inventoryService.createSupplier(req.body, req.user);
    res.status(201).json({ success: true, message: 'Thêm nhà cung cấp thành công.', data });
  } catch (err) { next(err); }
});

router.put('/suppliers/:supplierId', authenticate, requireRole('RestaurantAdmin'), async (req, res, next) => {
  try {
    const data = await inventoryService.updateSupplier(req.params.supplierId, req.body, req.user);
    res.status(200).json({ success: true, message: 'Cập nhật nhà cung cấp thành công.', data });
  } catch (err) { next(err); }
});

router.get('/transactions', authenticate, requireRole('Kitchen', 'RestaurantAdmin'), async (req, res, next) => {
  try {
    const data = await inventoryService.listTransactions(req.query.ingredientId || null);
    res.status(200).json({ success: true, data });
  } catch (err) { next(err); }
});

// Recipes
router.get('/recipes/:menuItemId', authenticate, requireRole('Kitchen', 'RestaurantAdmin'), async (req, res, next) => {
  try {
    const data = await inventoryService.getRecipeByMenuItem(req.params.menuItemId);
    res.status(200).json({ success: true, data });
  } catch (err) { next(err); }
});

router.put('/recipes/:menuItemId', authenticate, requireRole('RestaurantAdmin'), async (req, res, next) => {
  try {
    const data = await inventoryService.saveRecipe(req.params.menuItemId, req.body, req.user);
    res.status(200).json({ success: true, message: 'Lưu định lượng nguyên liệu thành công.', data });
  } catch (err) { next(err); }
});

// Purchase requests
router.get('/purchase-requests', authenticate, requireRole('Kitchen', 'RestaurantAdmin'), async (_req, res, next) => {
  try {
    const data = await inventoryService.listPurchaseRequests();
    res.status(200).json({ success: true, data });
  } catch (err) { next(err); }
});

router.post('/purchase-requests', authenticate, requireRole('Kitchen', 'RestaurantAdmin'), async (req, res, next) => {
  try {
    const data = await inventoryService.createPurchaseRequest(req.body, req.user);
    res.status(201).json({ success: true, message: 'Đã gửi yêu cầu bổ sung nguyên liệu.', data });
  } catch (err) { next(err); }
});

router.patch('/purchase-requests/:requestId/review', authenticate, requireRole('RestaurantAdmin'), async (req, res, next) => {
  try {
    const data = await inventoryService.reviewPurchaseRequest(req.params.requestId, req.body, req.user);
    res.status(200).json({ success: true, message: 'Đã cập nhật duyệt yêu cầu nhập kho.', data });
  } catch (err) { next(err); }
});

router.post('/purchase-requests/:requestId/complete', authenticate, requireRole('RestaurantAdmin'), async (req, res, next) => {
  try {
    const data = await inventoryService.completePurchaseRequestImport(req.params.requestId, req.body, req.user);
    res.status(200).json({ success: true, message: 'Đã nhập kho hoàn tất và cập nhật tồn kho!', data });
  } catch (err) { next(err); }
});

module.exports = router;
