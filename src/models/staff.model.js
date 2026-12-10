'use strict';

const { pool } = require('../config/db');

const findByUsernameInRestaurant = async (username, restaurantId = 1) => {
  const [rows] = await pool.execute(
    `SELECT StaffID FROM staff WHERE Username = ? AND COALESCE(RestaurantID, 1) = ? LIMIT 1`,
    [username, restaurantId]
  );
  return rows[0] || null;
};

const findRoleByCode = async (roleCode) => {
  const [rows] = await pool.execute(
    `SELECT RoleID, RoleCode, RoleName FROM role WHERE RoleCode = ? AND IsActive = 1 LIMIT 1`,
    [roleCode]
  );
  return rows[0] || null;
};

const createStaff = async ({ restaurantId = 1, roleId, fullName, phone, email, username, passwordHash }) => {
  // Keep BranchID=1 fallback if old column still exists in migrated DB
  const [cols] = await pool.execute(`SHOW COLUMNS FROM staff LIKE 'BranchID'`);
  if (cols.length > 0) {
    const [result] = await pool.execute(
      `INSERT INTO staff (RestaurantID, BranchID, RoleID, FullName, Phone, Email, Username, PasswordHash, Status)
       VALUES (?, 1, ?, ?, ?, ?, ?, ?, 1)`,
      [restaurantId, roleId, fullName, phone, email || null, username, passwordHash]
    );
    return result.insertId;
  }
  const [result] = await pool.execute(
    `INSERT INTO staff (RestaurantID, RoleID, FullName, Phone, Email, Username, PasswordHash, Status)
     VALUES (?, ?, ?, ?, ?, ?, ?, 1)`,
    [restaurantId, roleId, fullName, phone, email || null, username, passwordHash]
  );
  return result.insertId;
};

const findAllStaff = async (restaurantId = 1) => {
  const [rows] = await pool.execute(
    `SELECT
       s.StaffID, s.FullName, s.Phone, s.Email, s.Username,
       s.Status, s.CreatedAt,
       r.RoleCode, r.RoleName
     FROM staff s
     INNER JOIN role r ON s.RoleID = r.RoleID
     WHERE COALESCE(s.RestaurantID, 1) = ?
     ORDER BY s.CreatedAt DESC`,
    [restaurantId]
  );
  return rows;
};

const findStaffById = async (staffId) => {
  const [rows] = await pool.execute(
    `SELECT
       s.StaffID, COALESCE(s.RestaurantID, 1) AS RestaurantID,
       s.FullName, s.Phone, s.Email, s.Username,
       s.Status, s.CreatedAt, s.RoleID,
       r.RoleCode, r.RoleName
     FROM staff s
     INNER JOIN role r ON s.RoleID = r.RoleID
     WHERE s.StaffID = ?
     LIMIT 1`,
    [staffId]
  );
  return rows[0] || null;
};

const updateStaff = async (staffId, { fullName, phone, email, roleId, passwordHash = null }) => {
  if (passwordHash) {
    await pool.execute(
      `UPDATE staff SET FullName = ?, Phone = ?, Email = ?, RoleID = ?, PasswordHash = ? WHERE StaffID = ?`,
      [fullName, phone, email || null, roleId, passwordHash, staffId]
    );
  } else {
    await pool.execute(
      `UPDATE staff SET FullName = ?, Phone = ?, Email = ?, RoleID = ? WHERE StaffID = ?`,
      [fullName, phone, email || null, roleId, staffId]
    );
  }
};

const updateStaffStatus = async (staffId, status) => {
  const [result] = await pool.execute(
    `UPDATE staff SET Status = ? WHERE StaffID = ?`,
    [status, staffId]
  );
  return result.affectedRows;
};

module.exports = {
  findByUsernameInRestaurant,
  findRoleByCode,
  createStaff,
  findAllStaff,
  findStaffById,
  updateStaff,
  updateStaffStatus,
};
