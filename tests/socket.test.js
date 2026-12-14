'use strict';

const { describe, it, before, after } = require('node:test');
const assert = require('node:assert/strict');
const http = require('node:http');
const jwt = require('jsonwebtoken');

process.env.NODE_ENV = 'test';
process.env.USE_REAL_DB = 'false';
process.env.JWT_SECRET = process.env.JWT_SECRET || 'test_jwt_secret_for_socket_suite';

const {
  initSocket,
  emitToStaff,
  emitToRole,
  emitToSession,
  disconnectStaffSockets,
} = require('../src/utils/socket');
const { pool } = require('../src/config/db');
const inventoryService = require('../src/services/inventory.service');

const httpRequest = (port, method, path, body = null) =>
  new Promise((resolve, reject) => {
    const req = http.request(
      {
        hostname: '127.0.0.1',
        port,
        path,
        method,
        agent: false,
        headers: body
          ? {
              'Content-Type': 'text/plain;charset=UTF-8',
              'Content-Length': Buffer.byteLength(body),
            }
          : {},
      },
      (res) => {
        let data = '';
        res.on('data', (chunk) => {
          data += chunk;
        });
        res.on('end', () => resolve({ status: res.statusCode, body: data }));
      }
    );
    req.on('error', reject);
    if (body) req.write(body);
    req.end();
  });

/**
 * Lightweight Engine.IO v4 + Socket.IO v4 polling test client (zero external deps).
 */
class TestSocketClient {
  constructor(port) {
    this.port = port;
    this.sid = null;
    this.events = [];
  }

  _parsePackets(raw) {
    if (!raw) return [];
    const parts = raw.split('\x1e');
    const parsed = [];
    for (const part of parts) {
      if (part.startsWith('42')) {
        try {
          const [event, payload] = JSON.parse(part.slice(2));
          parsed.push({ type: 'event', event, payload });
          this.events.push({ event, payload });
        } catch {
          // ignore non-JSON frame
        }
      } else if (part.startsWith('41')) {
        parsed.push({ type: 'disconnect' });
      } else if (part.startsWith('40')) {
        parsed.push({ type: 'connect' });
      }
    }
    return parsed;
  }

  async connect(auth = {}) {
    const openRes = await httpRequest(this.port, 'GET', '/socket.io/?EIO=4&transport=polling');
    assert.equal(openRes.status, 200);
    assert.ok(openRes.body.startsWith('0'), `Expected Engine.IO open packet, got: ${openRes.body}`);
    const openData = JSON.parse(openRes.body.slice(1));
    this.sid = openData.sid;

    const connectFrame = `40${JSON.stringify(auth)}`;
    const postRes = await httpRequest(
      this.port,
      'POST',
      `/socket.io/?EIO=4&transport=polling&sid=${encodeURIComponent(this.sid)}`,
      connectFrame
    );
    assert.equal(postRes.status, 200);

    // Pull Socket.IO namespace connect ack
    const pollRes = await httpRequest(
      this.port,
      'GET',
      `/socket.io/?EIO=4&transport=polling&sid=${encodeURIComponent(this.sid)}`
    );
    this._parsePackets(pollRes.body);
    // Allow async connection handler (JWT/session join) to settle
    await new Promise((r) => setTimeout(r, 40));
  }

  async emit(event, payload) {
    const frame = payload === undefined ? `42${JSON.stringify([event])}` : `42${JSON.stringify([event, payload])}`;
    const res = await httpRequest(
      this.port,
      'POST',
      `/socket.io/?EIO=4&transport=polling&sid=${encodeURIComponent(this.sid)}`,
      frame
    );
    assert.equal(res.status, 200);
    await new Promise((r) => setTimeout(r, 40));
  }

  async pollOnce(timeoutMs = 250) {
    const pollPromise = httpRequest(
      this.port,
      'GET',
      `/socket.io/?EIO=4&transport=polling&sid=${encodeURIComponent(this.sid)}`
    );
    const timerPromise = new Promise((resolve) => setTimeout(() => resolve(null), timeoutMs));
    const res = await Promise.race([pollPromise, timerPromise]);
    if (!res) return [];
    return this._parsePackets(res.body);
  }

  async close() {
    if (!this.sid) return;
    try {
      await httpRequest(
        this.port,
        'POST',
        `/socket.io/?EIO=4&transport=polling&sid=${encodeURIComponent(this.sid)}`,
        '1'
      );
    } catch {
      // already closed
    }
  }
}

