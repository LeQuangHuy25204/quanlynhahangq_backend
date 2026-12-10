'use strict';

const express = require('express');
const router  = express.Router();
const promotionController = require('../controllers/promotion.controller');
const { authenticate } = require('../middlewares/authMiddleware');
const { requireRole }  = require('../middlewares/roleMiddleware');

/**
 * @route   GET /api/promotions
 * @desc    Lấy danh sách khuyến mãi của nhà hàng
 * @access  Cashier, BranchManager, RestaurantAdmin
 */
router.get('/', authenticate, requireRole('Cashier', 'RestaurantAdmin'), promotionController.getPromotions);
router.post('/', authenticate, requireRole('RestaurantAdmin'), promotionController.createPromotion);
router.put('/:promotionId', authenticate, requireRole('RestaurantAdmin'), promotionController.updatePromotion);

module.exports = router;
