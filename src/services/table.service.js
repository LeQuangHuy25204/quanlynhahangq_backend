'use strict';

const crypto = require('crypto');
const tableModel = require('../models/table.model');
const sessionService = require('./session.service');
const attendanceService = require('./attendance.service');
const activityLogService = require('./activityLog.service');
const { emitToStaff } = require('../utils/socket');
const { LOG_SEVERITY } = require('../constants/status');

const getAreas = async (actorUser) => {
  return tableModel.findAllAreas(actorUser?.restaurantId || 1);
};

const createArea = async (data, actorUser) => {
  const { name, description, areaType, maxStaff } = data;
  if (!name) {
    const err = new Error('Tên khu vực là bắt buộc.');
    err.statusCode = 400;
    throw err;
  }
  const parsedMax = maxStaff !== undefined ? parseInt(maxStaff, 10) : 4;
  if (!Number.isInteger(parsedMax) || parsedMax < 1 || parsedMax > 50) {
    const err = new Error('Số nhân viên tối đa mỗi khu vực phải từ 1 đến 50.');
    err.statusCode = 400;
    throw err;
  }
  const areaId = await tableModel.createArea({
    restaurantId: actorUser.restaurantId || 1,
    name: String(name).trim(),
    description: description ? String(description).trim() : null,
    areaType: areaType || 'NORMAL',
    maxStaff: parsedMax,
  });
  await activityLogService.logStaffAction(actorUser, {
    entityType: 'Area',
    entityId: areaId,
    action: 'AREA_CREATE',
    severity: LOG_SEVERITY.INFO,
    description: `Tạo khu vực "${name}" (${areaType || 'NORMAL'}, tối đa ${parsedMax} NV).`,
    newValue: { areaId, name, description, areaType: areaType || 'NORMAL', maxStaff: parsedMax },
  });
  emitToStaff('table:updated', { type: 'AREA_CREATE', areaId });
  return { areaId, name, maxStaff: parsedMax };
};

const updateArea = async (areaId, data, actorUser) => {
  const current = await tableModel.findAreaById(areaId);
  if (!current) {
    const err = new Error('Không tìm thấy khu vực.');
    err.statusCode = 404;
    throw err;
  }
  const name = data.name ? String(data.name).trim() : current.Name;
  const description = data.description !== undefined ? data.description : current.Description;
  const areaType = data.areaType || current.AreaType || 'NORMAL';
  const maxStaff = data.maxStaff !== undefined ? parseInt(data.maxStaff, 10) : Number(current.MaxStaff ?? 4);
  if (!Number.isInteger(maxStaff) || maxStaff < 1 || maxStaff > 50) {
    const err = new Error('Số nhân viên tối đa mỗi khu vực phải từ 1 đến 50.');
    err.statusCode = 400;
    throw err;
  }
  const isActive = data.isActive !== undefined ? (data.isActive ? 1 : 0) : current.IsActive;

  await tableModel.updateArea(areaId, { name, description, areaType, maxStaff, isActive });
  await activityLogService.logStaffAction(actorUser, {
    entityType: 'Area',
    entityId: parseInt(areaId, 10),
    action: 'AREA_UPDATE',
    severity: LOG_SEVERITY.INFO,
    description: `Cập nhật khu vực "${name}" (tối đa ${maxStaff} NV).`,
    oldValue: { name: current.Name, areaType: current.AreaType, maxStaff: current.MaxStaff, isActive: current.IsActive },
    newValue: { name, areaType, maxStaff, isActive },
  });
  emitToStaff('table:updated', { type: 'AREA_UPDATE', areaId });
  return { areaId: parseInt(areaId, 10), name, maxStaff, isActive };
};

const deleteArea = async (areaId, actorUser) => {
  const current = await tableModel.findAreaById(areaId);
  if (!current) {
    const err = new Error('Không tìm thấy khu vực.');
    err.statusCode = 404;
    throw err;
  }
  const res = await tableModel.deleteArea(areaId);
  if (!res.canHardDelete) {
    await tableModel.updateArea(areaId, {
      name: current.Name,
      description: current.Description,
      areaType: current.AreaType,
      isActive: 0,
    });
    return { deleted: false, deactivated: true, message: 'Khu vực đã có phòng/bàn nên đã chuyển sang ngừng hoạt động.' };
  }
  await activityLogService.logStaffAction(actorUser, {
    entityType: 'Area',
    entityId: parseInt(areaId, 10),
    action: 'AREA_DELETE',
    severity: LOG_SEVERITY.WARNING,
    description: `Xóa khu vực "${current.Name}".`,
  });
  emitToStaff('table:updated', { type: 'AREA_DELETE', areaId });
  return { deleted: true, message: 'Xóa khu vực thành công.' };
};

