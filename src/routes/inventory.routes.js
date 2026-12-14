'use strict';

const express = require('express');
const router = express.Router();
const inventoryController = require('../controllers/inventory.controller');
const { authenticate } = require('../middlewares/authMiddleware');
const { requireRole } = require('../middlewares/roleMiddleware');

// Metadata & Nguyên liệu
router.get('/meta', authenticate, requireRole('Kitchen', 'RestaurantAdmin'), inventoryController.getMeta);
router.get('/ingredients', authenticate, requireRole('Kitchen', 'Waiter', 'RestaurantAdmin'), inventoryController.listIngredients);
router.post('/ingredients', authenticate, requireRole('RestaurantAdmin'), inventoryController.createIngredient);
router.put('/ingredients/:ingredientId', authenticate, requireRole('RestaurantAdmin'), inventoryController.updateIngredient);
router.post('/stock-change', authenticate, requireRole('RestaurantAdmin'), inventoryController.stockChange);
router.post('/wastage', authenticate, requireRole('Kitchen', 'RestaurantAdmin'), inventoryController.recordWastage);

// Nhà cung cấp
router.get('/suppliers', authenticate, requireRole('Kitchen', 'RestaurantAdmin'), inventoryController.listSuppliers);
router.post('/suppliers', authenticate, requireRole('RestaurantAdmin'), inventoryController.createSupplier);
router.put('/suppliers/:supplierId', authenticate, requireRole('RestaurantAdmin'), inventoryController.updateSupplier);

// Lịch sử kho
router.get('/transactions', authenticate, requireRole('Kitchen', 'RestaurantAdmin'), inventoryController.listTransactions);

// Định lượng (Recipe)
router.get('/recipes/:menuItemId', authenticate, requireRole('Kitchen', 'RestaurantAdmin'), inventoryController.getRecipe);
router.put('/recipes/:menuItemId', authenticate, requireRole('RestaurantAdmin'), inventoryController.saveRecipe);

// Yêu cầu nhập hàng từ Bếp
router.get('/purchase-requests', authenticate, requireRole('Kitchen', 'RestaurantAdmin'), inventoryController.listPurchaseRequests);
router.post('/purchase-requests', authenticate, requireRole('Kitchen', 'RestaurantAdmin'), inventoryController.createPurchaseRequest);
router.patch('/purchase-requests/:requestId/review', authenticate, requireRole('RestaurantAdmin'), inventoryController.reviewPurchaseRequest);
router.post('/purchase-requests/:requestId/complete', authenticate, requireRole('RestaurantAdmin'), inventoryController.completePurchaseRequest);

module.exports = router;
