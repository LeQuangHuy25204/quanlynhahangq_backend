'use strict';

const express = require('express');
const router = express.Router();
const menuController = require('../controllers/menu.controller');
const { authenticate } = require('../middlewares/authMiddleware');
const { requireRole } = require('../middlewares/roleMiddleware');

router.get('/', menuController.getMenu);
router.get('/tags', menuController.getTags);
router.post('/tags', authenticate, requireRole('RestaurantAdmin'), menuController.createTag);
router.get('/admin', authenticate, requireRole('Kitchen', 'Waiter', 'RestaurantAdmin'), menuController.getAdminMenu);
router.get('/categories', authenticate, requireRole('Kitchen', 'Waiter', 'RestaurantAdmin'), menuController.getCategories);
router.post('/categories', authenticate, requireRole('RestaurantAdmin'), menuController.createCategory);
router.post('/items', authenticate, requireRole('RestaurantAdmin'), menuController.addMenuItem);
router.put('/items/:menuItemId', authenticate, requireRole('RestaurantAdmin'), menuController.updateMenuItem);
router.put('/items/:menuItemId/options', authenticate, requireRole('RestaurantAdmin'), menuController.setItemOptions);
router.put('/items/:menuItemId/tags', authenticate, requireRole('RestaurantAdmin'), menuController.setItemTags);
router.patch('/items/:menuItemId/availability', authenticate, requireRole('Kitchen', 'RestaurantAdmin'), menuController.setAvailability);

module.exports = router;
