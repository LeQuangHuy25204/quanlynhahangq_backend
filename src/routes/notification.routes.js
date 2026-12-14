'use strict';

const express = require('express');
const router = express.Router();
const notificationController = require('../controllers/notification.controller');
const { authenticate } = require('../middlewares/authMiddleware');
const { requireRole } = require('../middlewares/roleMiddleware');

const STAFF_ROLES = ['RestaurantAdmin', 'Waiter', 'Cashier', 'Kitchen'];

router.get('/', authenticate, requireRole(...STAFF_ROLES), notificationController.listMyNotifications);
router.patch('/read-all', authenticate, requireRole(...STAFF_ROLES), notificationController.markAllAsRead);
router.patch('/:notificationId/read', authenticate, requireRole(...STAFF_ROLES), notificationController.markAsRead);

module.exports = router;
