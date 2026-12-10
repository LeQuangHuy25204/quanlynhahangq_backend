'use strict';

const express = require('express');
const router = express.Router();
const { pool } = require('../config/db');
const { authenticate } = require('../middlewares/authMiddleware');
const { requireRole } = require('../middlewares/roleMiddleware');
const activityLogService = require('../services/activityLog.service');
const { LOG_SEVERITY } = require('../constants/status');

/**
 * GET /api/restaurant
 * Lấy thông tin cấu hình nhà hàng (1 nhà hàng duy nhất).
 */
router.get(
  '/',
  authenticate,
  requireRole('Waiter', 'Cashier', 'Kitchen', 'RestaurantAdmin'),
  async (req, res, next) => {
    try {
      const restaurantId = req.user.restaurantId || 1;
      const [rows] = await pool.execute(
        `SELECT RestaurantID, Name, Logo, Description, Address, Phone, TaxCode,
                BussinessStartHour, VATRate, ServiceFeeRate, Status
         FROM restaurant WHERE RestaurantID = ? LIMIT 1`,
        [restaurantId]
      );
      res.status(200).json({ success: true, data: rows[0] || null });
    } catch (err) { next(err); }
  }
);

/**
 * PUT /api/restaurant
 * Cập nhật thông tin nhà hàng, giờ mở cửa, VATRate, ServiceFeeRate, Mã số thuế.
 */
router.put(
  '/',
  authenticate,
  requireRole('RestaurantAdmin'),
  async (req, res, next) => {
    try {
      const restaurantId = req.user.restaurantId || 1;
      const [existingRows] = await pool.execute(
        `SELECT * FROM restaurant WHERE RestaurantID = ? LIMIT 1`,
        [restaurantId]
      );
      const current = existingRows[0];
      if (!current) {
        return res.status(404).json({ success: false, message: 'Không tìm thấy thông tin nhà hàng.' });
      }

      const {
        name = current.Name,
        description = current.Description,
        address = current.Address,
        phone = current.Phone,
        taxCode = current.TaxCode,
        bussinessStartHour = current.BussinessStartHour,
        vatRate = current.VATRate,
        serviceFeeRate = current.ServiceFeeRate,
      } = req.body;

      await pool.execute(
        `UPDATE restaurant
         SET Name = ?, Description = ?, Address = ?, Phone = ?, TaxCode = ?,
             BussinessStartHour = ?, VATRate = ?, ServiceFeeRate = ?
         WHERE RestaurantID = ?`,
        [
          String(name).trim(),
          description || null,
          String(address).trim(),
          String(phone).trim(),
          String(taxCode).trim(),
          bussinessStartHour,
          parseFloat(vatRate) || 0,
          parseFloat(serviceFeeRate) || 0,
          restaurantId,
        ]
      );

      await activityLogService.logStaffAction(req.user, {
        entityType: 'Restaurant',
        entityId: restaurantId,
        action: 'RESTAURANT_UPDATE',
        severity: LOG_SEVERITY.CRITICAL,
        description: `Cập nhật cấu hình nhà hàng "${String(name).trim()}" (VAT ${vatRate}%, Phí PV ${serviceFeeRate}%).`,
        oldValue: {
          name: current.Name, address: current.Address, phone: current.Phone,
          vatRate: Number(current.VATRate), serviceFeeRate: Number(current.ServiceFeeRate),
        },
        newValue: { name, address, phone, vatRate: Number(vatRate), serviceFeeRate: Number(serviceFeeRate) },
      });

      res.status(200).json({ success: true, message: 'Cập nhật cấu hình nhà hàng thành công.' });
    } catch (err) { next(err); }
  }
);

module.exports = router;