// ── ROOMS ───────────────────────────────────────────────────────────

const getRooms = async (areaId = null) => {
  return tableModel.findAllRooms(areaId);
};

const createRoom = async (data, actorUser) => {
  const { areaId, name, description, capacity } = data;
  if (!areaId || !name) {
    const err = new Error('areaId và name là bắt buộc.');
    err.statusCode = 400;
    throw err;
  }
  const roomId = await tableModel.createRoom({
    areaId: parseInt(areaId, 10),
    name: String(name).trim(),
    description: description ? String(description).trim() : null,
    capacity: capacity ? parseInt(capacity, 10) : 10,
  });
  await activityLogService.logStaffAction(actorUser, {
    entityType: 'Room',
    entityId: roomId,
    action: 'ROOM_CREATE',
    severity: LOG_SEVERITY.INFO,
    description: `Tạo phòng "${name}" thuộc khu vực #${areaId}.`,
    newValue: { roomId, areaId, name, capacity: capacity || 10 },
  });
  emitToStaff('table:updated', { type: 'ROOM_CREATE', roomId });
  return { roomId, name };
};

const updateRoom = async (roomId, data, actorUser) => {
  const current = await tableModel.findRoomById(roomId);
  if (!current) {
    const err = new Error('Không tìm thấy phòng.');
    err.statusCode = 404;
    throw err;
  }
  await tableModel.updateRoom(roomId, {
    areaId: data.areaId ? parseInt(data.areaId, 10) : current.AreaID,
    name: data.name ? String(data.name).trim() : current.Name,
    description: data.description !== undefined ? data.description : current.Description,
    capacity: data.capacity ? parseInt(data.capacity, 10) : current.Capacity,
    isActive: data.isActive !== undefined ? (data.isActive ? 1 : 0) : current.IsActive,
  });
  emitToStaff('table:updated', { type: 'ROOM_UPDATE', roomId });
  return { roomId: parseInt(roomId, 10) };
};

const deleteRoom = async (roomId) => {
  const current = await tableModel.findRoomById(roomId);
  if (!current) {
    const err = new Error('Không tìm thấy phòng.');
    err.statusCode = 404;
    throw err;
  }
  const res = await tableModel.deleteRoom(roomId);
  if (!res.canHardDelete) {
    await tableModel.updateRoom(roomId, {
      areaId: current.AreaID,
      name: current.Name,
      description: current.Description,
      capacity: current.Capacity,
      isActive: 0,
    });
    return { deleted: false, deactivated: true, message: 'Phòng đang có bàn trực thuộc nên đã ngừng kích hoạt.' };
  }
  emitToStaff('table:updated', { type: 'ROOM_DELETE', roomId });
  return { deleted: true, message: 'Xóa phòng thành công.' };
};

// ── TABLES ──────────────────────────────────────────────────────────

const getTables = async (actorUser = null) => {
  await sessionService.closeExpiredWaitingSessions();
  let rows = await tableModel.findAllTablesWithActiveSession();
  if (actorUser && actorUser.roleCode === 'Waiter') {
    const assignedAreas = await attendanceService.getStaffCurrentAssignedAreas(actorUser.staffId);
    if (assignedAreas.length > 0) {
      const allowedIds = new Set(assignedAreas.map((a) => Number(a.AreaID)));
      rows = rows.filter((row) => allowedIds.has(Number(row.AreaID)));
    }
  }
  return rows.map((row) => ({
    TableID: row.TableID,
    Name: row.Name,
    Capacity: row.Capacity,
    QRCode: row.QRCode,
    IsActive: row.IsActive,
    TableStatus: row.TableStatus,
    AreaID: row.AreaID,
    AreaName: row.AreaName,
    AreaType: row.AreaType,
    RoomID: row.RoomID,
    RoomName: row.RoomName,
    Session: row.SessionID
      ? {
          SessionID: row.SessionID,
          Status: row.SessionStatus,
          JoinCode: row.JoinCode,
          GuestCount: row.GuestCount,
          StartTime: row.StartTime,
          CreatedAt: row.CreatedAt,
          WaitTimeoutSeconds: sessionService.WAIT_OPEN_TIMEOUT_SECONDS,
          TotalAmount: parseFloat(row.TotalAmount) || 0,
          CancelRequestCount: Number(row.CancelRequestCount || 0),
          MergedTableCount: Number(row.MergedTableCount || 1),
          NeedSupport: Boolean(row.NeedStaffSupport),
          SupportNote: row.SupportNote || null,
          Order: row.LatestOrderStatus !== null && row.LatestOrderStatus !== undefined
            ? { Status: row.LatestOrderStatus }
            : null,
        }
      : null,
  }));
};

