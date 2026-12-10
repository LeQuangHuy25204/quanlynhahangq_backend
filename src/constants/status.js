'use strict';

/**
 * Enum trạng thái toàn hệ thống — mô hình 1 nhà hàng (BBQ HUY BẢO).
 */

// Session.Status
const SESSION_STATUS = Object.freeze({
  WAITING_OPEN: 0, // CHỜ MỞ BÀN — vừa quét QR
  OPEN:         1, // ĐANG PHỤC VỤ
  CLOSED:       2, // ĐÃ ĐÓNG / ĐÃ THANH TOÁN / ĐÃ GỘP
});

// Table.TableStatus
const TABLE_STATUS = Object.freeze({
  AVAILABLE:   0, // Trống
  OCCUPIED:    1, // Đang phục vụ
  MAINTENANCE: 2, // Bảo trì / Khóa
});

// Order.Status
const ORDER_STATUS = Object.freeze({
  PENDING:         0, // CHỜ XÁC NHẬN
  CONFIRMED:       1, // ĐÃ XÁC NHẬN
  CANCELLED:       2, // ĐÃ HỦY
  WAITING_PAYMENT: 3, // CHỜ THANH TOÁN
});

// OrderLine.Status
const ORDER_LINE_STATUS = Object.freeze({
  WAITING_CONFIRM: 0, // CHỜ XÁC NHẬN
  WAITING_WEIGH:   1, // Món cân — CHỜ CÂN
  CONFIRMED:       2, // ĐÃ TIẾP NHẬN / ĐÃ XÁC NHẬN
  CANCELLED:       3, // ĐÃ HỦY
  COOKING:         4, // ĐANG CHẾ BIẾN
  READY:           5, // HOÀN THÀNH (Sẵn sàng phục vụ)
  SERVED:          6, // ĐÃ PHỤC VỤ
});

// Payment.Status
const PAYMENT_STATUS = Object.freeze({
  PENDING:  0,
  PAID:     1,
  FAILED:   2,
  REFUNDED: 3,
});

// Payment.PaymentMethod
const PAYMENT_METHOD = Object.freeze({
  CASH:          'CASH',
  BANK_TRANSFER: 'BANK_TRANSFER',
  CARD:          'CARD',
  VNPAY:         'VNPAY',
});

// PaymentTransaction.Status
const VNPAY_TX_STATUS = Object.freeze({
  PENDING:            'PENDING',
  SUCCESS:            'SUCCESS',
  FAILED:             'FAILED',
  CANCELLED:          'CANCELLED',
  DUPLICATE_CONFLICT: 'DUPLICATE_CONFLICT',
});

// Staff.Status
const STAFF_STATUS = Object.freeze({
  INACTIVE: 0,
  ACTIVE:   1,
});

// RoleCode — 4 vai trò nhân sự nội bộ (đã bỏ BranchManager, bổ sung Kitchen)
const ROLE_CODE = Object.freeze({
  WAITER:           'Waiter',
  CASHIER:          'Cashier',
  KITCHEN:          'Kitchen',
  RESTAURANT_ADMIN: 'RestaurantAdmin',
});

// ActorType trong ActivityLog
const ACTOR_TYPE = Object.freeze({
  RESTAURANT_ADMIN: 'RestaurantAdmin',
  CASHIER:          'Cashier',
  WAITER:           'Waiter',
  KITCHEN:          'Kitchen',
  GUEST:            'Guest',
  SYSTEM:           'System',
});

// Mức độ log (Severity) trong ActivityLog
const LOG_SEVERITY = Object.freeze({
  INFO:     'INFO',
  WARNING:  'WARNING',
  CRITICAL: 'CRITICAL',
});

// Trạng thái chấm công
const ATTENDANCE_STATUS = Object.freeze({
  PENDING:          'PENDING',
  CONFIRMED:        'CONFIRMED',
  REJECTED:         'REJECTED',
  NEEDS_ADJUSTMENT: 'NEEDS_ADJUSTMENT',
  ADJUSTED:         'ADJUSTED',
});

// Trạng thái yêu cầu nhập kho từ Bếp
const PURCHASE_REQUEST_STATUS = Object.freeze({
  PENDING:   'PENDING',
  APPROVED:  'APPROVED',
  REJECTED:  'REJECTED',
  IMPORTING: 'IMPORTING',
  COMPLETED: 'COMPLETED',
});

module.exports = {
  SESSION_STATUS,
  TABLE_STATUS,
  ORDER_STATUS,
  ORDER_LINE_STATUS,
  PAYMENT_STATUS,
  PAYMENT_METHOD,
  VNPAY_TX_STATUS,
  STAFF_STATUS,
  ROLE_CODE,
  ACTOR_TYPE,
  LOG_SEVERITY,
  ATTENDANCE_STATUS,
  PURCHASE_REQUEST_STATUS,
};
