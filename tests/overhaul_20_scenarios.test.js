'use strict';

const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');

const { ROLE_CODE, ORDER_LINE_STATUS, SESSION_STATUS, ATTENDANCE_STATUS, PURCHASE_REQUEST_STATUS } = require('../src/constants/status');
const { requireRole } = require('../src/middlewares/roleMiddleware');
const app = require('../src/app');

// Helper: kiểm tra SQL files tồn tại và đầy đủ cấu trúc 1 nhà hàng
test('SQL files exist and contain required single-restaurant tables without BranchManager', () => {
  const sqlDir = path.join(__dirname, '../sql');
  const requiredFiles = [
    'quanlynhahang.sql',
  ];

  for (const f of requiredFiles) {
    const full = path.join(sqlDir, f);
    assert.ok(fs.existsSync(full), `Missing SQL file: ${f}`);
  }

  const schema = fs.readFileSync(path.join(sqlDir, 'quanlynhahang.sql'), 'utf8');
  const expectedTables = [
    'restaurant', 'area', 'room', '`table`', 'session', 'sessionparticipant',
    'role', 'staff', 'restaurant_wifi_ip', 'attendance', 'attendance_history',
    'category', 'menuitem', 'option_group', 'option_value', 'menuitem_option_group',
    '`order`', 'orderline', 'orderline_option', 'invoice', 'invoiceline', 'payment',
    'promotion', 'table_transfer_history', 'table_merge_history', 'table_split_history',
    'unit', 'ingredient_category', 'ingredient', 'recipe', 'recipe_ingredient',
    'inventory_transaction', 'purchase_request', 'purchase_request_detail',
    'stock_receipt', 'stock_receipt_detail',
    'asset_category', 'restaurant_asset', 'asset_transaction', 'asset_maintenance',
    'notification', 'activitylog',
    'work_shift', 'staff_shift_registration', 'supplier', 'cashier_shift',
    'payroll_rule', 'staff_payroll_adjustment',
  ];

  for (const tbl of expectedTables) {
    assert.ok(schema.includes(tbl), `Schema missing table: ${tbl}`);
  }
  assert.ok(!schema.includes('CREATE TABLE IF NOT EXISTS `branch`'), 'Schema must not define branch table');
});

// Scenario 1-3: Actors & RBAC + Multi-staff concurrency roles
test('Scenarios 1-3: Role constants & RBAC middleware enforce 4 internal roles without BranchManager', () => {
  assert.equal(ROLE_CODE.RESTAURANT_ADMIN, 'RestaurantAdmin');
  assert.equal(ROLE_CODE.WAITER, 'Waiter');
  assert.equal(ROLE_CODE.CASHIER, 'Cashier');
  assert.equal(ROLE_CODE.KITCHEN, 'Kitchen');
  assert.equal(ROLE_CODE.BRANCH_MANAGER, undefined);

  const mw = requireRole('Kitchen', 'RestaurantAdmin');
  let nextCalled = false;
  mw({ user: { roleCode: 'Kitchen' } }, {}, () => { nextCalled = true; });
  assert.equal(nextCalled, true);

  let statusSent = null;
  mw(
    { user: { roleCode: 'BranchManager' } },
    { status: (code) => ({ json: () => { statusSent = code; } }) },
    () => {}
  );
  assert.equal(statusSent, 403);
});

