'use strict';

const { pool } = require('../config/db');

let hourColumnsEnsured = false;

const ensureRestaurantHourColumns = async (conn = pool) => {
  if (hourColumnsEnsured) return;
  const [cols] = await conn.execute(
    `SELECT COLUMN_NAME, DATA_TYPE FROM INFORMATION_SCHEMA.COLUMNS
     WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = 'restaurant'
       AND COLUMN_NAME IN ('ClosingHour', 'KitchenCloseHour', 'Logo')`
  );
  const colMap = new Map(cols.map((c) => [c.COLUMN_NAME, String(c.DATA_TYPE || '').toLowerCase()]));
  if (!colMap.has('ClosingHour')) {
    await conn.execute(`ALTER TABLE restaurant ADD COLUMN ClosingHour time NOT NULL DEFAULT '01:00:00' AFTER BussinessStartHour`);
  }
  if (!colMap.has('KitchenCloseHour')) {
    await conn.execute(`ALTER TABLE restaurant ADD COLUMN KitchenCloseHour time NOT NULL DEFAULT '23:00:00' AFTER ClosingHour`);
  }
  if (colMap.get('Logo') === 'varchar') {
    await conn.execute(`ALTER TABLE restaurant MODIFY COLUMN Logo MEDIUMTEXT DEFAULT NULL`);
  }
  hourColumnsEnsured = true;
};

const findPublicBrand = async (restaurantId = 1, conn = pool) => {
  const [rows] = await conn.execute(
    `SELECT Name, Logo, Description FROM restaurant WHERE RestaurantID = ? LIMIT 1`,
    [restaurantId]
  );
  return rows[0] || null;
};

const findRestaurantById = async (restaurantId = 1, conn = pool) => {
  const [rows] = await conn.execute(
    `SELECT RestaurantID, Name, Logo, Description, Address, Phone, TaxCode,
            BussinessStartHour, ClosingHour, KitchenCloseHour, VATRate, ServiceFeeRate, Status
     FROM restaurant WHERE RestaurantID = ? LIMIT 1`,
    [restaurantId]
  );
  return rows[0] || null;
};

const findRestaurantRawById = async (restaurantId = 1, conn = pool) => {
  const [rows] = await conn.execute(
    `SELECT * FROM restaurant WHERE RestaurantID = ? LIMIT 1`,
    [restaurantId]
  );
  return rows[0] || null;
};

const updateRestaurantConfig = async (
  restaurantId,
  {
    name,
    logo,
    description,
    address,
    phone,
    taxCode,
    bussinessStartHour,
    closingHour,
    kitchenCloseHour,
    vatRate,
    serviceFeeRate,
  },
  conn = pool
) => {
  const [result] = await conn.execute(
    `UPDATE restaurant
     SET Name = ?, Logo = ?, Description = ?, Address = ?, Phone = ?, TaxCode = ?,
         BussinessStartHour = ?, ClosingHour = ?, KitchenCloseHour = ?, VATRate = ?, ServiceFeeRate = ?
     WHERE RestaurantID = ?`,
    [
      name,
      logo,
      description,
      address,
      phone,
      taxCode,
      bussinessStartHour,
      closingHour,
      kitchenCloseHour,
      vatRate,
      serviceFeeRate,
      restaurantId,
    ]
  );
  return result.affectedRows;
};

module.exports = {
  ensureRestaurantHourColumns,
  findPublicBrand,
  findRestaurantById,
  findRestaurantRawById,
  updateRestaurantConfig,
};
