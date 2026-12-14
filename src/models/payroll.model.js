'use strict';

const { pool } = require('../config/db');

let payrollTablesEnsured = false;

const ensurePayrollTables = async (conn = pool) => {
  if (payrollTablesEnsured) return;
  await conn.execute(`
    CREATE TABLE IF NOT EXISTS payroll_rule (
      RuleID int NOT NULL AUTO_INCREMENT,
      RestaurantID int NOT NULL DEFAULT 1,
      RoleCode varchar(30) COLLATE utf8mb4_unicode_ci NOT NULL,
      HourlyRate decimal(12,2) NOT NULL DEFAULT 35000.00,
      AllowancePerShift decimal(12,2) NOT NULL DEFAULT 25000.00,
      StandardDailyHours decimal(4,2) NOT NULL DEFAULT 7.00,
      OvertimeMultiplier decimal(4,2) NOT NULL DEFAULT 1.50,
      UpdatedBy bigint(20) DEFAULT NULL,
      UpdatedAt datetime NOT NULL DEFAULT current_timestamp() ON UPDATE current_timestamp(),
      PRIMARY KEY (RuleID),
      UNIQUE KEY uk_payroll_rule_role (RestaurantID, RoleCode)
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
  `);

  await conn.execute(`
    CREATE TABLE IF NOT EXISTS staff_payroll_adjustment (
      AdjustmentID bigint(20) NOT NULL AUTO_INCREMENT,
      StaffID bigint(20) NOT NULL,
      YearMonth varchar(7) COLLATE utf8mb4_unicode_ci NOT NULL,
      CustomHourlyRate decimal(12,2) DEFAULT NULL,
      Bonus decimal(12,2) NOT NULL DEFAULT 0.00,
      Deduction decimal(12,2) NOT NULL DEFAULT 0.00,
      Note varchar(255) COLLATE utf8mb4_unicode_ci DEFAULT NULL,
      Status varchar(20) COLLATE utf8mb4_unicode_ci NOT NULL DEFAULT 'DRAFT',
      UpdatedBy bigint(20) DEFAULT NULL,
      UpdatedAt datetime NOT NULL DEFAULT current_timestamp() ON UPDATE current_timestamp(),
      PRIMARY KEY (AdjustmentID),
      UNIQUE KEY uk_staff_payroll_month (StaffID, YearMonth),
      CONSTRAINT fk_payroll_adj_staff FOREIGN KEY (StaffID) REFERENCES staff (StaffID) ON DELETE CASCADE
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
  `);

  const defaults = [
    ['Waiter', 35000, 25000, 6.0, 1.5],
    ['Cashier', 40000, 25000, 6.0, 1.5],
    ['Kitchen', 45000, 30000, 7.0, 1.5],
    ['RestaurantAdmin', 70000, 50000, 8.0, 1.5],
  ];
  for (const [roleCode, rate, allow, stdHrs, ot] of defaults) {
    await conn.execute(
      `INSERT IGNORE INTO payroll_rule (RestaurantID, RoleCode, HourlyRate, AllowancePerShift, StandardDailyHours, OvertimeMultiplier)
       VALUES (1, ?, ?, ?, ?, ?)`,
      [roleCode, rate, allow, stdHrs, ot]
    );
  }

  payrollTablesEnsured = true;
};

const findPayrollRules = async (restaurantId = 1, conn = pool) => {
  const [rows] = await conn.execute(
    `SELECT RuleID, RoleCode, HourlyRate, AllowancePerShift, StandardDailyHours, OvertimeMultiplier, UpdatedAt
     FROM payroll_rule WHERE RestaurantID = ? ORDER BY RuleID ASC`,
    [restaurantId]
  );
  return rows;
};

const findStaffForPayroll = async ({ restaurantId = 1, staffIdFilter = null }, conn = pool) => {
  const staffWhere = ['s.RestaurantID = ?'];
  const staffParams = [restaurantId];
  if (staffIdFilter) {
    staffWhere.push('s.StaffID = ?');
    staffParams.push(Number(staffIdFilter));
  }
  const [rows] = await conn.execute(
    `SELECT s.StaffID, s.FullName, s.Username, rl.RoleCode, rl.RoleName
     FROM staff s
     INNER JOIN role rl ON s.RoleID = rl.RoleID
     WHERE ${staffWhere.join(' AND ')}
     ORDER BY rl.RoleID ASC, s.FullName ASC`,
    staffParams
  );
  return rows;
};

const findAttendanceByYearMonth = async (yearMonth, conn = pool) => {
  const [rows] = await conn.execute(
    `SELECT a.StaffID, a.WorkDate, a.TotalMinutes, a.CheckInTime, a.CheckOutTime, a.Status
     FROM attendance a
     WHERE DATE_FORMAT(a.WorkDate, '%Y-%m') = ?`,
    [yearMonth]
  );
  return rows;
};

const findAdjustmentsByYearMonth = async (yearMonth, conn = pool) => {
  const [rows] = await conn.execute(
    `SELECT * FROM staff_payroll_adjustment WHERE YearMonth = ?`,
    [yearMonth]
  );
  return rows;
};

const upsertPayrollRule = async (
  { restaurantId, roleCode, hourlyRate, allowancePerShift, standardDailyHours, overtimeMultiplier, updatedBy },
  conn = pool
) => {
  await conn.execute(
    `INSERT INTO payroll_rule (RestaurantID, RoleCode, HourlyRate, AllowancePerShift, StandardDailyHours, OvertimeMultiplier, UpdatedBy)
     VALUES (?, ?, ?, ?, ?, ?, ?)
     ON DUPLICATE KEY UPDATE
       HourlyRate = VALUES(HourlyRate),
       AllowancePerShift = VALUES(AllowancePerShift),
       StandardDailyHours = VALUES(StandardDailyHours),
       OvertimeMultiplier = VALUES(OvertimeMultiplier),
       UpdatedBy = VALUES(UpdatedBy)`,
    [restaurantId, roleCode, hourlyRate, allowancePerShift, standardDailyHours, overtimeMultiplier, updatedBy]
  );
};

const upsertStaffAdjustment = async (
  { staffId, yearMonth, customHourlyRate, bonus, deduction, note, status, updatedBy },
  conn = pool
) => {
  await conn.execute(
    `INSERT INTO staff_payroll_adjustment (StaffID, YearMonth, CustomHourlyRate, Bonus, Deduction, Note, Status, UpdatedBy)
     VALUES (?, ?, ?, ?, ?, ?, ?, ?)
     ON DUPLICATE KEY UPDATE
       CustomHourlyRate = VALUES(CustomHourlyRate),
       Bonus = VALUES(Bonus),
       Deduction = VALUES(Deduction),
       Note = VALUES(Note),
       Status = VALUES(Status),
       UpdatedBy = VALUES(UpdatedBy)`,
    [staffId, yearMonth, customHourlyRate, bonus, deduction, note, status, updatedBy]
  );
};

module.exports = {
  ensurePayrollTables,
  findPayrollRules,
  findStaffForPayroll,
  findAttendanceByYearMonth,
  findAdjustmentsByYearMonth,
  upsertPayrollRule,
  upsertStaffAdjustment,
};
