'use strict';

const bcrypt = require('bcryptjs');
const staffModel = require('../models/staff.model');
const activityLogService = require('./activityLog.service');
const { disconnectStaffSockets } = require('../utils/socket');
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

  if (parsedStatus === 0) {
    disconnectStaffSockets(
      parseInt(staffId, 10),
      'Tài khoản của bạn đã bị khóa bởi quản trị viên.'
    );
  }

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

const getMyProfile = async (actorUser) => {
  const me = await staffModel.findStaffById(actorUser.staffId);
  if (!me) {
    const err = new Error('Không tìm thấy hồ sơ nhân viên.');
    err.statusCode = 404;
    throw err;
  }
  return {
    staffId: me.StaffID,
    fullName: me.FullName,
    username: me.Username,
    phone: me.Phone,
    email: me.Email || '',
    roleCode: me.RoleCode,
    roleName: me.RoleName,
    status: me.Status,
    createdAt: me.CreatedAt,
  };
};

const updateMyProfile = async (data, actorUser) => {
  const me = await staffModel.findStaffById(actorUser.staffId);
  if (!me) {
    const err = new Error('Không tìm thấy hồ sơ nhân viên.');
    err.statusCode = 404;
    throw err;
  }

  let passwordHash = null;
  if (data.newPassword && String(data.newPassword).trim().length > 0) {
    if (String(data.newPassword).trim().length < 6) {
      throw Object.assign(new Error('Mật khẩu mới phải có ít nhất 6 ký tự.'), { statusCode: 400 });
    }
    if (!data.currentPassword) {
      throw Object.assign(new Error('Vui lòng nhập mật khẩu hiện tại để đổi mật khẩu mới.'), { statusCode: 400 });
    }
    const ok = await bcrypt.compare(String(data.currentPassword), me.PasswordHash);
    if (!ok) {
      throw Object.assign(new Error('Mật khẩu hiện tại không chính xác.'), { statusCode: 400 });
    }
    const saltRounds = parseInt(process.env.BCRYPT_SALT_ROUNDS || '12', 10);
    passwordHash = await bcrypt.hash(String(data.newPassword).trim(), saltRounds);
  }

  const nextFullName = data.fullName ? String(data.fullName).trim() : me.FullName;
  const nextPhone = data.phone ? String(data.phone).trim() : me.Phone;
  const nextEmail = data.email !== undefined ? (data.email ? String(data.email).trim() : null) : me.Email;

  await staffModel.updateStaff(actorUser.staffId, {
    fullName: nextFullName,
    phone: nextPhone,
    email: nextEmail,
    roleId: me.RoleID, // Tự sửa hồ sơ không được phép đổi vai trò
    passwordHash,
  });

  await activityLogService.logStaffAction(actorUser, {
    entityType: 'Staff',
    entityId: actorUser.staffId,
    action: 'STAFF_SELF_PROFILE_UPDATE',
    severity: LOG_SEVERITY.INFO,
    description: `${me.FullName} tự cập nhật hồ sơ cá nhân.`,
    oldValue: { fullName: me.FullName, phone: me.Phone, email: me.Email },
    newValue: { fullName: nextFullName, phone: nextPhone, email: nextEmail, passwordChanged: !!passwordHash },
  });

  return getMyProfile(actorUser);
};

module.exports = { createStaff, getAllStaff, updateStaff, toggleStaffStatus, getMyProfile, updateMyProfile };