const createTable = async (data, actorUser) => {
  const { areaId, roomId, name, capacity, qrCode } = data;
  if (!areaId || !name) {
    const err = new Error('areaId và name là bắt buộc.');
    err.statusCode = 400;
    throw err;
  }
  const finalQR = qrCode ? String(qrCode).trim() : `table_${crypto.randomBytes(4).toString('hex')}`;
  const tableId = await tableModel.createTable({
    areaId: parseInt(areaId, 10),
    roomId: roomId ? parseInt(roomId, 10) : null,
    name: String(name).trim(),
    capacity: capacity ? parseInt(capacity, 10) : 4,
    qrCode: finalQR,
  });

  await activityLogService.logStaffAction(actorUser, {
    entityType: 'Table',
    entityId: tableId,
    action: 'TABLE_CREATE',
    severity: LOG_SEVERITY.INFO,
    description: `Tạo bàn "${name}" (QR: ${finalQR}) tại khu vực #${areaId}.`,
    newValue: { tableId, areaId, roomId: roomId || null, name, qrCode: finalQR },
  });
  emitToStaff('table:updated', { type: 'TABLE_CREATE', tableId });
  return { tableId, name, qrCode: finalQR };
};

const updateTable = async (tableId, data, actorUser) => {
  const current = await tableModel.findTableById(tableId);
  if (!current) {
    const err = new Error('Không tìm thấy bàn ăn.');
    err.statusCode = 404;
    throw err;
  }

  const nextAreaId = data.areaId ? parseInt(data.areaId, 10) : current.AreaID;
  const nextRoomId = data.roomId !== undefined ? (data.roomId ? parseInt(data.roomId, 10) : null) : current.RoomID;
  const nextName = data.name ? String(data.name).trim() : current.Name;
  const nextCapacity = data.capacity ? parseInt(data.capacity, 10) : (current.Capacity || 4);
  const nextQR = data.qrCode ? String(data.qrCode).trim() : current.QRCode;
  const nextActive = data.isActive !== undefined ? (data.isActive ? 1 : 0) : current.IsActive;
  const nextStatus = data.tableStatus !== undefined ? parseInt(data.tableStatus, 10) : current.TableStatus;

  await tableModel.updateTable(tableId, {
    areaId: nextAreaId,
    roomId: nextRoomId,
    name: nextName,
    capacity: nextCapacity,
    qrCode: nextQR,
    isActive: nextActive,
    tableStatus: nextStatus,
  });

  await activityLogService.logStaffAction(actorUser, {
    entityType: 'Table',
    entityId: parseInt(tableId, 10),
    action: 'TABLE_UPDATE',
    severity: LOG_SEVERITY.INFO,
    description: `Cập nhật thông tin bàn "${nextName}".`,
    oldValue: { areaId: current.AreaID, roomId: current.RoomID, name: current.Name, isActive: current.IsActive },
    newValue: { areaId: nextAreaId, roomId: nextRoomId, name: nextName, isActive: nextActive },
  });
  emitToStaff('table:updated', { type: 'TABLE_UPDATE', tableId });
  return { tableId: parseInt(tableId, 10), name: nextName, isActive: nextActive };
};

const deleteTable = async (tableId, actorUser) => {
  const current = await tableModel.findTableById(tableId);
  if (!current) {
    const err = new Error('Không tìm thấy bàn.');
    err.statusCode = 404;
    throw err;
  }
  const res = await tableModel.deleteTable(tableId);
  if (!res.canHardDelete) {
    await tableModel.updateTable(tableId, {
      areaId: current.AreaID,
      roomId: current.RoomID,
      name: current.Name,
      capacity: current.Capacity || 4,
      qrCode: current.QRCode,
      isActive: 0,
      tableStatus: current.TableStatus || 0,
    });
    return { deleted: false, deactivated: true, message: 'Bàn đã có lịch sử phục vụ nên đã chuyển sang ngừng hoạt động.' };
  }
  emitToStaff('table:updated', { type: 'TABLE_DELETE', tableId });
  return { deleted: true, message: 'Xóa bàn thành công.' };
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
