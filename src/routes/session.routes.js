'use strict';

const express = require('express');
const router = express.Router();
const sessionController = require('../controllers/session.controller');
const { authenticate } = require('../middlewares/authMiddleware');
const { requireRole } = require('../middlewares/roleMiddleware');

router.post('/qr-scan', sessionController.qrScan);
router.post('/join', sessionController.joinSession);
router.put('/:sessionId/status', authenticate, requireRole('Waiter', 'Cashier', 'RestaurantAdmin'), sessionController.updateSessionStatus);
router.post('/open', authenticate, requireRole('Waiter', 'Cashier', 'RestaurantAdmin'), sessionController.manualOpenSession);
router.post('/merge', authenticate, requireRole('Waiter', 'Cashier', 'RestaurantAdmin'), sessionController.mergeTables);
router.post('/:sessionId/transfer', authenticate, requireRole('Waiter', 'Cashier', 'RestaurantAdmin'), sessionController.transferTable);
router.post('/:sessionId/split', authenticate, requireRole('Waiter', 'Cashier', 'RestaurantAdmin'), sessionController.splitTable);
router.post('/call-staff', sessionController.requestStaffSupport);
router.delete('/:sessionId/call-staff', authenticate, requireRole('Waiter', 'Cashier', 'RestaurantAdmin'), sessionController.resolveStaffSupport);
router.get('/:sessionId', sessionController.getSessionById);

module.exports = router;
