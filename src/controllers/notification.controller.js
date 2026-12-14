'use strict';

const notificationService = require('../services/notification.service');

const listMyNotifications = async (req, res, next) => {
  try {
    const data = await notificationService.listMyNotifications(req.user, req.query);
    res.status(200).json({ success: true, data });
  } catch (err) {
    next(err);
  }
};

const markAllAsRead = async (req, res, next) => {
  try {
    const data = await notificationService.markAllAsRead(req.user);
    res.status(200).json({ success: true, data });
  } catch (err) {
    next(err);
  }
};

const markAsRead = async (req, res, next) => {
  try {
    const data = await notificationService.markAsRead(req.params.notificationId, req.user);
    res.status(200).json({ success: true, data });
  } catch (err) {
    next(err);
  }
};

module.exports = {
  listMyNotifications,
  markAllAsRead,
  markAsRead,
};
