'use strict';

const bcrypt = require('bcryptjs');
const staffModel = require('../models/staff.model');
const activityLogService = require('./activityLog.service');
const { ROLE_CODE, LOG_SEVERITY } = require('../constants/status');

const createStaff = async (data, actorUser) => {
  const { fullName, phone, email, username, password, roleCode } = data;

  if (!fullName || !phone || !username || !password || !roleCode) {
    const err = new Error('fullName, phone, username, password và roleCode là bắt buộc.');
    err.statusCode = 400;
    throw err;
  }

  const restaurantId = actorUser.restaurantId || 1;
  const role = await staffModel.findRoleByCode(roleCode);
  if (!role) {
    const err = new Error(`Vai trò "${roleCode}" không tồn tại hoặc đã bị vô hiệu hóa.`);
    err.statusCode = 400;
    throw err;
  }

  const existing = await staffModel.findByUsernameInRestaurant(username, restaurantId);
  if (existing) {
    const err = new Error(`Tên đăng nhập "${username}" đã tồn tại.`);
    err.statusCode = 409;
    throw err;
  }

  const saltRounds = parseInt(process.env.BCRYPT_SALT_ROUNDS || '12', 10);
  const passwordHash = await bcrypt.hash(password, saltRounds);

  const staffId = await staffModel.createStaff({
    restaurantId,
    roleId: role.RoleID,
    fullName: String(fullName).trim(),
    phone: String(phone).trim(),
    email: email ? String(email).trim() : null,
    username: String(username).trim(),
    passwordHash,
  });

  await activityLogService.logStaffAction(actorUser, {
    entityType: 'Staff',
    entityId: staffId,
    action: 'STAFF_CREATE',
    severity: roleCode === ROLE_CODE.RESTAURANT_ADMIN ? LOG_SEVERITY.CRITICAL : LOG_SEVERITY.WARNING,
    description: `Tạo tài khoản nhân viên "${fullName}" (${username}, vai trò ${role.RoleName}).`,
    newValue: { staffId, username, fullName, phone, email: email || null, roleCode },
  });

  return { staffId, username, fullName, roleCode };
};

const getAllStaff = async (actorUser) => {
  return staffModel.findAllStaff(actorUser.restaurantId || 1);
};

const updateStaff = async (staffId, data, actorUser) => {
  const target = await staffModel.findStaffById(staffId);
  if (!target) {
    const err = new Error('Không tìm thấy nhân viên.');
    err.statusCode = 404;
    throw err;
  }

  const nextRoleCode = data.roleCode || target.RoleCode;
  const role = await staffModel.findRoleByCode(nextRoleCode);
  if (!role) {
    const err = new Error(`Vai trò "${nextRoleCode}" không hợp lệ.`);
    err.statusCode = 400;
    throw err;
  }

  let passwordHash = null;
  if (data.password && String(data.password).trim().length >= 6) {
    const saltRounds = parseInt(process.env.BCRYPT_SALT_ROUNDS || '12', 10);
    passwordHash = await bcrypt.hash(String(data.password).trim(), saltRounds);
  }

  await staffModel.updateStaff(staffId, {
    fullName: data.fullName ? String(data.fullName).trim() : target.FullName,
    phone: data.phone ? String(data.phone).trim() : target.Phone,
    email: data.email !== undefined ? (data.email ? String(data.email).trim() : null) : target.Email,
    roleId: role.RoleID,
    passwordHash,
  });

  await activityLogService.logStaffAction(actorUser, {
    entityType: 'Staff',
    entityId: parseInt(staffId, 10),
    action: 'STAFF_UPDATE',
    severity: LOG_SEVERITY.WARNING,
    description: `Cập nhật thông tin nhân viên "${target.FullName}" (${target.Username}).`,
    oldValue: { fullName: target.FullName, phone: target.Phone, email: target.Email, roleCode: target.RoleCode },
    newValue: { fullName: data.fullName || target.FullName, phone: data.phone || target.Phone, roleCode: nextRoleCode, passwordReset: !!passwordHash },
  });

  return { staffId: parseInt(staffId, 10), fullName: data.fullName || target.FullName, roleCode: nextRoleCode };
};

const toggleStaffStatus = async (staffId, status, actorUser) => {
  const parsedStatus = parseInt(status, 10);
  if (![0, 1].includes(parsedStatus)) {
    const err = new Error('Trạng thái không hợp lệ. Dùng 1 (mở) hoặc 0 (khóa).');
    err.statusCode = 400;
    throw err;
  }

  const target = await staffModel.findStaffById(staffId);
  if (!target) {
    const err = new Error('Không tìm thấy nhân viên.');
    err.statusCode = 404;
    throw err;
  }

  if (parseInt(staffId, 10) === actorUser.staffId && parsedStatus === 0) {
    const err = new Error('Không thể tự khóa tài khoản của chính mình.');
    err.statusCode = 400;
    throw err;
  }

  await staffModel.updateStaffStatus(staffId, parsedStatus);

  await activityLogService.logStaffAction(actorUser, {
    entityType: 'Staff',
    entityId: parseInt(staffId, 10),
    action: 'STAFF_STATUS_CHANGE',
    severity: LOG_SEVERITY.CRITICAL,
    description: `${parsedStatus === 1 ? 'Mở khóa' : 'Khóa'} tài khoản nhân viên "${target.FullName}" (${target.Username}).`,
    oldValue: { status: target.Status },
    newValue: { status: parsedStatus },
  });

  return {
    staffId: parseInt(staffId, 10),
    status: parsedStatus,
    message: parsedStatus === 1 ? 'Mở khóa tài khoản thành công.' : 'Đã khóa tài khoản.',
  };
};

module.exports = { createStaff, getAllStaff, updateStaff, toggleStaffStatus };
