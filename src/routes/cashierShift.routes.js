'use strict';

const express = require('express');
const router = express.Router();
const cashierShiftService = require('../services/cashierShift.service');
const { authenticate } = require('../middlewares/authMiddleware');
const { requireRole } = require('../middlewares/roleMiddleware');

router.get('/current', authenticate, requireRole('Cashier', 'RestaurantAdmin'), async (req, res, next) => {
  try {
    const data = await cashierShiftService.getCurrentShift(req.user);
    res.status(200).json({ success: true, data });
  } catch (err) { next(err); }
});

router.get('/history', authenticate, requireRole('Cashier', 'RestaurantAdmin'), async (req, res, next) => {
  try {
    const data = await cashierShiftService.listShiftHistory(req.user);
    res.status(200).json({ success: true, data });
  } catch (err) { next(err); }
});

router.post('/open', authenticate, requireRole('Cashier', 'RestaurantAdmin'), async (req, res, next) => {
  try {
    const data = await cashierShiftService.openShift(req.body, req.user);
    res.status(201).json({ success: true, message: 'Đã mở ca thu ngân!', data });
  } catch (err) { next(err); }
});

router.post('/close', authenticate, requireRole('Cashier', 'RestaurantAdmin'), async (req, res, next) => {
  try {
    const data = await cashierShiftService.closeShift(req.body, req.user);
    res.status(200).json({ success: true, message: 'Đã chốt ca thu ngân (Z-Report) thành công!', data });
  } catch (err) { next(err); }
});

module.exports = router;
