'use strict';

const express = require('express');
const router = express.Router();
const tableController = require('../controllers/table.controller');
const { authenticate } = require('../middlewares/authMiddleware');
const { requireRole } = require('../middlewares/roleMiddleware');

// Areas
router.get('/areas', authenticate, requireRole('Waiter', 'Cashier', 'Kitchen', 'RestaurantAdmin'), tableController.getAreas);
router.post('/areas', authenticate, requireRole('RestaurantAdmin'), tableController.createArea);
router.put('/areas/:areaId', authenticate, requireRole('RestaurantAdmin'), tableController.updateArea);
router.delete('/areas/:areaId', authenticate, requireRole('RestaurantAdmin'), tableController.deleteArea);

// Rooms
router.get('/rooms', authenticate, requireRole('Waiter', 'Cashier', 'Kitchen', 'RestaurantAdmin'), tableController.getRooms);
router.post('/rooms', authenticate, requireRole('RestaurantAdmin'), tableController.createRoom);
router.put('/rooms/:roomId', authenticate, requireRole('RestaurantAdmin'), tableController.updateRoom);
router.delete('/rooms/:roomId', authenticate, requireRole('RestaurantAdmin'), tableController.deleteRoom);

// Tables
router.get('/', authenticate, requireRole('Waiter', 'Cashier', 'Kitchen', 'RestaurantAdmin'), tableController.getTables);
router.post('/', authenticate, requireRole('RestaurantAdmin'), tableController.createTable);
router.put('/:tableId', authenticate, requireRole('RestaurantAdmin'), tableController.updateTable);
router.delete('/:tableId', authenticate, requireRole('RestaurantAdmin'), tableController.deleteTable);

module.exports = router;
