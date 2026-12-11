'use strict';

const jwt = require('jsonwebtoken');
const { pool } = require('../config/db');
const { setContextUser } = require('../utils/requestContext');

let customStaffVerifier = null;
const setStaffStatusVerifier = (fn) => {
  customStaffVerifier = typeof fn === 'function' ? fn : null;
};

/**
 * Truy vấn trạng thái & RoleCode mới nhất của nhân viên từ DB.
 * Đảm bảo khóa tài khoản (Status = 0) hoặc đổi vai trò có hiệu lực tức thì.
 */
const verifyActiveStaff = async (staffId) => {
  if (customStaffVerifier) {
    return await customStaffVerifier(staffId);
  }
  if (process.env.NODE_ENV === 'test' && process.env.USE_REAL_DB !== 'true') {
    return null;
  }
  const [rows] = await pool.execute(
    `SELECT s.StaffID, s.Status, s.RestaurantID, s.FullName, s.Username, r.RoleCode
     FROM staff s
     INNER JOIN role r ON s.RoleID = r.RoleID
     WHERE s.StaffID = ?
     LIMIT 1`,
    [staffId]
  );
  return rows[0] || { __notFound: true };
};

const authenticate = async (req, res, next) => {
  try {
    const authHeader = req.headers['authorization'];

    if (!authHeader || !authHeader.startsWith('Bearer ')) {
      return res.status(401).json({
        success: false,
        message: 'Không tìm thấy token xác thực. Vui lòng đăng nhập.',
      });
    }

    const token = authHeader.split(' ')[1];

    if (!token) {
      return res.status(401).json({
        success: false,
        message: 'Token không hợp lệ.',
      });
    }

    const secret = process.env.JWT_SECRET;
    if (!secret) {
      console.error('[AUTH] JWT_SECRET chưa được cấu hình!');
      return res.status(500).json({ success: false, message: 'Lỗi cấu hình server.' });
    }

    const decoded = jwt.verify(token, secret);
    const liveStaff = await verifyActiveStaff(decoded.staffId);
    if (liveStaff) {
      if (liveStaff.__notFound || Number(liveStaff.Status) !== 1) {
        return res.status(401).json({
          success: false,
          message: 'Tài khoản nhân viên đã bị khóa hoặc không còn hoạt động.',
        });
      }
      req.user = {
        staffId:      liveStaff.StaffID ?? decoded.staffId,
        restaurantId: liveStaff.RestaurantID ?? decoded.restaurantId,
        roleCode:     liveStaff.RoleCode || decoded.roleCode,
        fullName:     liveStaff.FullName ?? decoded.fullName ?? null,
        username:     liveStaff.Username ?? decoded.username ?? null,
      };
    } else {
      req.user = {
        staffId:      decoded.staffId,
        restaurantId: decoded.restaurantId,
        roleCode:     decoded.roleCode,
        fullName:     decoded.fullName ?? null,
        username:     decoded.username ?? null,
      };
    }
    setContextUser(req.user);

    next();
  } catch (err) {
    if (err.name === 'TokenExpiredError') {
      return res.status(401).json({ success: false, message: 'Token đã hết hạn. Vui lòng đăng nhập lại.' });
    }
    if (err.name === 'JsonWebTokenError') {
      return res.status(401).json({ success: false, message: 'Token không hợp lệ.' });
    }
    next(err);
  }
};

module.exports = { authenticate, verifyActiveStaff, setStaffStatusVerifier };
