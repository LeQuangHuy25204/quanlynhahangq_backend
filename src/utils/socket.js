'use strict';

const { Server } = require('socket.io');
const jwt = require('jsonwebtoken');
const { pool } = require('../config/db');
const { verifyActiveStaff } = require('../middlewares/authMiddleware');
const { SESSION_STATUS } = require('../constants/status');

let ioInstance = null;

/**
 * Khởi tạo Socket.IO gắn với HTTP server của Express.
 * Hỗ trợ phân phòng theo role (Kitchen, Waiter, Cashier, RestaurantAdmin)
 * và theo sessionToken cho khách hàng tại bàn.
 */
const initSocket = (httpServer, allowedOrigins = null) => {
  ioInstance = new Server(httpServer, {
    cors: {
      origin: Array.isArray(allowedOrigins) && allowedOrigins.length > 0 ? allowedOrigins : '*',
      methods: ['GET', 'POST', 'PUT', 'PATCH', 'DELETE'],
    },
  });

  ioInstance.on('connection', async (socket) => {
    const { token, sessionToken } = socket.handshake.auth || {};

    if (token && process.env.JWT_SECRET) {
      try {
        const decoded = jwt.verify(token, process.env.JWT_SECRET);
        const liveStaff = await verifyActiveStaff(decoded.staffId);
        if (liveStaff && (liveStaff.__notFound || Number(liveStaff.Status) !== 1)) {
          socket.emit('auth:revoked', { message: 'Tài khoản đã bị khóa.' });
          socket.disconnect(true);
          return;
        }
        const effectiveRole = liveStaff?.RoleCode || decoded.roleCode;
        if (effectiveRole) {
          socket.join(`role:${effectiveRole}`);
        }
        if (decoded.staffId) {
          socket.join(`staff:${decoded.staffId}`);
        }
        socket.join('staff:all');
      } catch {
        // Token hết hạn hoặc không hợp lệ -> chỉ kết nối ẩn danh
      }
    }

    const canJoinSession = async (st) => {
      if (!st || typeof st !== 'string') return false;
      if (process.env.NODE_ENV === 'test' && process.env.USE_REAL_DB !== 'true') {
        return true;
      }
      try {
        const [rows] = await pool.execute(
          `SELECT SessionID, Status FROM \`session\` WHERE SessionToken = ? LIMIT 1`,
          [st]
        );
        return Boolean(rows[0] && Number(rows[0].Status) !== SESSION_STATUS.CLOSED);
      } catch {
        return false;
      }
    };

    if (sessionToken && await canJoinSession(sessionToken)) {
      socket.join(`session:${sessionToken}`);
    }

    socket.on('join:session', async (st) => {
      if (await canJoinSession(st)) {
        socket.join(`session:${st}`);
      }
    });
  });

  return ioInstance;
};

const getIO = () => ioInstance;

const emitToStaff = (event, payload) => {
  if (!ioInstance) return;
  ioInstance.to('staff:all').emit(event, payload);
};

const emitToRole = (roleCode, event, payload) => {
  if (!ioInstance) return;
  ioInstance.to(`role:${roleCode}`).emit(event, payload);
};

const emitToSession = (sessionToken, event, payload) => {
  if (!ioInstance || !sessionToken) return;
  ioInstance.to(`session:${sessionToken}`).emit(event, payload);
};

module.exports = {
  initSocket,
  getIO,
  emitToStaff,
  emitToRole,
  emitToSession,
};
