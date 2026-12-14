'use strict';

const express = require('express');
const router = express.Router();
const restaurantController = require('../controllers/restaurant.controller');
const { authenticate } = require('../middlewares/authMiddleware');
const { requireRole } = require('../middlewares/roleMiddleware');

// Công khai cho màn hình Login / QR Khách hàng
router.get('/public-brand', restaurantController.getPublicBrand);

// Cấu hình nhà hàng (1 nhà hàng duy nhất)
router.get('/', authenticate, requireRole('Waiter', 'Cashier', 'Kitchen', 'RestaurantAdmin'), restaurantController.getRestaurant);
router.put('/', authenticate, requireRole('RestaurantAdmin'), restaurantController.updateRestaurant);

module.exports = router;
