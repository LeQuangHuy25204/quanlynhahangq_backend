'use strict';

const { pool } = require('../config/db');

/**
 * Tìm nhân viên bằng username (mô hình 1 nhà hàng).
 */
const findStaffByUsername = async (username) => {
  const [rows] = await pool.execute(
    `SELECT
       s.StaffID,
       COALESCE(s.RestaurantID, 1) AS RestaurantID,
       s.FullName,
       s.Username,
       s.PasswordHash,
       s.Status,
       r.RoleCode,
       r.RoleName
     FROM staff s
     INNER JOIN role r ON s.RoleID = r.RoleID
     WHERE s.Username = ?
     LIMIT 1`,
    [username]
  );
  return rows[0] || null;
};

module.exports = { findStaffByUsername };
