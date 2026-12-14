'use strict';

const { pool } = require('../config/db');

const insertNotification = async (
  { targetRole, targetStaffId, type, title, message, referenceType, referenceId },
  conn = pool
) => {
  const [res] = await conn.execute(
    `INSERT INTO notification (TargetRole, TargetStaffID, Type, Title, Message, ReferenceType, ReferenceID)
     VALUES (?, ?, ?, ?, ?, ?, ?)`,
    [targetRole, targetStaffId, type, title, message, referenceType, referenceId]
  );
  return res.insertId;
};

const findNotificationsForUser = async ({ staffId, roleCode, limit = 40 }, conn = pool) => {
  const safeLimit = Math.min(Math.max(parseInt(limit, 10) || 40, 1), 100);
  const [rows] = await conn.execute(
    `SELECT NotificationID, TargetRole, TargetStaffID, Type, Title, Message,
            ReferenceType, ReferenceID, IsRead, CreatedAt
     FROM notification
     WHERE TargetStaffID = ?
        OR TargetRole = ?
        OR TargetRole = 'ALL'
        OR (? = 'RestaurantAdmin' AND TargetRole IS NULL)
     ORDER BY IsRead ASC, CreatedAt DESC, NotificationID DESC
     LIMIT ${safeLimit}`,
    [staffId, roleCode, roleCode]
  );
  return rows;
};

const countUnreadNotificationsForUser = async ({ staffId, roleCode }, conn = pool) => {
  const [countRows] = await conn.execute(
    `SELECT COUNT(*) AS unreadCount
     FROM notification
     WHERE IsRead = 0
       AND (
         TargetStaffID = ?
         OR TargetRole = ?
         OR TargetRole = 'ALL'
         OR (? = 'RestaurantAdmin' AND TargetRole IS NULL)
       )`,
    [staffId, roleCode, roleCode]
  );
  return Number(countRows[0]?.unreadCount || 0);
};

const markNotificationAsRead = async (notificationId, { staffId, roleCode }, conn = pool) => {
  const [result] = await conn.execute(
    `UPDATE notification
     SET IsRead = 1
     WHERE NotificationID = ?
       AND (
         TargetStaffID = ?
         OR TargetRole = ?
         OR TargetRole = 'ALL'
         OR (? = 'RestaurantAdmin' AND TargetRole IS NULL)
       )`,
    [notificationId, staffId, roleCode, roleCode]
  );
  return result.affectedRows;
};

const markAllNotificationsAsRead = async ({ staffId, roleCode }, conn = pool) => {
  const [result] = await conn.execute(
    `UPDATE notification
     SET IsRead = 1
     WHERE IsRead = 0
       AND (
         TargetStaffID = ?
         OR TargetRole = ?
         OR TargetRole = 'ALL'
         OR (? = 'RestaurantAdmin' AND TargetRole IS NULL)
       )`,
    [staffId, roleCode, roleCode]
  );
  return result.affectedRows;
};

module.exports = {
  insertNotification,
  findNotificationsForUser,
  countUnreadNotificationsForUser,
  markNotificationAsRead,
  markAllNotificationsAsRead,
};
