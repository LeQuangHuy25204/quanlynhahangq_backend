'use strict';

const restaurantService = require('../services/restaurant.service');

const getPublicBrand = async (_req, res, next) => {
  try {
    const data = await restaurantService.getPublicBrand();
    res.status(200).json({ success: true, data });
  } catch (err) {
    next(err);
  }
};

const getRestaurant = async (req, res, next) => {
  try {
    const data = await restaurantService.getRestaurantInfo(req.user);
    res.status(200).json({ success: true, data });
  } catch (err) {
    next(err);
  }
};

const updateRestaurant = async (req, res, next) => {
  try {
    await restaurantService.updateRestaurantInfo(req.body, req.user);
    res.status(200).json({ success: true, message: 'Cập nhật cấu hình nhà hàng thành công.' });
  } catch (err) {
    next(err);
  }
};

module.exports = {
  getPublicBrand,
  getRestaurant,
  updateRestaurant,
};
