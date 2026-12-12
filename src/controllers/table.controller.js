'use strict';

const tableService = require('../services/table.service');

const getAreas = async (req, res, next) => {
  try {
    const data = await tableService.getAreas(req.user);
    res.status(200).json({ success: true, data });
  } catch (err) { next(err); }
};

const createArea = async (req, res, next) => {
  try {
    const data = await tableService.createArea(req.body, req.user);
    res.status(201).json({ success: true, message: 'Tạo khu vực thành công.', data });
  } catch (err) { next(err); }
};

const updateArea = async (req, res, next) => {
  try {
    const data = await tableService.updateArea(req.params.areaId, req.body, req.user);
    res.status(200).json({ success: true, message: 'Cập nhật khu vực thành công.', data });
  } catch (err) { next(err); }
};

const deleteArea = async (req, res, next) => {
  try {
    const data = await tableService.deleteArea(req.params.areaId, req.user);
    res.status(200).json({ success: true, message: data.message, data });
  } catch (err) { next(err); }
};

const getRooms = async (req, res, next) => {
  try {
    const data = await tableService.getRooms(req.query.areaId || null);
    res.status(200).json({ success: true, data });
  } catch (err) { next(err); }
};

const createRoom = async (req, res, next) => {
  try {
    const data = await tableService.createRoom(req.body, req.user);
    res.status(201).json({ success: true, message: 'Tạo phòng thành công.', data });
  } catch (err) { next(err); }
};

const updateRoom = async (req, res, next) => {
  try {
    const data = await tableService.updateRoom(req.params.roomId, req.body, req.user);
    res.status(200).json({ success: true, message: 'Cập nhật phòng thành công.', data });
  } catch (err) { next(err); }
};

const deleteRoom = async (req, res, next) => {
  try {
    const data = await tableService.deleteRoom(req.params.roomId);
    res.status(200).json({ success: true, message: data.message, data });
  } catch (err) { next(err); }
};

const getTables = async (req, res, next) => {
  try {
    const data = await tableService.getTables(req.user);
    res.status(200).json({ success: true, data });
  } catch (err) { next(err); }
};

const createTable = async (req, res, next) => {
  try {
    const data = await tableService.createTable(req.body, req.user);
    res.status(201).json({ success: true, message: 'Tạo bàn ăn thành công.', data });
  } catch (err) { next(err); }
};

const updateTable = async (req, res, next) => {
  try {
    const data = await tableService.updateTable(req.params.tableId, req.body, req.user);
    res.status(200).json({ success: true, message: 'Cập nhật bàn ăn thành công.', data });
  } catch (err) { next(err); }
};

const deleteTable = async (req, res, next) => {
  try {
    const data = await tableService.deleteTable(req.params.tableId, req.user);
    res.status(200).json({ success: true, message: data.message, data });
  } catch (err) { next(err); }
};

module.exports = {
  getAreas,
  createArea,
  updateArea,
  deleteArea,
  getRooms,
  createRoom,
  updateRoom,
  deleteRoom,
  getTables,
  createTable,
  updateTable,
  deleteTable,
};
