'use strict';

const express = require('express');
const router = express.Router();
const reportController = require('../controllers/report.controller');
const { authenticate } = require('../middlewares/authMiddleware');
const { requireRole } = require('../middlewares/roleMiddleware');

router.get('/restaurant-revenue', authenticate, requireRole('Cashier', 'RestaurantAdmin'), reportController.getRevenueReport);
router.get('/branch-revenue', authenticate, requireRole('Cashier', 'RestaurantAdmin'), reportController.getRevenueReport);
router.get('/dashboard-summary', authenticate, requireRole('Cashier', 'RestaurantAdmin'), reportController.getDashboardSummary);

module.exports = router;
