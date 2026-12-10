'use strict';

const { Server } = require('socket.io');
const jwt = require('jsonwebtoken');

let ioInstance = null;

/**
 * Khởi tạo Socket.IO gắn với HTTP server của Express.
 * Hỗ trợ phân phòng theo role (Kitchen, Waiter, Cashier, RestaurantAdmin)
 * và theo sessionToken cho khách hàng tại bàn.
 */
const initSocket = (httpServer) => {
  ioInstance = new Server(httpServer, {
    cors: {
      origin: '*',
      methods: ['GET', 'POST', 'PUT', 'PATCH', 'DELETE'],
    },
  });

  ioInstance.on('connection', (socket) => {
    const { token, sessionToken } = socket.handshake.auth || {};

    if (token && process.env.JWT_SECRET) {
      try {
        const decoded = jwt.verify(token, process.env.JWT_SECRET);
        if (decoded.roleCode) {
          socket.join(`role:${decoded.roleCode}`);
        }
        if (decoded.staffId) {
          socket.join(`staff:${decoded.staffId}`);
        }
        socket.join('staff:all');
      } catch {
        // Token hết hạn hoặc không hợp lệ -> chỉ kết nối ẩn danh
      }
    }

    if (sessionToken) {
      socket.join(`session:${sessionToken}`);
    }

    socket.on('join:session', (st) => {
      if (st) socket.join(`session:${st}`);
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