describe('Socket.IO Realtime Auth, Room Isolation & Revocation Tests', () => {
  let server;
  let io;
  let port;

  before(async () => {
    server = http.createServer();
    io = initSocket(server, ['http://localhost:5173']);
    await new Promise((resolve) => {
      server.listen(0, '127.0.0.1', () => {
        port = server.address().port;
        resolve();
      });
    });
  });

  after(async () => {
    io.disconnectSockets(true);
    for (const c of Object.values(io.engine?.clients || {})) {
      c.close(true);
    }
    io.engine?.close();
    await new Promise((resolve) => io.close(() => resolve()));
    if (server.listening) {
      server.closeAllConnections?.();
      await new Promise((resolve) => server.close(() => resolve()));
    }
  });

  it('1. Nhân viên kết nối bằng JWT handshake được tự động vào đúng phòng role:* và staff:all (cách ly role)', async () => {
    const waiterToken = jwt.sign(
      { staffId: 101, roleCode: 'Waiter', restaurantId: 1 },
      process.env.JWT_SECRET,
      { expiresIn: '1h' }
    );
    const kitchenToken = jwt.sign(
      { staffId: 102, roleCode: 'Kitchen', restaurantId: 1 },
      process.env.JWT_SECRET,
      { expiresIn: '1h' }
    );

    const waiter = new TestSocketClient(port);
    const kitchen = new TestSocketClient(port);
    await waiter.connect({ token: waiterToken });
    await kitchen.connect({ token: kitchenToken });

    emitToStaff('order:created', { tableName: 'Bàn T1-01' });
    emitToRole('Waiter', 'orderline:ready', { menuItemName: 'Ba chỉ bò Mỹ', tableName: 'Bàn T1-01' });
    emitToRole('Kitchen', 'purchase_request:updated', { requestId: 9, status: 'APPROVED' });

    await waiter.pollOnce();
    await kitchen.pollOnce();

    assert.ok(waiter.events.some((e) => e.event === 'order:created' && e.payload.tableName === 'Bàn T1-01'));
    assert.ok(waiter.events.some((e) => e.event === 'orderline:ready' && e.payload.menuItemName === 'Ba chỉ bò Mỹ'));
    assert.equal(waiter.events.some((e) => e.event === 'purchase_request:updated'), false);

    assert.ok(kitchen.events.some((e) => e.event === 'order:created'));
    assert.ok(kitchen.events.some((e) => e.event === 'purchase_request:updated' && e.payload.requestId === 9));
    assert.equal(kitchen.events.some((e) => e.event === 'orderline:ready'), false);

    await waiter.close();
    await kitchen.close();
  });

  it('2. Client ẩn danh gửi join:staff giả mạo bị từ chối; chỉ auth:staff với JWT hợp lệ mới vào được phòng nhân viên', async () => {
    const client = new TestSocketClient(port);
    await client.connect({});

    // Thử giả mạo role bằng sự kiện cũ join:staff
    await client.emit('join:staff', { roleCode: 'RestaurantAdmin' });
    emitToStaff('table:updated', { type: 'SECRET_STAFF_EVENT' });
    emitToRole('RestaurantAdmin', 'inventory:low_stock', { name: 'Bò Wagyu' });
    io.emit('test:barrier', { stage: 'beforeAuth' });

    await client.pollOnce();
    assert.equal(client.events.some((e) => e.event === 'table:updated'), false);
    assert.equal(client.events.some((e) => e.event === 'inventory:low_stock'), false);

    // Đăng nhập muộn hợp lệ qua auth:staff với JWT
    const adminToken = jwt.sign(
      { staffId: 1, roleCode: 'RestaurantAdmin', restaurantId: 1 },
      process.env.JWT_SECRET,
      { expiresIn: '1h' }
    );
    await client.emit('auth:staff', { token: adminToken });

    emitToRole('RestaurantAdmin', 'purchase_request:created', { requestCode: 'YC-999' });
    await client.pollOnce();
    assert.ok(client.events.some((e) => e.event === 'purchase_request:created' && e.payload.requestCode === 'YC-999'));

    await client.close();
  });

  it('3. Khách hàng join:session hỗ trợ cả String lẫn Object { sessionToken }, cách ly theo từng bàn và rời phòng được', async () => {
    const guestA = new TestSocketClient(port);
    const guestB = new TestSocketClient(port);
    await guestA.connect({});
    await guestB.connect({});

    await guestA.emit('join:session', 'session-token-table-A');
    await guestB.emit('join:session', { sessionToken: 'session-token-table-B' });

    emitToSession('session-token-table-A', 'orderline:updated', { orderLineId: 11, status: 4 });
    emitToSession('session-token-table-B', 'payment:completed', { txnRef: 'BBQ77', provider: 'SEPAY' });

    await guestA.pollOnce();
    await guestB.pollOnce();

    assert.ok(guestA.events.some((e) => e.event === 'orderline:updated' && e.payload.orderLineId === 11));
    assert.equal(guestA.events.some((e) => e.event === 'payment:completed'), false);

    assert.ok(guestB.events.some((e) => e.event === 'payment:completed' && e.payload.txnRef === 'BBQ77'));
    assert.equal(guestB.events.some((e) => e.event === 'orderline:updated'), false);

    // Rời phòng và đảm bảo không nhận sự kiện nữa
    await guestA.emit('leave:session', 'session-token-table-A');
    emitToSession('session-token-table-A', 'session:updated', { status: 2 });
    io.emit('test:barrier', { stage: 'afterLeave' });
    await guestA.pollOnce();
    assert.equal(guestA.events.some((e) => e.event === 'session:updated'), false);

    await guestA.close();
    await guestB.close();
  });

  it('4. Khi khóa tài khoản nhân viên, disconnectStaffSockets gửi auth:revoked và ngắt kết nối tức thì', async () => {
    const cashierToken = jwt.sign(
      { staffId: 205, roleCode: 'Cashier', restaurantId: 1 },
      process.env.JWT_SECRET,
      { expiresIn: '1h' }
    );
    const cashier = new TestSocketClient(port);
    await cashier.connect({ token: cashierToken });

    disconnectStaffSockets(205, 'Tài khoản đã bị khóa.');
    const frames = await cashier.pollOnce();

    assert.ok(cashier.events.some((e) => e.event === 'auth:revoked' && e.payload.message === 'Tài khoản đã bị khóa.'));
    assert.ok(frames.some((f) => f.type === 'disconnect'));
  });

  it('5. Post-commit emit: không phát inventory:low_stock / menu:updated giả khi transaction rollback, và không phát trùng menu:updated sau commit', async () => {
    const adminToken = jwt.sign(
      { staffId: 1, roleCode: 'RestaurantAdmin', restaurantId: 1 },
      process.env.JWT_SECRET,
      { expiresIn: '1h' }
    );
    const admin = new TestSocketClient(port);
    await admin.connect({ token: adminToken });

    // Mô phỏng món cần 2 nguyên liệu: NL#1 chạm ngưỡng MinStock, NL#2 thiếu hàng -> throw 409 (rollback)
    const rollbackConn = {
      execute: async (sql, params) => {
        if (sql.includes('FROM recipe_ingredient WHERE MenuItemID')) {
          return [[
            { IngredientID: 1, QuantityRequired: 10 },
            { IngredientID: 2, QuantityRequired: 50 },
          ]];
        }
        if (sql.includes('FROM ingredient WHERE IngredientID = ? FOR UPDATE')) {
          if (params[0] === 1) {
            return [[{ IngredientID: 1, Name: 'Thịt bò', ActualStock: 12, ReservedStock: 0, MinStock: 5 }]];
          }
          return [[{ IngredientID: 2, Name: 'Sốt tiêu', ActualStock: 10, ReservedStock: 0, MinStock: 5 }]];
        }
        if (sql.includes('SELECT DISTINCT ri.MenuItemID')) {
          return [[{ MenuItemID: 10 }]];
        }
        return [{ affectedRows: 1 }];
      },
    };

    const origPoolExec = pool.execute;
    pool.execute = async (sql) => {
      if (sql.includes('INFORMATION_SCHEMA.COLUMNS')) {
        return [[
          { COLUMN_NAME: 'CategoryName' },
          { COLUMN_NAME: 'UnitCode' },
          { COLUMN_NAME: 'UnitName' },
        ]];
      }
      return [[]];
    };
    try {
      await assert.rejects(
        () => inventoryService.reserveIngredientsForOrderLine(rollbackConn, {
          orderLineId: 501, menuItemId: 10, quantity: 1, optionValueIds: [], staffId: 1,
        }),
        (err) => err.statusCode === 409
      );
    } finally {
      pool.execute = origPoolExec;
    }

    io.emit('test:barrier', { stage: 'afterRollback' });
    await admin.pollOnce();
    assert.equal(admin.events.some((e) => e.event === 'inventory:low_stock'), false);
    assert.equal(admin.events.some((e) => e.event === 'menu:updated'), false);

    // Sau commit: flushInventoryEvents phát low_stock 1 lần và khử trùng lặp menu:updated (cùng menuItemId chỉ phát 1 lần)
    inventoryService.flushInventoryEvents([
      { target: 'role', role: 'RestaurantAdmin', event: 'inventory:low_stock', payload: { ingredientId: 1, name: 'Thịt bò', available: 2 } },
      { target: 'all', event: 'menu:updated', payload: { menuItemId: 10, isAvailable: false, reason: 'OUT_OF_INGREDIENT' } },
      { target: 'all', event: 'menu:updated', payload: { menuItemId: 10, isAvailable: false, reason: 'OUT_OF_INGREDIENT' } },
    ]);
    await admin.pollOnce();

    const lowStockEvents = admin.events.filter((e) => e.event === 'inventory:low_stock');
    const menuUpdatedEvents = admin.events.filter((e) => e.event === 'menu:updated' && e.payload.menuItemId === 10);
    assert.equal(lowStockEvents.length, 1);
    assert.equal(menuUpdatedEvents.length, 1);

    await admin.close();
  });
});
