'use strict';

const express = require('express');
const router = express.Router();
const { pool } = require('../config/db');
const { authenticate } = require('../middlewares/authMiddleware');
const { requireRole } = require('../middlewares/roleMiddleware');
const activityLogService = require('../services/activityLog.service');
const { LOG_SEVERITY } = require('../constants/status');

let hourColumnsEnsured = false;
const ensureRestaurantHourColumns = async () => {
  if (hourColumnsEnsured) return;
  const [cols] = await pool.execute(
    `SELECT COLUMN_NAME, DATA_TYPE FROM INFORMATION_SCHEMA.COLUMNS
     WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = 'restaurant'
       AND COLUMN_NAME IN ('ClosingHour', 'KitchenCloseHour', 'Logo')`
  );
  const colMap = new Map(cols.map((c) => [c.COLUMN_NAME, String(c.DATA_TYPE || '').toLowerCase()]));
  if (!colMap.has('ClosingHour')) {
    await pool.execute(`ALTER TABLE restaurant ADD COLUMN ClosingHour time NOT NULL DEFAULT '01:00:00' AFTER BussinessStartHour`);
  }
  if (!colMap.has('KitchenCloseHour')) {
    await pool.execute(`ALTER TABLE restaurant ADD COLUMN KitchenCloseHour time NOT NULL DEFAULT '23:00:00' AFTER ClosingHour`);
  }
  if (colMap.get('Logo') === 'varchar') {
    await pool.execute(`ALTER TABLE restaurant MODIFY COLUMN Logo MEDIUMTEXT DEFAULT NULL`);
  }
  hourColumnsEnsured = true;
};

/**
 * GET /api/restaurant/public-brand
 * Lấy tên, mô tả và logo nhà hàng công khai cho màn hình Login / QR Khách hàng.
 */
router.get('/public-brand', async (req, res, next) => {
  try {
    await ensureRestaurantHourColumns();
    const [rows] = await pool.execute(
      `SELECT Name, Logo, Description FROM restaurant WHERE RestaurantID = 1 LIMIT 1`
    );
    res.status(200).json({ success: true, data: rows[0] || { Name: 'BBQ HUY BẢO', Logo: null, Description: null } });
  } catch (err) { next(err); }
});

const toShortTime = (val, fallback) => {
  if (!val) return fallback;
  const str = String(val).trim();
  const match = str.match(/^(\d{1,2}):(\d{2})/);
  if (!match) return fallback;
  return `${match[1].padStart(2, '0')}:${match[2]}`;
};

const toSqlTime = (val, fallback) => {
  const short = toShortTime(val, fallback);
  return `${short}:00`;
};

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
      await ensureRestaurantHourColumns();
      const restaurantId = req.user.restaurantId || 1;
      const [rows] = await pool.execute(
        `SELECT RestaurantID, Name, Logo, Description, Address, Phone, TaxCode,
                BussinessStartHour, ClosingHour, KitchenCloseHour, VATRate, ServiceFeeRate, Status
         FROM restaurant WHERE RestaurantID = ? LIMIT 1`,
        [restaurantId]
      );
      const row = rows[0] || null;
      if (row) {
        row.StartHour = toShortTime(row.BussinessStartHour, '17:00');
        row.EndHour = toShortTime(row.ClosingHour, '01:00');
        row.KitchenCloseHourShort = toShortTime(row.KitchenCloseHour, '23:00');
      }
      res.status(200).json({ success: true, data: row });
    } catch (err) { next(err); }
  }
);

/**
 * PUT /api/restaurant
 * Cập nhật thông tin nhà hàng, giờ mở/đóng cửa, đóng bếp, VATRate, ServiceFeeRate, Mã số thuế.
 */
router.put(
  '/',
  authenticate,
  requireRole('RestaurantAdmin'),
  async (req, res, next) => {
    try {
      await ensureRestaurantHourColumns();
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
        logo = current.Logo,
        description = current.Description,
        address = current.Address,
        phone = current.Phone,
        taxCode = current.TaxCode,
        bussinessStartHour,
        startHour,
        closingHour,
        endHour,
        kitchenCloseHour,
        vatRate = current.VATRate,
        serviceFeeRate = current.ServiceFeeRate,
      } = req.body;

      const finalStartHour = toSqlTime(startHour || bussinessStartHour || current.BussinessStartHour, '17:00');
      const finalClosingHour = toSqlTime(endHour || closingHour || current.ClosingHour, '01:00');
      const finalKitchenCloseHour = toSqlTime(kitchenCloseHour || current.KitchenCloseHour, '23:00');

      await pool.execute(
        `UPDATE restaurant
         SET Name = ?, Logo = ?, Description = ?, Address = ?, Phone = ?, TaxCode = ?,
             BussinessStartHour = ?, ClosingHour = ?, KitchenCloseHour = ?, VATRate = ?, ServiceFeeRate = ?
         WHERE RestaurantID = ?`,
        [
          String(name).trim(),
          logo ? String(logo).trim() : null,
          description ? String(description).trim() : null,
          String(address).trim(),
          String(phone).trim(),
          String(taxCode).trim(),
          finalStartHour,
          finalClosingHour,
          finalKitchenCloseHour,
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
        description: `Cập nhật cấu hình nhà hàng "${String(name).trim()}" (VAT ${vatRate}%, Phí PV ${serviceFeeRate}%, Giờ: ${finalStartHour.slice(0, 5)} - ${finalClosingHour.slice(0, 5)}).`,
        oldValue: {
          name: current.Name, address: current.Address, phone: current.Phone,
          vatRate: Number(current.VATRate), serviceFeeRate: Number(current.ServiceFeeRate),
          startHour: current.BussinessStartHour, closingHour: current.ClosingHour, kitchenCloseHour: current.KitchenCloseHour,
        },
        newValue: {
          name, address, phone, vatRate: Number(vatRate), serviceFeeRate: Number(serviceFeeRate),
          startHour: finalStartHour, closingHour: finalClosingHour, kitchenCloseHour: finalKitchenCloseHour,
        },
      });

      res.status(200).json({ success: true, message: 'Cập nhật cấu hình nhà hàng thành công.' });
    } catch (err) { next(err); }
  }
);

module.exports = router;
