'use strict';

const { ROLE_CODE } = require('../constants/status');

/**
 * Factory function tạo middleware kiểm tra quyền RBAC (mô hình 1 nhà hàng: 4 vai trò).
 *
 * Cách dùng trong route:
 *   router.post('/items', authenticate, requireRole('RestaurantAdmin'), controller.addItem);
 *
 * Luôn dùng SAU middleware `authenticate` vì cần req.user.
 *
 * @param {...string} allowedRoles - Danh sách roleCode được phép
 */
const requireRole = (...allowedRoles) => {
  // Validate để tránh lỗi typo khi khai báo route
  allowedRoles.forEach((role) => {
    if (!Object.values(ROLE_CODE).includes(role)) {
      throw new Error(`[RBAC] Role không hợp lệ: "${role}". Kiểm tra lại ROLE_CODE constants.`);
    }
  });

  return (req, res, next) => {
    if (!req.user) {
      // authenticate chưa chạy — lỗi cấu hình route
      return res.status(401).json({ success: false, message: 'Chưa xác thực.' });
    }

    if (!allowedRoles.includes(req.user.roleCode)) {
      return res.status(403).json({
        success: false,
        message: `Bạn không có quyền thực hiện hành động này. Yêu cầu quyền: [${allowedRoles.join(', ')}].`,
      });
    }

    next();
  };
};

module.exports = { requireRole };
