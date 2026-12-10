'use strict';

const express = require('express');
const router = express.Router();
const notificationService = require('../services/notification.service');
const { authenticate } = require('../middlewares/authMiddleware');
const { requireRole } = require('../middlewares/roleMiddleware');

const STAFF_ROLES = ['RestaurantAdmin', 'Waiter', 'Cashier', 'Kitchen'];

router.get('/', authenticate, requireRole(...STAFF_ROLES), async (req, res, next) => {
  try {
    const data = await notificationService.listMyNotifications(req.user, req.query);
    res.status(200).json({ success: true, data });
  } catch (err) { next(err); }
});

router.patch('/read-all', authenticate, requireRole(...STAFF_ROLES), async (req, res, next) => {
  try {
    const data = await notificationService.markAllAsRead(req.user);
    res.status(200).json({ success: true, data });
  } catch (err) { next(err); }
});

router.patch('/:notificationId/read', authenticate, requireRole(...STAFF_ROLES), async (req, res, next) => {
  try {
    const data = await notificationService.markAsRead(req.params.notificationId, req.user);
    res.status(200).json({ success: true, data });
  } catch (err) { next(err); }
});

module.exports = router;
