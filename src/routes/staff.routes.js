'use strict';

const express = require('express');
const router = express.Router();
const staffController = require('../controllers/staff.controller');
const { authenticate } = require('../middlewares/authMiddleware');
const { requireRole } = require('../middlewares/roleMiddleware');

router.get('/me', authenticate, requireRole('Waiter', 'Cashier', 'Kitchen', 'RestaurantAdmin'), staffController.getMyProfile);
router.put('/me', authenticate, requireRole('Waiter', 'Cashier', 'Kitchen', 'RestaurantAdmin'), staffController.updateMyProfile);

router.post('/', authenticate, requireRole('RestaurantAdmin'), staffController.createStaff);
router.get('/', authenticate, requireRole('RestaurantAdmin'), staffController.getAllStaff);
router.put('/:staffId', authenticate, requireRole('RestaurantAdmin'), staffController.updateStaff);
router.patch('/:staffId/status', authenticate, requireRole('RestaurantAdmin'), staffController.toggleStaffStatus);

module.exports = router;
