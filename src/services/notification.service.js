'use strict';

const notificationModel = require('../models/notification.model');
const { emitToRole, getIO } = require('../utils/socket');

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
    const notificationId = await notificationModel.insertNotification({
      targetRole,
      targetStaffId,
      type,
      title,
      message,
      referenceType,
      referenceId,
    });
    const payload = {
      notificationId,
      type,
      title,
      message,
      referenceType,
      referenceId,
    };
    if (targetRole) {
      emitToRole(targetRole, 'notification:new', payload);
    } else if (targetStaffId) {
      getIO()?.to(`staff:${targetStaffId}`).emit('notification:new', payload);
    }
    return notificationId;
  } catch (err) {
    console.error('[NOTIFICATION] Error creating notification:', err.message);
    return null;
  }
};

const listMyNotifications = async (actorUser, { limit = 40 } = {}) => {
  const roleCode = actorUser.roleCode || 'Waiter';
  const staffId = actorUser.staffId || 0;

  const rows = await notificationModel.findNotificationsForUser({ staffId, roleCode, limit });
  const unreadCount = await notificationModel.countUnreadNotificationsForUser({ staffId, roleCode });

  return {
    unreadCount,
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
  await notificationModel.markNotificationAsRead(notificationId, { staffId, roleCode });
  return { notificationId: Number(notificationId), isRead: true };
};

const markAllAsRead = async (actorUser) => {
  const roleCode = actorUser.roleCode || 'Waiter';
  const staffId = actorUser.staffId || 0;
  await notificationModel.markAllNotificationsAsRead({ staffId, roleCode });
  return { success: true };
};

module.exports = {
  createNotification,
  listMyNotifications,
  markAsRead,
  markAllAsRead,
};