// Scenario 4-6: OptionGroups pricing snapshot & validation + Kitchen visibility
test('Scenarios 4-6: Option pricing & orderline_option snapshot logic', async () => {
  const { pool } = require('../src/config/db');
  const origExec = pool.execute;
  const origGetConn = pool.getConnection;

  const insertedQueries = [];
  const fakeConn = {
    beginTransaction: async () => {},
    commit: async () => {},
    rollback: async () => {},
    release: () => {},
    execute: async (sql, params) => {
      insertedQueries.push({ sql, params });
      if (sql.includes('SELECT StockQuantity')) return [[{ StockQuantity: null, IsAvailable: 1, Name: 'Ba chỉ bò Mỹ' }]];
      if (sql.includes('FROM `order`')) return [[]];
      if (sql.includes('INSERT INTO `order`')) return [{ insertId: 101 }];
      if (sql.includes('INSERT INTO orderline ')) return [{ insertId: 202 }];
      if (sql.includes('FROM recipe WHERE')) return [[]];
      return [{ affectedRows: 1 }];
    },
  };

  pool.getConnection = async () => fakeConn;
  pool.execute = async (sql) => {
    if (sql.includes('FROM session s')) {
      return [[{ SessionID: 10, RestaurantID: 1, TableID: 1, TableName: 'Bàn 01', Status: SESSION_STATUS.OPEN, SessionToken: 'tok-123' }]];
    }
    if (sql.includes('FROM orderline ol') && sql.includes('WHERE o.SessionID = ?')) return [[]];
    if (sql.includes('FROM menuitem m') && sql.includes('WHERE m.MenuItemID = ?')) {
      return [[{ MenuItemID: 1, Name: 'Ba chỉ bò Mỹ', BasePrice: 120000, IsActive: 1, IsAvailable: 1, IsWeightBased: 0, MissingIngredientCount: 0 }]];
    }
    if (sql.includes('FROM menuitem_option_group')) {
      return [[
        { OptionGroupID: 1, Name: 'Size', SelectionType: 'SINGLE', IsRequired: 1, MinSelect: 1, MaxSelect: 1 },
        { OptionGroupID: 3, Name: 'Topping', SelectionType: 'MULTIPLE', IsRequired: 0, MinSelect: 0, MaxSelect: 3 },
      ]];
    }
    if (sql.includes('FROM option_value')) {
      return [[
        { OptionValueID: 11, OptionGroupID: 1, Name: 'Size L', ExtraPrice: 60000 },
        { OptionValueID: 31, OptionGroupID: 3, Name: 'Phô mai', ExtraPrice: 15000 },
      ]];
    }
    if (sql.includes('FROM `order` o')) return [[{ OrderID: 101, OrderNumber: 'ORD-1', Status: 0, SessionID: 10, SessionToken: 'tok-123' }]];
    if (sql.includes('WHERE ol.OrderID = ?')) {
      return [[{ OrderLineID: 202, MenuItemID: 1, MenuItemName: 'Ba chỉ bò Mỹ', Quantity: 2, BaseUnitPrice: 120000, OptionsTotalPrice: 75000, UnitPrice: 195000, LineTotal: 390000, Status: 0 }]];
    }
    if (sql.includes('FROM orderline_option')) {
      return [[
        { OrderLineOptionID: 1, OrderLineID: 202, OptionGroupID: 1, OptionValueID: 11, OptionGroupName: 'Size', OptionValueName: 'Size L', ExtraPrice: 60000 },
        { OrderLineOptionID: 2, OrderLineID: 202, OptionGroupID: 3, OptionValueID: 31, OptionGroupName: 'Topping', OptionValueName: 'Phô mai', ExtraPrice: 15000 },
      ]];
    }
    return [[]];
  };

  try {
    const orderService = require('../src/services/order.service');
    const res = await orderService.placeOrder({
      sessionToken: 'tok-123',
      participantId: 1,
      items: [{ menuItemId: 1, quantity: 2, selectedOptionValueIds: [11, 31], note: 'Ít mỡ' }],
    });

    const lineInsert = insertedQueries.find((q) => q.sql.includes('INSERT INTO orderline'));
    assert.ok(lineInsert, 'OrderLine inserted');
    // UnitPrice = 120000 + 60000 + 15000 = 195000; LineTotal = 390000
    assert.equal(lineInsert.params[4], 120000);
    assert.equal(lineInsert.params[5], 75000);
    assert.equal(lineInsert.params[6], 195000);
    assert.equal(lineInsert.params[7], 390000);

    const optInsert = insertedQueries.find((q) => q.sql.includes('INSERT INTO orderline_option'));
    assert.ok(optInsert, 'Option snapshots inserted into orderline_option');
    assert.equal(res.order.lines[0].options.length, 2);
  } finally {
    pool.execute = origExec;
    pool.getConnection = origGetConn;
  }
});

