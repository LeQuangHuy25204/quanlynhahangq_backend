'use strict';

const { Server } = require('socket.io');
const jwt = require('jsonwebtoken');
const { pool } = require('../config/db');
const { verifyActiveStaff } = require('../middlewares/authMiddleware');
const { SESSION_STATUS } = require('../constants/status');

let ioInstance = null;

const extractSessionToken = (payload) => {
  if (typeof payload === 'string') return payload.trim();
  if (payload && typeof payload === 'object' && typeof payload.sessionToken === 'string') {
    return payload.sessionToken.trim();
  }
  return '';
};

const extractAuthToken = (payload) => {
  if (typeof payload === 'string') return payload.trim();
  if (payload && typeof payload === 'object' && typeof payload.token === 'string') {
    return payload.token.trim();
  }
  return '';
};

const leaveStaffRooms = (socket) => {
  for (const room of socket.rooms) {
    if (room === 'staff:all' || room.startsWith('role:') || room.startsWith('staff:')) {
      socket.leave(room);
    }
  }
  socket.data.staff = null;
};

const authenticateStaffSocket = async (socket, rawToken) => {
  const token = extractAuthToken(rawToken);
  if (!token || !process.env.JWT_SECRET) {
    return { ok: false, reason: 'MISSING_TOKEN' };
  }
  try {
    const decoded = jwt.verify(token, process.env.JWT_SECRET);
    const liveStaff = await verifyActiveStaff(decoded.staffId);
    if (liveStaff && (liveStaff.__notFound || Number(liveStaff.Status) !== 1)) {
      leaveStaffRooms(socket);
      socket.emit('auth:revoked', { message: 'Tài khoản đã bị khóa.' });
      socket.disconnect(true);
      return { ok: false, reason: 'REVOKED' };
    }
    const effectiveRole = liveStaff?.RoleCode || decoded.roleCode;
    leaveStaffRooms(socket);
    if (effectiveRole) {
      socket.join(`role:${effectiveRole}`);
    }
    if (decoded.staffId) {
      socket.join(`staff:${decoded.staffId}`);
    }
    socket.join('staff:all');
    socket.data.staff = {
      staffId: decoded.staffId,
      roleCode: effectiveRole || null,
    };
    return { ok: true, staffId: decoded.staffId, roleCode: effectiveRole || null };
  } catch {
    return { ok: false, reason: 'INVALID_TOKEN' };
  }
};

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

    if (token) {
      const authRes = await authenticateStaffSocket(socket, token);
      if (authRes.reason === 'REVOKED') {
        return;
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

    const initialSessionToken = extractSessionToken(sessionToken);
    if (initialSessionToken && await canJoinSession(initialSessionToken)) {
      socket.join(`session:${initialSessionToken}`);
    }

    // Cho phép client đăng nhập lại hoặc cập nhật JWT mà không cần tin roleCode phía client gửi lên
    socket.on('auth:staff', async (payload, ack) => {
      const authRes = await authenticateStaffSocket(socket, payload);
      if (typeof ack === 'function') {
        ack(authRes);
      }
    });

    socket.on('join:session', async (payload, ack) => {
      const st = extractSessionToken(payload);
      const allowed = st ? await canJoinSession(st) : false;
      if (allowed) {
        socket.join(`session:${st}`);
      }
      if (typeof ack === 'function') {
        ack({ ok: allowed, sessionToken: allowed ? st : null });
      }
    });

    socket.on('leave:session', (payload) => {
      const st = extractSessionToken(payload);
      if (st) {
        socket.leave(`session:${st}`);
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

const disconnectStaffSockets = (staffId, message = 'Tài khoản đã bị khóa.') => {
  if (!ioInstance || !staffId) return;
  const room = `staff:${staffId}`;
  ioInstance.to(room).emit('auth:revoked', { message });
  ioInstance.in(room).disconnectSockets(true);
};

module.exports = {
  initSocket,
  getIO,
  emitToStaff,
  emitToRole,
  emitToSession,
  disconnectStaffSockets,
};
