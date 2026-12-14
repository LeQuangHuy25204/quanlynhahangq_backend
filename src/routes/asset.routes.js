'use strict';

const express = require('express');
const router = express.Router();
const assetController = require('../controllers/asset.controller');
const { authenticate } = require('../middlewares/authMiddleware');
const { requireRole } = require('../middlewares/roleMiddleware');

router.get('/categories', authenticate, requireRole('RestaurantAdmin', 'Kitchen'), assetController.listCategories);
router.get('/', authenticate, requireRole('RestaurantAdmin', 'Kitchen', 'Waiter'), assetController.listAssets);
router.post('/', authenticate, requireRole('RestaurantAdmin'), assetController.createAsset);
router.post('/:assetId/transaction', authenticate, requireRole('RestaurantAdmin'), assetController.recordTransaction);
router.get('/transactions', authenticate, requireRole('RestaurantAdmin', 'Kitchen', 'Waiter'), assetController.listTransactions);
router.get('/maintenance', authenticate, requireRole('RestaurantAdmin', 'Kitchen'), assetController.listMaintenance);
router.post('/maintenance', authenticate, requireRole('RestaurantAdmin', 'Kitchen', 'Waiter'), assetController.createMaintenance);
router.patch('/maintenance/:maintenanceId', authenticate, requireRole('RestaurantAdmin'), assetController.updateMaintenance);

module.exports = router;
