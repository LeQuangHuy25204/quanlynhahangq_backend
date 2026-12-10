'use strict';

const { pool } = require('../config/db');
const { emitToRole } = require('../utils/socket');

const createNotification = async ({
  targetRole = 'RestaurantAdmin',
  targetStaffId = null,
  type = 'SYSTEM',
  title,
  message,
  referenceType = null,
  referenceId = null,
}) => {
  try {
    const [res] = await pool.execute(
      `INSERT INTO notification (TargetRole, TargetStaffID, Type, Title, Message, ReferenceType, ReferenceID)
       VALUES (?, ?, ?, ?, ?, ?, ?)`,
      [targetRole, targetStaffId, type, title, message, referenceType, referenceId]
    );
    if (targetRole) {
      emitToRole(targetRole, 'notification:new', {
        notificationId: res.insertId,
        type,
        title,
        message,
        referenceType,
        referenceId,
      });
    }
    return res.insertId;
  } catch (err) {
    console.error('[NOTIFICATION] Error creating notification:', err.message);
    return null;
  }
};

const listMyNotifications = async (actorUser, { limit = 40 } = {}) => {
  const safeLimit = Math.min(Math.max(parseInt(limit, 10) || 40, 1), 100);
  const roleCode = actorUser.roleCode || 'Waiter';
  const staffId = actorUser.staffId || 0;

  const [rows] = await pool.execute(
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

  const [countRows] = await pool.execute(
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

  return {
    unreadCount: Number(countRows[0]?.unreadCount || 0),
    notifications: rows.map((n) => ({
      notificationId: n.NotificationID,
      targetRole: n.TargetRole,
      targetStaffId: n.TargetStaffID,
      type: n.Type,
      title: n.Title,
      message: n.Message,
      referenceType: n.ReferenceType,
      referenceId: n.ReferenceID,
      isRead: n.IsRead === 1,
      createdAt: n.CreatedAt,
    })),
  };
};

const markAsRead = async (notificationId, actorUser) => {
  const roleCode = actorUser.roleCode || 'Waiter';
  const staffId = actorUser.staffId || 0;
  await pool.execute(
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
  return { notificationId: Number(notificationId), isRead: true };
};

const markAllAsRead = async (actorUser) => {
  const roleCode = actorUser.roleCode || 'Waiter';
  const staffId = actorUser.staffId || 0;
  await pool.execute(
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
  return { success: true };
};

module.exports = {
  createNotification,
  listMyNotifications,
  markAsRead,
  markAllAsRead,
};