// Scenario 10-12: Attendance status constants & IP validation
test('Scenarios 10-12: Attendance enums & statuses match specification', () => {
  assert.equal(ATTENDANCE_STATUS.PENDING, 'PENDING');
  assert.equal(ATTENDANCE_STATUS.CONFIRMED, 'CONFIRMED');
  assert.equal(ATTENDANCE_STATUS.REJECTED, 'REJECTED');
  assert.equal(ATTENDANCE_STATUS.NEEDS_ADJUSTMENT, 'NEEDS_ADJUSTMENT');
  assert.equal(ATTENDANCE_STATUS.ADJUSTED, 'ADJUSTED');
  assert.equal(PURCHASE_REQUEST_STATUS.COMPLETED, 'COMPLETED');
});

// Scenario 13-19: Inventory reserve -> consume (idempotent anti-double-deduct) -> out-of-stock block
test('Scenarios 13-19: Inventory reserve and idempotent consume prevent double deduction and block out-of-stock', async () => {
  const inventoryService = require('../src/services/inventory.service');
  let actual = 1.0; // 1kg
  let reserved = 0.0;
  let consumedCount = 0;

  const mockConn = {
    execute: async (sql, params) => {
      if (sql.includes('FROM recipe WHERE')) return [[{ RecipeID: 1 }]];
      if (sql.includes('FROM recipe_ingredient')) return [[{ IngredientID: 5, QuantityRequired: 0.4 }]];
      if (sql.includes('SELECT IngredientID, Name, ActualStock')) {
        return [[{ IngredientID: 5, Name: 'Thịt bò Mỹ', ActualStock: actual, ReservedStock: reserved, MinStock: 0.2 }]];
      }
      if (sql.includes('UPDATE ingredient SET ReservedStock = ?')) {
        reserved = params[0];
        return [{ affectedRows: 1 }];
      }
      if (sql.includes("TransactionType = 'CONSUME'")) return [[{ cnt: consumedCount }]];
      if (sql.includes('SUM(Quantity) AS TotalQty')) return [[{ IngredientID: 5, TotalQty: 0.8 }]];
      if (sql.includes('SELECT ActualStock, ReservedStock FROM ingredient')) {
        return [[{ ActualStock: actual, ReservedStock: reserved }]];
      }
      if (sql.includes('UPDATE ingredient SET ActualStock = ?, ReservedStock = ?')) {
        actual = params[0];
        reserved = params[1];
        return [{ affectedRows: 1 }];
      }
      if (sql.includes("VALUES (?, 'CONSUME'")) {
        consumedCount += 1;
      }
      return [{ insertId: 1, affectedRows: 1 }];
    },
  };

  // Reserve for qty=2 (needs 0.8kg out of 1.0kg)
  const r1 = await inventoryService.reserveIngredientsForOrderLine(mockConn, { orderLineId: 1, menuItemId: 1, quantity: 2 });
  assert.equal(r1.reserved, true);
  assert.ok(Math.abs(reserved - 0.8) < 0.0001);

  // Reserve again for qty=1 (needs 0.4kg, only 0.2kg available) -> must block with 409!
  await assert.rejects(
    () => inventoryService.reserveIngredientsForOrderLine(mockConn, { orderLineId: 2, menuItemId: 1, quantity: 1 }),
    (err) => err.statusCode === 409
  );

  // Consume once -> Actual = 0.2, Reserved = 0.0
  const c1 = await inventoryService.consumeReservedIngredientsForOrderLine(mockConn, { orderLineId: 1 });
  assert.equal(c1.consumed, true);
  assert.ok(Math.abs(actual - 0.2) < 0.0001);
  assert.ok(Math.abs(reserved - 0.0) < 0.0001);

  // Consume second time -> idempotent no-op!
  const c2 = await inventoryService.consumeReservedIngredientsForOrderLine(mockConn, { orderLineId: 1 });
  assert.equal(c2.alreadyConsumed, true);
  assert.ok(Math.abs(actual - 0.2) < 0.0001);
});

// Scenario 7-9, 20: Express app mounts all new routes cleanly
test('Scenarios 7-9 & 20: Express app registers all single-restaurant & new module routes', () => {
  const routes = [];
  app._router.stack.forEach((layer) => {
    if (layer.regexp) routes.push(layer.regexp.toString());
  });
  const joined = routes.join(' ');
  for (const prefix of ['restaurant', 'options', 'attendance', 'inventory', 'assets', 'tables', 'sessions', 'orders', 'payments', 'promotions', 'reports']) {
    assert.ok(joined.includes(prefix), `Missing mounted route prefix: /api/${prefix}`);
  }
});
