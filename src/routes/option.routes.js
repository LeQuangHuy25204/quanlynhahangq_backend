'use strict';

const express = require('express');
const router = express.Router();
const optionController = require('../controllers/option.controller');
const { authenticate } = require('../middlewares/authMiddleware');
const { requireRole } = require('../middlewares/roleMiddleware');

router.get('/groups', authenticate, requireRole('RestaurantAdmin', 'Kitchen', 'Waiter'), optionController.listGroups);
router.post('/groups', authenticate, requireRole('RestaurantAdmin'), optionController.createGroup);
router.put('/groups/:groupId', authenticate, requireRole('RestaurantAdmin'), optionController.updateGroup);
router.delete('/groups/:groupId', authenticate, requireRole('RestaurantAdmin'), optionController.deleteGroup);

router.post('/values', authenticate, requireRole('RestaurantAdmin'), optionController.createValue);
router.put('/values/:valueId', authenticate, requireRole('RestaurantAdmin'), optionController.updateValue);
router.delete('/values/:valueId', authenticate, requireRole('RestaurantAdmin'), optionController.deleteValue);

module.exports = router;
