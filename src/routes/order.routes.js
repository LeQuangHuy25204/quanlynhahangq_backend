'use strict';

const express = require('express');
const router  = express.Router();
const orderController = require('../controllers/order.controller');

const { authenticate } = require('../middlewares/authMiddleware');
const { requireRole }  = require('../middlewares/roleMiddleware');

/**
 * @route   POST /api/orders
 * @desc    Gửi đơn đặt món — áp dụng snapshot giá BR-07
 * @access  Public (khách có sessionToken, chưa cần đăng nhập)
 * @body    {
 *            sessionToken: string,
 *            participantId: number,
 *            branchId: number,
 *            items: [{ menuItemId: number, quantity: number, note?: string }]
 *          }
 */
router.post('/', orderController.placeOrder);

/**
 * @route   POST /api/orders/staff-add
 * @desc    Nhân viên thêm món mới vào bàn đang phục vụ
 * @access  Protected (Waiter, BranchManager, RestaurantAdmin)
 * @body    { sessionId, items: [{ menuItemId, quantity, note? }] }
 */
router.post(
  '/staff-add',
  authenticate,
  requireRole('Waiter', 'Cashier', 'RestaurantAdmin'),
  orderController.staffAddItems
);


/**
 * @route   GET /api/orders
 * @desc    Lấy tất cả các order và món ăn cho Bếp/Phục vụ/Thu ngân
 * @access  Protected
 */
router.get(
  '/',
  authenticate,
  requireRole('Waiter', 'Cashier', 'Kitchen', 'RestaurantAdmin'),
  orderController.getOrders
);

/**
 * @route   GET /api/orders/tracking/:sessionToken
 * @desc    Khách hàng theo dõi đơn hàng của phiên
 * @access  Public
 */
router.get('/tracking/:sessionToken', orderController.trackOrderByToken);

/**
 * @route   PUT /api/orders/lines/:orderLineId/weight
 * @desc    Phục vụ cân món và chuyển sang bếp (FR-SRV-05)
 * @access  Protected (Waiter, Cashier, BranchManager, RestaurantAdmin)
 * @body    { quantity: number }
 */
router.put(
  '/lines/:orderLineId/weight',
  authenticate,
  requireRole('Waiter', 'Cashier', 'Kitchen', 'RestaurantAdmin'),
  orderController.updateOrderLineWeight
);

/**
 * @route   PUT /api/orders/lines/:orderLineId/status
 * @desc    Cập nhật trạng thái món ăn (Chờ xác nhận -> Đã tiếp nhận -> Đang chế biến -> Hoàn thành -> Đã phục vụ)
 * @access  Protected (Waiter, Cashier, Kitchen, RestaurantAdmin)
 * @body    { status: number }
 */
router.put(
  '/lines/:orderLineId/status',
  authenticate,
  requireRole('Waiter', 'Cashier', 'Kitchen', 'RestaurantAdmin'),
  orderController.updateOrderLineStatus
);

/**
 * @route   POST /api/orders/:orderId/request-payment
 * @desc    Khách hàng (App) yêu cầu thanh toán
 * @access  Public (cần sessionToken)
 * @body    { sessionToken: string }
 */
router.post('/:orderId/request-payment', orderController.requestPayment);

/**
 * @route   POST /api/orders/:orderId/staff-request-payment
 * @desc    Nhân viên yêu cầu thanh toán (không cần sessionToken của khách)
 * @access  Protected
 */
router.post('/:orderId/staff-request-payment', authenticate, requireRole('Waiter', 'RestaurantAdmin', 'Cashier'), orderController.staffRequestPayment);

/**
 * @route   POST /api/orders/lines/:orderLineId/request-cancel
 * @desc    Khách hàng gửi yêu cầu hủy món từ màn hình Món đã gọi (chỉ trước khi Đang chế biến)
 * @access  Public (cần sessionToken)
 * @body    { sessionToken: string, cancelReason?: string }
 */
router.post('/lines/:orderLineId/request-cancel', orderController.customerRequestCancelLine);

/**
 * @route   POST /api/orders/lines/:orderLineId/staff-request-cancel
 * @desc    Nhân viên / Thu ngân gửi yêu cầu lên Quản lý chi nhánh / Quản lý nhà hàng để duyệt hủy món đang chế biến trở về sau
 * @access  Protected (Waiter, Cashier, BranchManager, RestaurantAdmin)
 * @body    { cancelReason: string }
 */
router.post(
  '/lines/:orderLineId/staff-request-cancel',
  authenticate,
  requireRole('Waiter', 'Cashier', 'Kitchen', 'RestaurantAdmin'),
  orderController.staffRequestManagerCancelLine
);

/**
 * @route   PATCH /api/orders/lines/:orderLineId/reject-cancel
 * @desc    Nhân viên từ chối yêu cầu hủy món của khách
 * @access  Protected (Waiter, Cashier, RestaurantAdmin)
 */
router.patch(
  '/lines/:orderLineId/reject-cancel',
  authenticate,
  requireRole('Waiter', 'Cashier', 'RestaurantAdmin'),
  orderController.rejectCancelRequestLine
);

/**
 * @route   PATCH /api/orders/lines/:orderLineId/cancel
 * @desc    Phục vụ / Thu ngân / Bếp / Quản lý hủy món ăn
 * @access  Protected (Waiter, Cashier, Kitchen, RestaurantAdmin)
 * @body    { cancelReason?: string }
 */
router.patch(
  '/lines/:orderLineId/cancel',
  authenticate,
  requireRole('Waiter', 'Cashier', 'Kitchen', 'RestaurantAdmin'),
  orderController.cancelOrderLine
);

/**
 * @route   GET /api/orders/session/:sessionId
 * @desc    Lấy danh sách món ăn đã gọi của một phiên
 * @access  Protected (Waiter, Cashier, Kitchen, RestaurantAdmin)
 */
router.get(
  '/session/:sessionId',
  authenticate,
  requireRole('Waiter', 'Cashier', 'Kitchen', 'RestaurantAdmin'),
  orderController.getOrderLinesBySession
);

module.exports = router;
