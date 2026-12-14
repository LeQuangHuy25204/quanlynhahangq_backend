'use strict';

const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const jwt = require('jsonwebtoken');
const bcrypt = require('bcryptjs');

process.env.NODE_ENV = 'test';
process.env.JWT_SECRET = process.env.JWT_SECRET || 'kltn-test-secret-2026';

const app = require('../src/app');
const { pool } = require('../src/config/db');
const {
  ROLE_CODE,
  ORDER_LINE_STATUS,
  SESSION_STATUS,
  ATTENDANCE_STATUS,
} = require('../src/constants/status');
const { requireRole } = require('../src/middlewares/roleMiddleware');
const orderService = require('../src/services/order.service');
const inventoryService = require('../src/services/inventory.service');

const signToken = (payload) => jwt.sign(payload, process.env.JWT_SECRET, { expiresIn: '1h' });

const ADMIN_TOKEN = signToken({ staffId: 1, restaurantId: 1, roleCode: 'RestaurantAdmin', fullName: 'Nguyễn Admin', username: 'admin' });
const WAITER_TOKEN = signToken({ staffId: 2, restaurantId: 1, roleCode: 'Waiter', fullName: 'Hoàng Phục Vụ 1', username: 'waiter1' });
const CASHIER_TOKEN = signToken({ staffId: 3, restaurantId: 1, roleCode: 'Cashier', fullName: 'Phạm Thu Ngân 1', username: 'cashier1' });
const KITCHEN_TOKEN = signToken({ staffId: 4, restaurantId: 1, roleCode: 'Kitchen', fullName: 'Lê Bếp Trưởng', username: 'kitchen1' });

const requestApp = async (method, urlPath, { token = null, body = null, headers = {} } = {}) => {
  const server = app.listen(0);
  const { port } = server.address();
  try {
    const reqHeaders = { ...headers };
    if (token) reqHeaders.Authorization = `Bearer ${token}`;
    if (body !== null) reqHeaders['Content-Type'] = 'application/json';
    const res = await fetch(`http://127.0.0.1:${port}${urlPath}`, {
      method,
      headers: reqHeaders,
      body: body !== null ? JSON.stringify(body) : undefined,
    });
    const data = await res.json().catch(() => ({}));
    return { status: res.status, data };
  } finally {
    await new Promise((resolve) => server.close(resolve));
  }
};

// ============================================================================
// TC-01: KIẾN TRÚC CSDL SQL (44 BẢNG, KHÔNG CÒN BẢNG DƯ THỪA / CHI NHÁNH)
// ============================================================================
test('TC-01 [SQL]: Kiểm tra quanlynhahang.sql đủ 44 bảng chuẩn mô hình 1 nhà hàng', () => {
  const sqlPath = path.join(__dirname, '../sql/quanlynhahang.sql');
  assert.ok(fs.existsSync(sqlPath), 'Thiếu file backend/sql/quanlynhahang.sql');
  const schema = fs.readFileSync(sqlPath, 'utf8');

  const matches = [...schema.matchAll(/CREATE TABLE IF NOT EXISTS `([^`]+)`/g)].map((m) => m[1]);
  assert.equal(matches.length, 44, `Kỳ vọng 44 bảng nhưng tìm thấy ${matches.length}`);

  const removedTables = ['branch', 'branch_menu_override', 'unit', 'ingredient_category', 'recipe', 'asset_category', 'cashier_shift'];
  for (const oldTbl of removedTables) {
    assert.ok(!matches.includes(oldTbl), `Bảng cũ ${oldTbl} phải được loại bỏ khỏi schema`);
  }
});

// ============================================================================
// TC-02: XÁC THỰC ĐĂNG NHẬP, BCRYPT & PHÂN QUYỀN RBAC (4 VAI TRÒ NỘI BỘ)
// ============================================================================
test('TC-02 [Auth & RBAC]: Đăng nhập đúng/sai mật khẩu & kiểm tra phân quyền 4 vai trò', async () => {
  const origExec = pool.execute;
  const hash123456 = await bcrypt.hash('123456', 4);

  pool.execute = async (sql, params) => {
    if (sql.includes('FROM staff s') && sql.includes('s.Username = ?')) {
      if (params[0] === 'kitchen1') {
        return [[{
          StaffID: 4, RestaurantID: 1, RoleID: 4, FullName: 'Lê Bếp Trưởng',
          Username: 'kitchen1', PasswordHash: hash123456, Status: 1, RoleCode: 'Kitchen', RoleName: 'Nhân viên bếp',
        }]];
      }
      return [[]];
    }
    return [{ affectedRows: 1 }];
  };

  try {
    // Đầu vào hợp lệ -> 200 + token
    const okLogin = await requestApp('POST', '/api/auth/login', { body: { username: 'kitchen1', password: '123456' } });
    assert.equal(okLogin.status, 200);
    assert.equal(okLogin.data.success, true);
    assert.ok(okLogin.data.data?.token || okLogin.data.token);

    // Sai mật khẩu -> 401
    const badLogin = await requestApp('POST', '/api/auth/login', { body: { username: 'kitchen1', password: 'wrong' } });
    assert.equal(badLogin.status, 401);

    // RBAC không còn BranchManager
    assert.equal(ROLE_CODE.BRANCH_MANAGER, undefined);
    const mw = requireRole('Kitchen', 'RestaurantAdmin');
    let nextCalled = false;
    mw({ user: { roleCode: 'Kitchen' } }, {}, () => { nextCalled = true; });
    assert.equal(nextCalled, true);

    let deniedCode = null;
    mw({ user: { roleCode: 'BranchManager' } }, { status: (c) => ({ json: () => { deniedCode = c; } }) }, () => {});
    assert.equal(deniedCode, 403);
  } finally {
    pool.execute = origExec;
  }
});

// ============================================================================
// TC-03: CẤU HÌNH THÔNG TIN NHÀ HÀNG (/api/restaurant)
// ============================================================================
test('TC-03 [Restaurant]: Xem & chặn quyền sửa cấu hình nhà hàng với Waiter', async () => {
  const origExec = pool.execute;
  pool.execute = async (sql) => {
    if (sql.includes('INFORMATION_SCHEMA.COLUMNS')) {
      return [[{ COLUMN_NAME: 'OpeningTime' }, { COLUMN_NAME: 'ClosingTime' }, { COLUMN_NAME: 'KitchenCloseTime' }]];
    }
    if (sql.includes('FROM restaurant')) {
      return [[{ RestaurantID: 1, Name: 'BBQ HUY BẢO', Address: 'TP.HCM', OpeningHours: '17:00 - 01:00', HotKitchenCloseTime: '23:00' }]];
    }
    return [{ affectedRows: 1 }];
  };

  try {
    const getRes = await requestApp('GET', '/api/restaurant', { token: ADMIN_TOKEN });
    assert.equal(getRes.status, 200);
    assert.equal(getRes.data.data.Name, 'BBQ HUY BẢO');

    const forbiddenRes = await requestApp('PUT', '/api/restaurant', { token: WAITER_TOKEN, body: { name: 'Fake' } });
    assert.equal(forbiddenRes.status, 403);
  } finally {
    pool.execute = origExec;
  }
});

// ============================================================================
// TC-04: KHU VỰC, PHÒNG, BÀN & TẠO BÀN KÈM MÃ QR (/api/tables)
// ============================================================================
test('TC-04 [Areas & Tables]: Lấy danh sách khu vực & tạo khu vực mới', async () => {
  const origExec = pool.execute;
  pool.execute = async (sql) => {
    if (sql.includes('FROM area')) {
      return [[{ AreaID: 1, AreaName: 'Khu vực thường', AreaType: 'NORMAL', IsActive: 1 }]];
    }
    if (sql.includes('INSERT INTO area')) {
      return [{ insertId: 99 }];
    }
    return [[]];
  };

  try {
    const listAreas = await requestApp('GET', '/api/tables/areas', { token: WAITER_TOKEN });
    assert.equal(listAreas.status, 200);

    const createArea = await requestApp('POST', '/api/tables/areas', {
      token: ADMIN_TOKEN,
      body: { name: 'Phòng VIP 02', areaType: 'VIP', description: 'Phòng máy lạnh 12 người' },
    });
    assert.ok([200, 201].includes(createArea.status));
  } finally {
    pool.execute = origExec;
  }
});

// ============================================================================
// TC-05: THỰC ĐƠN & NHÓM BIẾN THỂ TÙY CHỌN (/api/menu, /api/options)
// ============================================================================
test('TC-05 [Menu & Options]: Lấy thực đơn & danh sách nhóm tùy chọn Size/Topping', async () => {
  const origExec = pool.execute;
  pool.execute = async (sql) => {
    if (sql.includes('FROM option_group')) {
      return [[{ OptionGroupID: 1, Name: 'Size', SelectionType: 'SINGLE', IsRequired: 1, MinSelect: 1, MaxSelect: 1, IsActive: 1 }]];
    }
    if (sql.includes('FROM option_value')) {
      return [[{ OptionValueID: 11, OptionGroupID: 1, Name: 'Size L', ExtraPrice: 60000, IsActive: 1 }]];
    }
    if (sql.includes('FROM category')) {
      return [[{ CategoryID: 1, Name: 'Đồ nướng', SortOrder: 1 }]];
    }
    if (sql.includes('FROM menuitem')) {
      return [[{ MenuItemID: 1, CategoryID: 1, Name: 'Ba chỉ bò Mỹ', BasePrice: 120000, IsActive: 1, IsAvailable: 1 }]];
    }
    return [[]];
  };

  try {
    const optRes = await requestApp('GET', '/api/options/groups', { token: ADMIN_TOKEN });
    assert.equal(optRes.status, 200);
    assert.equal(optRes.data.success, true);

    const catRes = await requestApp('GET', '/api/menu/categories', { token: ADMIN_TOKEN });
    assert.equal(catRes.status, 200);
  } finally {
    pool.execute = origExec;
  }
});

// ============================================================================
// TC-06: GỌI MÓN CÓ BIẾN THỂ, SNAPSHOT GIÁ & LƯU OPTION VÀO ORDERLINE_OPTION
// ============================================================================
test('TC-06 [Order & Pricing Snapshot]: Tính giá món = (Gốc + Tổng phụ thu) x SL & lưu snapshot', async () => {
  const origExec = pool.execute;
  const origGetConn = pool.getConnection;
  const queries = [];

  pool.getConnection = async () => ({
    beginTransaction: async () => {},
    commit: async () => {},
    rollback: async () => {},
    release: () => {},
    execute: async (sql, params) => {
      queries.push({ sql, params });
      if (sql.includes('SELECT StockQuantity')) return [[{ StockQuantity: null, IsAvailable: 1, Name: 'Ba chỉ bò Mỹ' }]];
      if (sql.includes('FROM `order`')) return [[]];
      if (sql.includes('INSERT INTO `order`')) return [{ insertId: 101 }];
      if (sql.includes('INSERT INTO orderline') && !sql.includes('orderline_option')) return [{ insertId: 202 }];
      if (sql.includes('FROM recipe_ingredient')) return [[]];
      return [{ affectedRows: 1 }];
    },
  });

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
    const result = await orderService.placeOrder({
      sessionToken: 'tok-123',
      participantId: 1,
      items: [{ menuItemId: 1, quantity: 2, optionValueIds: [11, 31], note: 'Ít cay' }],
    });
    assert.equal(result.order.OrderID, 101);
    const olInsert = queries.find((q) => q.sql.includes('INSERT INTO orderline') && !q.sql.includes('orderline_option'));
    assert.ok(olInsert, 'Phải insert vào bảng orderline');
    assert.equal(olInsert.params[4], 120000, 'BaseUnitPrice = 120.000');
    assert.equal(olInsert.params[5], 75000, 'OptionsTotalPrice = 75.000');
    assert.equal(olInsert.params[6], 195000, 'UnitPrice = 195.000');
    assert.equal(olInsert.params[7], 390000, 'LineTotal = 390.000');

    const optInsert = queries.find((q) => q.sql.includes('INSERT INTO orderline_option'));
    assert.ok(optInsert, 'Phải insert vào bảng orderline_option');
    assert.equal(optInsert.params.length, 12, 'Phải lưu đủ 2 tùy chọn snapshot (2 x 6 cột)');
  } finally {
    pool.execute = origExec;
    pool.getConnection = origGetConn;
  }
});

// ============================================================================
// TC-07: BẾP (KDS) & CHẶN MÓN HẾT NGUYÊN LIỆU / KHÔNG TRỪ KHO 2 LẦN
// ============================================================================
test('TC-07 [Kitchen & Inventory]: Giữ chỗ kho, chống trừ lặp & chặn 409 khi thiếu nguyên liệu', async () => {
  const origExec = pool.execute;
  pool.execute = async (sql) => {
    if (sql.includes('INFORMATION_SCHEMA.COLUMNS')) {
      return [[{ COLUMN_NAME: 'CategoryName' }, { COLUMN_NAME: 'UnitCode' }, { COLUMN_NAME: 'UnitName' }, { COLUMN_NAME: 'MenuItemID' }]];
    }
    return [[]];
  };

  const txCalls = [];
  const fakeConn = {
    execute: async (sql, params) => {
      txCalls.push({ sql, params });
      if (sql.includes('FROM recipe_ingredient')) {
        return [[{ IngredientID: 10, QuantityRequired: 200 }]];
      }
      if (sql.includes('FROM ingredient WHERE IngredientID = ?')) {
        return [[{ IngredientID: 10, Name: 'Thịt bò Mỹ', ActualStock: 1000, ReservedStock: 900, MinStock: 100 }]];
      }
      if (sql.includes('FROM inventory_transaction') && sql.includes("TransactionType = 'CONSUME'")) {
        return [[{ TransactionID: 55 }]]; // Đã xuất kho trước đó -> Idempotent
      }
      return [{ affectedRows: 1 }];
    },
  };

  try {
    await assert.rejects(
      () => inventoryService.reserveIngredientsForOrderLine(fakeConn, {
        orderLineId: 99, menuItemId: 1, quantity: 1, optionValueIds: [], staffId: null,
      }),
      (err) => err.statusCode === 409 && err.message.includes('không đủ để chế biến món')
    );

    await inventoryService.consumeReservedIngredientsForOrderLine(fakeConn, { orderLineId: 99, staffId: 4 });
    const updateCalls = txCalls.filter((c) => c.sql.includes('UPDATE ingredient'));
    assert.equal(updateCalls.length, 0, 'Không được trừ kho lần 2 khi đã có CONSUME');
    assert.equal(ORDER_LINE_STATUS.COOKING, 4);
  } finally {
    pool.execute = origExec;
  }
});

// ============================================================================
// TC-08: CHUYỂN BÀN, GỘP BÀN & XÁC NHẬN ĐÃ BỎ TÁCH BÀN
// ============================================================================
test('TC-08 [Table Operations]: Kiểm tra Chuyển / Gộp bàn yêu cầu quyền nhân viên & đã bỏ Tách bàn', async () => {
  const transferUnauth = await requestApp('POST', '/api/sessions/10/transfer', { body: { toTableId: 2 } });
  assert.equal(transferUnauth.status, 401);

  const mergeForbidden = await requestApp('POST', '/api/sessions/merge', {
    token: KITCHEN_TOKEN,
    body: { sourceSessionIds: [10, 11], targetSessionId: 10 },
  });
  assert.equal(mergeForbidden.status, 403);

  const splitRemoved = await requestApp('POST', '/api/sessions/10/split', {
    token: WAITER_TOKEN,
    body: { toTableId: 3, items: [] },
  });
  assert.equal(splitRemoved.status, 404);
});

// ============================================================================
// TC-09: QUẢN LÝ DỤNG CỤ & TÀI SẢN NHÀ HÀNG (/api/assets)
// ============================================================================
test('TC-09 [Assets]: Lấy danh mục & tạo mới dụng cụ nhà hàng', async () => {
  const origExec = pool.execute;
  pool.execute = async (sql) => {
    if (sql.includes('INFORMATION_SCHEMA.COLUMNS')) {
      return [[{ COLUMN_NAME: 'CategoryName' }, { COLUMN_NAME: 'GroupType' }]];
    }
    if (sql.includes('FROM restaurant_asset')) {
      return [[{ AssetID: 1, CategoryName: 'Dụng cụ bếp', GroupType: 'KITCHEN_TOOL', AssetCode: 'DC-NOI-01', Name: 'Nồi lẩu 2 ngăn', TotalQuantity: 30, AvailableQuantity: 29, BrokenQuantity: 1 }]];
    }
    if (sql.includes('INSERT INTO restaurant_asset')) {
      return [{ insertId: 15 }];
    }
    return [{ affectedRows: 1 }];
  };

  try {
    const catRes = await requestApp('GET', '/api/assets/categories', { token: KITCHEN_TOKEN });
    assert.equal(catRes.status, 200);
    assert.equal(catRes.data.data.length, 3);

    const listRes = await requestApp('GET', '/api/assets', { token: KITCHEN_TOKEN });
    assert.equal(listRes.status, 200);
    assert.equal(listRes.data.data[0].CategoryName, 'Dụng cụ bếp');
  } finally {
    pool.execute = origExec;
  }
});

// ============================================================================
// TC-10: KHUYẾN MÃI & THANH TOÁN (/api/promotions, /api/payments)
// ============================================================================
test('TC-10 [Promotions & Payments]: Lấy khuyến mãi hiệu lực & chặn thu ngân tự chốt VNPay', async () => {
  const origExec = pool.execute;
  pool.execute = async (sql) => {
    if (sql.includes('FROM promotion')) {
      return [[{ PromotionID: 1, Name: 'Khai trương giảm 10%', DiscountType: 'PERCENT', DiscountValue: 10, IsActive: 1 }]];
    }
    return [[]];
  };

  try {
    const promoRes = await requestApp('GET', '/api/promotions', { token: CASHIER_TOKEN });
    assert.equal(promoRes.status, 200);
    assert.equal(promoRes.data.success, true);

    // Kiểm tra route thanh toán chặn truy cập trái phép (Kitchen không được thanh toán)
    const payForbidden = await requestApp('POST', '/api/payments/checkout', {
      token: KITCHEN_TOKEN,
      body: { sessionId: 1, paymentMethod: 'CASH' },
    });
    assert.equal(payForbidden.status, 403);
  } finally {
    pool.execute = origExec;
  }
});

// ============================================================================
// TC-11: CHẤM CÔNG WI-FI IP & ĐĂNG KÝ CA TUẦN (/api/attendance)
// ============================================================================
test('TC-11 [Attendance & Wi-Fi IP]: Trạng thái chấm công chuẩn & chặn IP ngoài nhà hàng', async () => {
  assert.equal(ATTENDANCE_STATUS.PENDING, 'PENDING');
  assert.equal(ATTENDANCE_STATUS.CONFIRMED, 'CONFIRMED');
  assert.equal(ATTENDANCE_STATUS.REJECTED, 'REJECTED');
  assert.equal(ATTENDANCE_STATUS.NEEDS_ADJUSTMENT, 'NEEDS_ADJUSTMENT');
  assert.equal(ATTENDANCE_STATUS.ADJUSTED, 'ADJUSTED');

  const origExec = pool.execute;
  pool.execute = async (sql) => {
    if (sql.includes('FROM restaurant_wifi_ip')) {
      return [[{ IPAddress: '103.1.2.3', IsActive: 1 }]];
    }
    if (sql.includes('FROM attendance')) {
      return [[]];
    }
    return [[]];
  };

  try {
    // Check-in từ IP 192.168.99.99 không khớp whitelist -> bị chặn (403)
    const checkInDenied = await requestApp('POST', '/api/attendance/check-in', {
      token: WAITER_TOKEN,
      headers: { 'x-forwarded-for': '192.168.99.99' },
      body: {},
    });
    assert.equal(checkInDenied.status, 403);
  } finally {
    pool.execute = origExec;
  }
});

// ============================================================================
// TC-12: TÍNH LƯƠNG TỰ ĐỘNG & PHÂN QUYỀN XEM/CHỈNH SỬA (/api/payroll)
// ============================================================================
test('TC-12 [Payroll]: Tính đúng lương cơ bản + OT (x1.5) + phụ cấp + thưởng & chặn nhân viên sửa công thức', async () => {
  const origExec = pool.execute;
  pool.execute = async (sql) => {
    if (sql.includes('SELECT COUNT(*) AS cnt FROM attendance')) return [[{ cnt: 1 }]];
    if (sql.includes('FROM payroll_rule')) {
      return [[{ RuleID: 1, RoleCode: 'Waiter', HourlyRate: 35000, AllowancePerShift: 25000, StandardDailyHours: 6, OvertimeMultiplier: 1.5, UpdatedAt: new Date() }]];
    }
    if (sql.includes('FROM staff s') && sql.includes('INNER JOIN role rl')) {
      return [[{ StaffID: 2, FullName: 'Hoàng Phục Vụ 1', Username: 'waiter1', RoleCode: 'Waiter', RoleName: 'Nhân viên phục vụ' }]];
    }
    if (sql.includes('FROM attendance a')) {
      // 1 ca CONFIRMED 7h (6h chuẩn + 1h OT), 1 ca PENDING 6h (không được tính tiền)
      return [[
        { StaffID: 2, WorkDate: '2026-12-09', TotalMinutes: 420, Status: 'CONFIRMED' },
        { StaffID: 2, WorkDate: '2026-12-10', TotalMinutes: 360, Status: 'PENDING' },
      ]];
    }
    if (sql.includes('FROM staff_payroll_adjustment')) {
      return [[{ StaffID: 2, YearMonth: '2026-12', CustomHourlyRate: null, Bonus: 100000, Deduction: 0, Note: 'Thưởng', Status: 'FINALIZED' }]];
    }
    return [{ affectedRows: 1 }];
  };

  try {
    // Nhân viên xem lương cá nhân -> 200
    // 6h * 35.000 = 210.000 | 1h OT * 35.000 * 1.5 = 52.500 | Phụ cấp 1 ca = 25.000 | Thưởng = 100.000 => 387.500đ
    const myPay = await requestApp('GET', '/api/payroll/my?month=2026-12', { token: WAITER_TOKEN });
    assert.equal(myPay.status, 200);
    const p = myPay.data.data.payroll;
    assert.equal(p.confirmedShifts, 1);
    assert.equal(p.pendingShifts, 1);
    assert.equal(p.regularHours, 6);
    assert.equal(p.overtimeHours, 1);
    assert.equal(p.netSalary, 387500);

    // Nhân viên cố tình sửa công thức lương -> 403
    const editForbidden = await requestApp('PUT', '/api/payroll/rules', { token: WAITER_TOKEN, body: { rules: [] } });
    assert.equal(editForbidden.status, 403);
  } finally {
    pool.execute = origExec;
  }
});

// ============================================================================
// TC-13: BÁO CÁO LỢI NHUẬN, THÔNG BÁO & NHẬT KÝ HOẠT ĐỘNG (/api/reports, /notifications, /activity-logs)
// ============================================================================
test('TC-13 [Reports, Notifications & AuditLogs]: Phân quyền Báo cáo, Thông báo & Nhật ký', async () => {
  const origExec = pool.execute;
  pool.execute = async (sql) => {
    if (sql.includes('FROM notification')) {
      return [[{ NotificationID: 1, Title: 'Món hoàn thành', Message: 'Bàn 01 xong món', IsRead: 0 }]];
    }
    return [[]];
  };

  try {
    const notiRes = await requestApp('GET', '/api/notifications', { token: WAITER_TOKEN });
    assert.equal(notiRes.status, 200);

    const reportForbidden = await requestApp('GET', '/api/reports/profit-loss', { token: WAITER_TOKEN });
    assert.equal(reportForbidden.status, 403);

    const logForbidden = await requestApp('GET', '/api/activity-logs', { token: CASHIER_TOKEN });
    assert.equal(logForbidden.status, 403);
  } finally {
    pool.execute = origExec;
  }
});

// ============================================================================
// TC-14: THAO TÁC THỰC TẾ CỦA ACTOR KHÁCH HÀNG (GUEST)
// ============================================================================
test('TC-14 [Actor: Khách hàng]: Quét QR, xem menu công khai, theo dõi đơn & gọi nhân viên', async () => {
  const origExec = pool.execute;
  pool.execute = async (sql) => {
    if (sql.includes('FROM `table` t') || sql.includes('FROM `table`')) {
      return [[{ TableID: 1, RestaurantID: 1, AreaID: 1, TableName: 'Bàn 01', QRCode: 'QR-BAN-01', TableStatus: 1, AreaName: 'Khu vực thường' }]];
    }
    if (sql.includes('FROM session') && sql.includes('TableID = ?')) {
      return [[{ SessionID: 10, RestaurantID: 1, TableID: 1, SessionToken: 'tok-123', Status: SESSION_STATUS.OPEN, GuestPin: '1234' }]];
    }
    if (sql.includes('FROM session s')) {
      return [[{ SessionID: 10, RestaurantID: 1, TableID: 1, TableName: 'Bàn 01', SessionToken: 'tok-123', Status: SESSION_STATUS.OPEN }]];
    }
    if (sql.includes('FROM menuitem')) {
      return [[{ MenuItemID: 1, Name: 'Ba chỉ bò Mỹ', BasePrice: 120000, IsActive: 1, IsAvailable: 1, CategoryID: 1, CategoryName: 'Đồ nướng' }]];
    }
    if (sql.includes('FROM category')) {
      return [[{ CategoryID: 1, Name: 'Đồ nướng', SortOrder: 1 }]];
    }
    if (sql.includes('FROM `order`')) {
      return [[{ OrderID: 101, OrderNumber: 'ORD-101', SessionID: 10, Status: 1, CreatedAt: new Date() }]];
    }
    if (sql.includes('FROM orderline')) {
      return [[{ OrderLineID: 202, OrderID: 101, MenuItemID: 1, MenuItemName: 'Ba chỉ bò Mỹ', Quantity: 2, UnitPrice: 195000, LineTotal: 390000, Status: 4 }]];
    }
    if (sql.includes('FROM orderline_option')) return [[]];
    if (/^\s*SELECT/i.test(sql)) return [[]];
    return [{ insertId: 1, affectedRows: 1 }];
  };

  try {
    // 1. Xem menu công khai
    const menuRes = await requestApp('GET', '/api/menu');
    assert.equal(menuRes.status, 200);
    assert.equal(menuRes.data.success, true);

    // 2. Theo dõi đơn hàng qua sessionToken
    const trackRes = await requestApp('GET', '/api/orders/tracking/tok-123');
    assert.equal(trackRes.status, 200);
    assert.equal(trackRes.data.success, true);

    // 3. Gọi nhân viên hỗ trợ tại bàn
    const callRes = await requestApp('POST', '/api/sessions/call-staff', {
      body: { sessionToken: 'tok-123', reason: 'Xin thêm nước lẩu' },
    });
    assert.equal(callRes.status, 200);
    assert.equal(callRes.data.success, true);
  } finally {
    pool.execute = origExec;
  }
});

// ============================================================================
// TC-15: THAO TÁC THỰC TẾ CỦA ACTOR NHÂN VIÊN PHỤC VỤ (WAITER)
// ============================================================================
test('TC-15 [Actor: Phục vụ]: Xem bàn, chuyển bàn thành công, chấm công đúng IP Wi-Fi & sửa hồ sơ cá nhân', async () => {
  const origExec = pool.execute;
  const origGetConn = pool.getConnection;

  pool.getConnection = async () => ({
    beginTransaction: async () => {},
    commit: async () => {},
    rollback: async () => {},
    release: () => {},
    execute: async (sql) => {
      if (sql.includes('FROM session') && sql.includes('FOR UPDATE')) {
        return [[{ SessionID: 10, RestaurantID: 1, TableID: 1, TableName: 'Bàn 01', Status: SESSION_STATUS.OPEN, SessionToken: 'tok-123' }]];
      }
      if (sql.includes('FROM `table`') && sql.includes('FOR UPDATE')) {
        return [[{ TableID: 2, TableName: 'Bàn 02', TableStatus: 0, IsActive: 1 }]];
      }
      if (sql.includes('FROM session WHERE TableID = ?')) return [[]];
      return [{ insertId: 50, affectedRows: 1 }];
    },
  });

  pool.execute = async (sql) => {
    if (sql.includes('FROM `table`')) {
      return [[{ TableID: 1, TableName: 'Bàn 01', AreaID: 1, AreaName: 'Khu vực thường', TableStatus: 1, IsActive: 1 }]];
    }
    if (sql.includes('FROM restaurant_wifi_ip')) {
      return [[{ WifiIPID: 1, IPAddress: '103.1.2.3', IsActive: 1 }]];
    }
    if (sql.includes('FROM attendance') && sql.includes('CheckOutTime IS NULL')) {
      return [[]];
    }
    if (sql.includes("r.Status IN ('APPROVED', 'CANCEL_REQUESTED')")) {
      const now = new Date();
      const vnDate = now.toLocaleString('sv-SE', { timeZone: 'Asia/Ho_Chi_Minh' }).split(' ')[0];
      const startStr = new Date(now.getTime() - 10 * 60000).toLocaleString('sv-SE', { timeZone: 'Asia/Ho_Chi_Minh' }).slice(11, 19);
      const endStr = new Date(now.getTime() + 4 * 3600000).toLocaleString('sv-SE', { timeZone: 'Asia/Ho_Chi_Minh' }).slice(11, 19);
      return [[{ RegistrationID: 15, AssignedAreaID: 1, ShiftID: 3, WorkDateStr: vnDate, ShiftName: 'Ca PV Tối', StartTime: startStr, EndTime: endStr }]];
    }
    if (sql.includes('INSERT INTO attendance')) {
      return [{ insertId: 77 }];
    }
    if (sql.includes('FROM staff s') && sql.includes('WHERE s.StaffID = ?')) {
      return [[{ StaffID: 2, FullName: 'Hoàng Phục Vụ 1', Phone: '0988888884', Email: 'pv1@bbqhuybao.vn', Username: 'waiter1', RoleCode: 'Waiter', RoleName: 'Nhân viên phục vụ' }]];
    }
    if (/^\s*SELECT/i.test(sql)) return [[]];
    return [{ affectedRows: 1 }];
  };

  try {
    // 1. Xem danh sách bàn
    const tablesRes = await requestApp('GET', '/api/tables', { token: WAITER_TOKEN });
    assert.equal(tablesRes.status, 200);

    // 2. Chuyển bàn thành công từ Bàn 01 -> Bàn 02
    const transferRes = await requestApp('POST', '/api/sessions/10/transfer', {
      token: WAITER_TOKEN,
      body: { toTableId: 2, reason: 'Khách muốn đổi bàn mát hơn' },
    });
    assert.equal(transferRes.status, 200);
    assert.equal(transferRes.data.success, true);

    // 3. Check-in chấm công thành công khi đúng IP Wi-Fi
    const checkInOk = await requestApp('POST', '/api/attendance/check-in', {
      token: WAITER_TOKEN,
      headers: { 'x-forwarded-for': '103.1.2.3' },
      body: {},
    });
    assert.ok([200, 201].includes(checkInOk.status));

    // 4. Xem & cập nhật hồ sơ cá nhân
    const meRes = await requestApp('GET', '/api/staff/me', { token: WAITER_TOKEN });
    assert.equal(meRes.status, 200);
    const updateMeRes = await requestApp('PUT', '/api/staff/me', {
      token: WAITER_TOKEN,
      body: { fullName: 'Hoàng Phục Vụ 1', phone: '0988888884' },
    });
    assert.equal(updateMeRes.status, 200);
  } finally {
    pool.execute = origExec;
    pool.getConnection = origGetConn;
  }
});

// ============================================================================
// TC-16: THAO TÁC THỰC TẾ CỦA ACTOR NHÂN VIÊN BẾP (KITCHEN)
// ============================================================================
test('TC-16 [Actor: Bếp]: Xem đơn bếp, cập nhật trạng thái chế biến, báo hết món & gửi phiếu xin nhập kho', async () => {
  const origExec = pool.execute;
  const origGetConn = pool.getConnection;

  pool.getConnection = async () => ({
    beginTransaction: async () => {},
    commit: async () => {},
    rollback: async () => {},
    release: () => {},
    execute: async (sql) => {
      if (sql.includes('FROM orderline ol')) {
        return [[{ OrderLineID: 202, OrderID: 101, MenuItemID: 1, Quantity: 2, Status: ORDER_LINE_STATUS.CONFIRMED, SessionID: 10, MenuItemName: 'Ba chỉ bò Mỹ' }]];
      }
      if (sql.includes('FROM ingredient')) {
        return [[{ IngredientID: 1, Name: 'Thịt ba chỉ bò Mỹ', ActualStock: 500, ReservedStock: 0 }]];
      }
      if (sql.includes('INSERT INTO purchase_request ')) {
        return [{ insertId: 33 }];
      }
      if (/^\s*SELECT/i.test(sql)) return [[]];
      return [{ insertId: 1, affectedRows: 1 }];
    },
  });

  pool.execute = async (sql) => {
    if (sql.includes('INFORMATION_SCHEMA.COLUMNS')) {
      return [[{ COLUMN_NAME: 'CategoryName' }, { COLUMN_NAME: 'UnitCode' }, { COLUMN_NAME: 'UnitName' }, { COLUMN_NAME: 'MenuItemID' }]];
    }
    if (sql.includes('FROM orderline') || sql.includes('FROM `order`')) {
      return [[{ OrderID: 101, OrderLineID: 202, MenuItemName: 'Ba chỉ bò Mỹ', Quantity: 2, Status: 2, TableName: 'Bàn 01' }]];
    }
    if (sql.includes('FROM menuitem')) {
      return [[{ MenuItemID: 1, Name: 'Ba chỉ bò Mỹ', IsAvailable: 1 }]];
    }
    if (/^\s*SELECT/i.test(sql)) return [[]];
    return [{ insertId: 33, affectedRows: 1 }];
  };

  try {
    // 1. Xem danh sách đơn chế biến tại Bếp
    const ordersRes = await requestApp('GET', '/api/orders', { token: KITCHEN_TOKEN });
    assert.equal(ordersRes.status, 200);

    // 2. Bếp cập nhật trạng thái món -> COOKING (4)
    const cookRes = await requestApp('PUT', '/api/orders/lines/202/status', {
      token: KITCHEN_TOKEN,
      body: { status: ORDER_LINE_STATUS.COOKING },
    });
    assert.equal(cookRes.status, 200);

    // 3. Bếp tạm ngưng bán món hết nguyên liệu
    const availRes = await requestApp('PATCH', '/api/menu/items/1/availability', {
      token: KITCHEN_TOKEN,
      body: { isAvailable: false },
    });
    assert.equal(availRes.status, 200);

    // 4. Bếp gửi phiếu yêu cầu nhập kho lên Quản lý
    const prRes = await requestApp('POST', '/api/inventory/purchase-requests', {
      token: KITCHEN_TOKEN,
      body: {
        reason: 'Bếp sắp hết thịt bò Mỹ cho ca tối',
        items: [{ ingredientId: 1, requestedQuantity: 10000 }],
      },
    });
    assert.ok([200, 201].includes(prRes.status));
  } finally {
    pool.execute = origExec;
    pool.getConnection = origGetConn;
  }
});

// ============================================================================
// TC-17: THAO TÁC THỰC TẾ CỦA ACTOR THU NGÂN (CASHIER)
// ============================================================================
test('TC-17 [Actor: Thu ngân]: Tạm tính bill, thanh toán Tiền mặt đóng bàn & xem báo cáo doanh thu', async () => {
  const origExec = pool.execute;
  const origGetConn = pool.getConnection;

  pool.getConnection = async () => ({
    beginTransaction: async () => {},
    commit: async () => {},
    rollback: async () => {},
    release: () => {},
    execute: async (sql) => {
      if (sql.includes('FROM session') && sql.includes('FOR UPDATE')) {
        return [[{ SessionID: 10, RestaurantID: 1, TableID: 1, TableName: 'Bàn 01', Status: SESSION_STATUS.OPEN, SessionToken: 'tok-123' }]];
      }
      if (sql.includes('FROM orderline ol')) {
        return [[{ OrderLineID: 202, OrderID: 101, MenuItemID: 1, MenuItemName: 'Ba chỉ bò Mỹ', CategoryID: 1, Quantity: 2, UnitPrice: 195000, LineTotal: 390000, Status: 5 }]];
      }
      if (sql.includes('FROM promotion')) return [[]];
      if (sql.includes('INSERT INTO invoice')) return [{ insertId: 501 }];
      if (sql.includes('INSERT INTO payment')) return [{ insertId: 601 }];
      return [{ insertId: 1, affectedRows: 1 }];
    },
  });

  pool.execute = async (sql) => {
    if (sql.includes('FROM session')) {
      return [[{ SessionID: 10, RestaurantID: 1, TableID: 1, TableName: 'Bàn 01', Status: SESSION_STATUS.OPEN, SessionToken: 'tok-123' }]];
    }
    if (sql.includes('FROM orderline')) {
      return [[{ OrderLineID: 202, OrderID: 101, MenuItemID: 1, MenuItemName: 'Ba chỉ bò Mỹ', CategoryID: 1, Quantity: 2, UnitPrice: 195000, LineTotal: 390000, Status: 5 }]];
    }
    if (sql.includes('FROM promotion')) return [[]];
    if (sql.includes('FROM payment') || sql.includes('FROM invoice')) {
      return [[{ TotalRevenue: 390000, TotalOrders: 1, PaidCount: 1 }]];
    }
    return [[]];
  };

  try {
    // 1. Thu ngân xem tạm tính bill bàn 01
    const previewRes = await requestApp('GET', '/api/payments/preview?sessionId=10', { token: CASHIER_TOKEN });
    assert.equal(previewRes.status, 200);

    // 2. Thu ngân chốt thanh toán tiền mặt
    const checkoutRes = await requestApp('POST', '/api/payments/checkout', {
      token: CASHIER_TOKEN,
      body: { sessionId: 10, paymentMethod: 'CASH', amountReceived: 400000 },
    });
    assert.ok([200, 201].includes(checkoutRes.status));
    assert.equal(checkoutRes.data.success, true);

    // 3. Thu ngân xem báo cáo doanh thu
    const revRes = await requestApp('GET', '/api/reports/restaurant-revenue', { token: CASHIER_TOKEN });
    assert.equal(revRes.status, 200);
  } finally {
    pool.execute = origExec;
    pool.getConnection = origGetConn;
  }
});

// ============================================================================
// TC-18: THAO TÁC THỰC TẾ CỦA ACTOR QUẢN LÝ NHÀ HÀNG (RESTAURANT ADMIN)
// ============================================================================
test('TC-18 [Actor: Quản lý]: CRUD nhân viên, duyệt nhập kho, thêm IP Wi-Fi, chốt lương & xem lợi nhuận ròng', async () => {
  const origExec = pool.execute;
  const origGetConn = pool.getConnection;

  pool.getConnection = async () => ({
    beginTransaction: async () => {},
    commit: async () => {},
    rollback: async () => {},
    release: () => {},
    execute: async (sql) => {
      if (sql.includes('FROM purchase_request')) {
        return [[{ RequestID: 33, RequestCode: 'PR-33', Status: 'PENDING', RequestedBy: 4 }]];
      }
      return [{ insertId: 1, affectedRows: 1 }];
    },
  });

  pool.execute = async (sql) => {
    if (sql.includes('SELECT COUNT(*) AS cnt FROM attendance')) return [[{ cnt: 1 }]];
    if (sql.includes('FROM staff')) {
      return [[{ StaffID: 2, FullName: 'Hoàng Phục Vụ 1', Username: 'waiter1', RoleCode: 'Waiter', Status: 1 }]];
    }
    if (sql.includes('COUNT(*) AS cnt')) return [[{ cnt: 0 }]];
    if (sql.includes('FROM role')) return [[{ RoleID: 2, RoleCode: 'Waiter' }]];
    if (sql.includes('FROM restaurant_wifi_ip')) return [[]];
    if (sql.includes('INSERT INTO restaurant_wifi_ip')) return [{ insertId: 9 }];
    if (sql.includes('FROM payroll_rule')) {
      return [[{ RuleID: 1, RoleCode: 'Waiter', HourlyRate: 38000, AllowancePerShift: 25000, StandardDailyHours: 6, OvertimeMultiplier: 1.5 }]];
    }
    if (sql.includes('FROM attendance')) return [[]];
    if (sql.includes('FROM staff_payroll_adjustment')) return [[]];
    if (sql.includes('FROM invoice') || sql.includes('FROM payment') || sql.includes('FROM stock_receipt')) {
      return [[{ TotalRevenue: 5000000, TotalCogs: 2000000, TotalWastage: 100000 }]];
    }
    if (sql.includes('FROM activitylog')) {
      return [[{ LogID: 1, Action: 'PAYROLL_RULE_UPDATE', Description: 'Cập nhật lương', CreatedAt: new Date() }]];
    }
    return [{ insertId: 1, affectedRows: 1 }];
  };

  try {
    // 1. Xem danh sách nhân viên
    const staffRes = await requestApp('GET', '/api/staff', { token: ADMIN_TOKEN });
    assert.equal(staffRes.status, 200);

    // 2. Thêm IP Wi-Fi nhà hàng
    const wifiRes = await requestApp('POST', '/api/attendance/wifi-ips', {
      token: ADMIN_TOKEN,
      body: { ipAddress: '14.161.22.33', label: 'Wi-Fi Tầng 1' },
    });
    assert.ok([200, 201].includes(wifiRes.status));

    // 3. Duyệt phiếu yêu cầu nhập kho của Bếp
    const reviewPrRes = await requestApp('PATCH', '/api/inventory/purchase-requests/33/review', {
      token: ADMIN_TOKEN,
      body: { status: 'APPROVED', reviewNote: 'Đồng ý nhập bổ sung' },
    });
    assert.equal(reviewPrRes.status, 200);

    // 4. Cập nhật công thức tính lương & chốt thưởng nhân viên
    const ruleRes = await requestApp('PUT', '/api/payroll/rules', {
      token: ADMIN_TOKEN,
      body: { rules: [{ roleCode: 'Waiter', hourlyRate: 38000, allowancePerShift: 25000, standardDailyHours: 6, overtimeMultiplier: 1.5 }] },
    });
    assert.equal(ruleRes.status, 200);

    const adjRes = await requestApp('PUT', '/api/payroll/adjustments/2', {
      token: ADMIN_TOKEN,
      body: { yearMonth: '2026-12', bonus: 300000, deduction: 0, note: 'Thưởng KPI', status: 'FINALIZED' },
    });
    assert.equal(adjRes.status, 200);

    // 5. Xem Báo cáo Lợi nhuận ròng & Nhật ký hoạt động
    const plRes = await requestApp('GET', '/api/reports/profit-loss', { token: ADMIN_TOKEN });
    assert.equal(plRes.status, 200);

    const logRes = await requestApp('GET', '/api/activity-logs', { token: ADMIN_TOKEN });
    assert.equal(logRes.status, 200);
  } finally {
    pool.execute = origExec;
    pool.getConnection = origGetConn;
  }
});

// ============================================================================
// TC-19: ĐĂNG KÝ CA TUẦN, DUYỆT CA, CHECK-OUT & QUẢN LÝ DUYỆT/ĐIỀU CHỈNH CHẤM CÔNG
// ============================================================================
test('TC-19 [Đăng ký ca & Chấm công đầy đủ]: Đăng ký ca, duyệt phân khu, check-out & quản lý duyệt/sửa giờ công', async () => {
  const origExec = pool.execute;
  const origGetConn = pool.getConnection;

  pool.getConnection = async () => ({
    beginTransaction: async () => {},
    commit: async () => {},
    rollback: async () => {},
    release: () => {},
    execute: async (sql) => {
      if (sql.includes('FROM work_shift')) return [[{ ShiftID: 1, Code: 'CA_PV_TOI', Name: 'Ca Tối' }]];
      if (sql.includes('FROM staff_shift_registration')) return [[]];
      if (sql.includes('INSERT INTO staff_shift_registration')) return [{ insertId: 88 }];
      return [{ insertId: 1, affectedRows: 1 }];
    },
  });

  pool.execute = async (sql) => {
    if (sql.includes('FROM restaurant_wifi_ip')) {
      return [[{ WifiIPID: 1, IPAddress: '103.1.2.3', IsActive: 1 }]];
    }
    if (sql.includes('FROM attendance') && sql.includes('CheckOutTime IS NULL')) {
      return [[{
        AttendanceID: 77, StaffID: 2, WorkDate: '2026-12-11',
        CheckInTime: new Date(Date.now() - 6 * 3600000), CheckOutTime: null, Status: 'PENDING',
      }]];
    }
    if (sql.includes('FROM attendance') && sql.includes('AttendanceID = ?')) {
      return [[{
        AttendanceID: 77, StaffID: 2, WorkDate: '2026-12-11',
        CheckInTime: '2026-12-11 16:30:00', CheckOutTime: '2026-12-11 23:00:00', TotalMinutes: 390, Status: 'PENDING',
      }]];
    }
    if (sql.includes('COUNT(*) AS cnt') && sql.includes('staff_shift_registration')) {
      return [[{ cnt: 0 }]];
    }
    if (sql.includes('FROM staff_shift_registration')) {
      return [[{ RegistrationID: 88, StaffID: 2, ShiftID: 1, WorkDate: '2026-12-14', WorkDateStr: '2026-12-14', RoleCode: 'Waiter', Status: 'PENDING' }]];
    }
    if (sql.includes('FROM area WHERE AreaID')) {
      return [[{ AreaID: 1, Name: 'Khu vực thường', MaxStaff: 4 }]];
    }
    if (/^\s*SELECT/i.test(sql)) return [[]];
    return [{ insertId: 77, affectedRows: 1 }];
  };

  try {
    // 1. Nhân viên Check-out đúng IP Wi-Fi
    const checkOutRes = await requestApp('POST', '/api/attendance/check-out', {
      token: WAITER_TOKEN,
      headers: { 'x-forwarded-for': '103.1.2.3' },
      body: {},
    });
    assert.equal(checkOutRes.status, 200);

    // 2. Quản lý duyệt phân công khu vực cho đăng ký ca #88
    const assignRes = await requestApp('PATCH', '/api/attendance/registrations/88/assign', {
      token: ADMIN_TOKEN,
      body: { status: 'APPROVED', assignedAreaId: 1 },
    });
    assert.equal(assignRes.status, 200);

    // 3. Quản lý duyệt chấm công #77 -> CONFIRMED
    const reviewAttRes = await requestApp('PATCH', '/api/attendance/77/review', {
      token: ADMIN_TOKEN,
      body: { status: 'CONFIRMED', note: 'Đủ giờ ca tối' },
    });
    assert.equal(reviewAttRes.status, 200);

    // 4. Quản lý điều chỉnh giờ công #77 (có lý do)
    const adjustAttRes = await requestApp('PUT', '/api/attendance/77/adjust', {
      token: ADMIN_TOKEN,
      body: { checkInTime: '2026-12-11 16:30:00', checkOutTime: '2026-12-11 23:30:00', reason: 'Hỗ trợ dọn bàn trễ' },
    });
    assert.equal(adjustAttRes.status, 200);
  } finally {
    pool.execute = origExec;
    pool.getConnection = origGetConn;
  }
});

// ============================================================================
// TC-20: THÊM / SỬA / XÓA (CRUD) CỦA QUẢN LÝ NHÀ HÀNG TRÊN CÁC PHÂN HỆ
// ============================================================================
test('TC-20 [CRUD Quản lý]: Thêm/Sửa/Xóa Nhân viên, Bàn, Món ăn, Tùy chọn, Khuyến mãi, Kho & Dụng cụ', async () => {
  const origExec = pool.execute;
  const origGetConn = pool.getConnection;
  pool.getConnection = async () => ({
    beginTransaction: async () => {},
    commit: async () => {},
    rollback: async () => {},
    release: () => {},
    execute: async (sql) => {
      if (sql.includes('COUNT(*) AS cnt')) return [[{ cnt: 0 }]];
      if (/^\s*SELECT/i.test(sql)) return [[]];
      return [{ insertId: 99, affectedRows: 1 }];
    },
  });
  pool.execute = async (sql) => {
    if (sql.includes('INFORMATION_SCHEMA.COLUMNS')) {
      return [[{ COLUMN_NAME: 'CategoryName' }, { COLUMN_NAME: 'UnitCode' }, { COLUMN_NAME: 'UnitName' }, { COLUMN_NAME: 'GroupType' }]];
    }
    if (sql.includes('COUNT(*) AS cnt')) return [[{ cnt: 0 }]];
    if (sql.includes('FROM role')) return [[{ RoleID: 2, RoleCode: 'Waiter' }]];
    if (sql.includes('FROM staff') && sql.includes('Username = ?')) return [[]];
    if (sql.includes('FROM staff')) {
      return [[{ StaffID: 12, FullName: 'Trần Văn Mới', Username: 'waiter_new', RoleID: 2, Status: 1 }]];
    }
    if (sql.includes('FROM `table`')) return [[{ TableID: 15, TableName: 'Bàn VIP 99', TableStatus: 0 }]];
    if (sql.includes('FROM session') && sql.includes('Status IN')) return [[]];
    if (sql.includes('FROM ingredient')) return [[{ IngredientID: 99, Code: 'NL-TEST', Name: 'Bò Wagyu', ActualStock: 5000, ReservedStock: 0 }]];
    if (sql.includes('FROM restaurant_asset')) return [[{ AssetID: 20, AssetCode: 'DC-NEW', Name: 'Kẹp gắp mới' }]];
    if (/^\s*SELECT/i.test(sql)) return [[]];
    return [{ insertId: 99, affectedRows: 1 }];
  };

  try {
    // 1. Nhân viên: Thêm -> Sửa -> Khóa tài khoản
    const addStaff = await requestApp('POST', '/api/staff', {
      token: ADMIN_TOKEN,
      body: { fullName: 'Trần Văn Mới', phone: '0909123456', email: 'moi@bbqhuybao.vn', username: 'waiter_new', password: '123456', roleCode: 'Waiter' },
    });
    assert.ok([200, 201].includes(addStaff.status));

    const editStaff = await requestApp('PUT', '/api/staff/12', {
      token: ADMIN_TOKEN,
      body: { fullName: 'Trần Văn Mới (Updated)', phone: '0909123457', roleCode: 'Waiter' },
    });
    assert.equal(editStaff.status, 200);

    const toggleStaff = await requestApp('PATCH', '/api/staff/12/status', {
      token: ADMIN_TOKEN,
      body: { status: 0 },
    });
    assert.equal(toggleStaff.status, 200);

    // 2. Bàn: Thêm -> Sửa -> Xóa
    const addTable = await requestApp('POST', '/api/tables', {
      token: ADMIN_TOKEN,
      body: { areaId: 1, name: 'Bàn VIP 99', capacity: 6 },
    });
    assert.ok([200, 201].includes(addTable.status));

    const editTable = await requestApp('PUT', '/api/tables/15', {
      token: ADMIN_TOKEN,
      body: { name: 'Bàn VIP 99A', capacity: 8, areaId: 1 },
    });
    assert.equal(editTable.status, 200);

    const delTable = await requestApp('DELETE', '/api/tables/15', { token: ADMIN_TOKEN });
    assert.equal(delTable.status, 200);

    // 3. Nhóm tùy chọn: Thêm -> Xóa
    const addOpt = await requestApp('POST', '/api/options/groups', {
      token: ADMIN_TOKEN,
      body: { name: 'Độ chín', selectionType: 'SINGLE', isRequired: false, minSelect: 0, maxSelect: 1 },
    });
    assert.ok([200, 201].includes(addOpt.status));

    const delOpt = await requestApp('DELETE', '/api/options/groups/99', { token: ADMIN_TOKEN });
    assert.equal(delOpt.status, 200);

    // 4. Món ăn & Khuyến mãi & Nguyên liệu & Dụng cụ
    const addItem = await requestApp('POST', '/api/menu/items', {
      token: ADMIN_TOKEN,
      body: { categoryId: 1, name: 'Sườn bò Wagyu', basePrice: 299000 },
    });
    assert.ok([200, 201].includes(addItem.status));

    const addPromo = await requestApp('POST', '/api/promotions', {
      token: ADMIN_TOKEN,
      body: { name: 'Giảm 15% cuối tuần', discountType: 'PERCENT', discountValue: 15, scope: 'BILL', startDate: '2026-01-01', endDate: '2026-12-31' },
    });
    assert.ok([200, 201].includes(addPromo.status));

    const addIng = await requestApp('POST', '/api/inventory/ingredients', {
      token: ADMIN_TOKEN,
      body: { categoryId: 1, unitId: 1, code: 'NL-WAGYU', name: 'Thịt bò Wagyu', actualStock: 5000, minStock: 1000, costPerUnit: 850 },
    });
    assert.ok([200, 201].includes(addIng.status));

    const addAsset = await requestApp('POST', '/api/assets', {
      token: ADMIN_TOKEN,
      body: { categoryId: 1, assetCode: 'DC-KEP-99', name: 'Kẹp gắp vàng', unit: 'Cái', totalQuantity: 20, unitValue: 50000 },
    });
    assert.ok([200, 201].includes(addAsset.status));
  } finally {
    pool.execute = origExec;
    pool.getConnection = origGetConn;
  }
});

// ============================================================================
// TC-21: GỘP BÀN THÀNH CÔNG BỞI NHÂN VIÊN PHỤC VỤ (TRANSACTION)
// ============================================================================
test('TC-21 [Phục vụ: Gộp bàn]: Gộp 2 phiên bàn thành công (không còn Tách bàn)', async () => {
  const origExec = pool.execute;
  const origGetConn = pool.getConnection;

  pool.getConnection = async () => ({
    beginTransaction: async () => {},
    commit: async () => {},
    rollback: async () => {},
    release: () => {},
    execute: async (sql, params) => {
      if (sql.includes('FROM session') && sql.includes('FOR UPDATE')) {
        const id = Array.isArray(params) ? params[0] : 10;
        if (Number(id) === 11) {
          return [[{ SessionID: 11, RestaurantID: 1, TableID: 2, TableName: 'Bàn 02', Status: SESSION_STATUS.OPEN, SessionToken: 'tok-2' }]];
        }
        return [[{ SessionID: 10, RestaurantID: 1, TableID: 1, TableName: 'Bàn 01', Status: SESSION_STATUS.OPEN, SessionToken: 'tok-1' }]];
      }
      if (/^\s*SELECT/i.test(sql)) return [[]];
      return [{ insertId: 1, affectedRows: 1 }];
    },
  });

  pool.execute = async () => [[]];

  try {
    // Gộp phiên #11 vào phiên #10
    const mergeRes = await requestApp('POST', '/api/sessions/merge', {
      token: WAITER_TOKEN,
      body: { sourceSessionIds: [11], targetSessionId: 10, reason: 'Nhóm bạn ngồi chung' },
    });
    assert.equal(mergeRes.status, 200);
  } finally {
    pool.execute = origExec;
    pool.getConnection = origGetConn;
  }
});

// ============================================================================
// TC-22: KHÁCH HÀNG QUÉT QR, THAM GIA PHIÊN & TẠM TÍNH BILL KÈM KHUYẾN MÃI
// ============================================================================
test('TC-22 [Khách hàng: QR Scan, Join & Preview Bill]: Quét QR bàn, join phiên & xem tạm tính khuyến mãi', async () => {
  const origExec = pool.execute;
  pool.execute = async (sql) => {
    if (sql.includes('FROM `table` t') || sql.includes('FROM `table`')) {
      return [[{ TableID: 1, RestaurantID: 1, AreaID: 1, TableName: 'Bàn 01', QRCode: 'QR-BAN-01', TableStatus: 1, IsActive: 1, AreaName: 'Khu vực thường' }]];
    }
    if (sql.includes('FROM session')) {
      return [[{ SessionID: 10, RestaurantID: 1, TableID: 1, TableName: 'Bàn 01', SessionToken: 'tok-123', Status: SESSION_STATUS.OPEN, JoinCode: 'JOIN12' }]];
    }
    if (sql.includes('FROM orderline')) {
      return [[{ OrderLineID: 202, OrderID: 101, MenuItemID: 1, MenuItemName: 'Ba chỉ bò Mỹ', CategoryID: 1, Quantity: 2, UnitPrice: 195000, LineTotal: 390000, Status: 4 }]];
    }
    if (sql.includes('FROM promotion')) {
      return [[{ PromotionID: 1, Name: 'Giảm 10%', DiscountType: 'PERCENT', DiscountValue: 10, Scope: 'BILL', MinOrderAmount: 0, IsActive: 1 }]];
    }
    if (/^\s*SELECT/i.test(sql)) return [[]];
    return [{ insertId: 5, affectedRows: 1 }];
  };

  try {
    // 1. Quét QR bàn
    const qrRes = await requestApp('POST', '/api/sessions/qr-scan', {
      body: { qrCode: 'QR-BAN-01', guestName: 'Anh Huy' },
    });
    assert.ok([200, 201].includes(qrRes.status));

    // 2. Người thứ 2 join bàn với mã tham gia JoinCode 6 ký tự
    const joinRes = await requestApp('POST', '/api/sessions/join', {
      body: { sessionCode: 'JOIN12', guestName: 'Chị Lan', guestCount: 2 },
    });
    assert.ok([200, 201].includes(joinRes.status));

    // 3. Khách xem tạm tính hóa đơn kèm khuyến mãi
    const previewRes = await requestApp('POST', '/api/payments/customer/preview', {
      body: { sessionToken: 'tok-123', promotionId: 1 },
    });
    assert.equal(previewRes.status, 200);
  } finally {
    pool.execute = origExec;
  }
});

// ============================================================================
// TC-23: TRANH CHẤP ĐỒNG THỜI — 2 BÀN ĐẶT CÙNG 1 MÓN KHI CHỈ ĐỦ NGUYÊN LIỆU 1 BÀN
// ============================================================================
test('TC-23 [Concurrency Race Condition]: 2 bàn đặt cùng lúc món chỉ còn đủ nguyên liệu 1 phần -> 1 thành công, 1 chặn 409 & tự khóa món', async () => {
  const origExec = pool.execute;
  const origGetConn = pool.getConnection;

  // Trạng thái kho chia sẻ giữa 2 transaction đồng thời: chỉ còn đúng 200g thịt bò (đủ 1 phần)
  const sharedDb = {
    actualStock: 200,
    reservedStock: 0,
    isAvailable: 1,
    nextOrderId: 500,
    nextLineId: 900,
    locked: false,
    waitQueue: [],
  };

  const acquireRowLock = () => new Promise((resolve) => {
    if (!sharedDb.locked) {
      sharedDb.locked = true;
      resolve();
    } else {
      sharedDb.waitQueue.push(resolve);
    }
  });
  const releaseRowLock = () => {
    if (sharedDb.waitQueue.length > 0) {
      const next = sharedDb.waitQueue.shift();
      next();
    } else {
      sharedDb.locked = false;
    }
  };

  pool.getConnection = async () => {
    let holdsLock = false;
    let pendingReserved = null;
    let pendingIsAvailable = null;

    return {
      beginTransaction: async () => {},
      commit: async () => {
        if (pendingReserved !== null) sharedDb.reservedStock = pendingReserved;
        if (pendingIsAvailable !== null) sharedDb.isAvailable = pendingIsAvailable;
        if (holdsLock) { holdsLock = false; releaseRowLock(); }
      },
      rollback: async () => {
        pendingReserved = null;
        pendingIsAvailable = null;
        if (holdsLock) { holdsLock = false; releaseRowLock(); }
      },
      release: () => {
        if (holdsLock) { holdsLock = false; releaseRowLock(); }
      },
      execute: async (sql, params) => {
        if (sql.includes('FROM menuitem WHERE MenuItemID = ? FOR UPDATE')) {
          return [[{ StockQuantity: null, IsAvailable: sharedDb.isAvailable, Name: 'Ba chỉ bò Mỹ' }]];
        }
        if (sql.includes('INSERT INTO `order`')) {
          sharedDb.nextOrderId += 1;
          return [{ insertId: sharedDb.nextOrderId }];
        }
        if (sql.includes('INSERT INTO orderline') && !sql.includes('orderline_option')) {
          sharedDb.nextLineId += 1;
          return [{ insertId: sharedDb.nextLineId }];
        }
        if (sql.includes('FROM recipe_ingredient') && !sql.includes('INNER JOIN menuitem')) {
          return [[{ IngredientID: 1, QuantityRequired: 200 }]];
        }
        if (sql.includes('FROM ingredient WHERE IngredientID = ? FOR UPDATE')) {
          await acquireRowLock();
          holdsLock = true;
          return [[{ IngredientID: 1, Name: 'Thịt ba chỉ bò Mỹ', ActualStock: sharedDb.actualStock, ReservedStock: sharedDb.reservedStock, MinStock: 50 }]];
        }
        if (sql.includes('UPDATE ingredient SET ReservedStock = ?')) {
          pendingReserved = params[0];
          return [{ affectedRows: 1 }];
        }
        if (sql.includes('INNER JOIN menuitem m ON m.MenuItemID = ri.MenuItemID')) {
          return [[{ MenuItemID: 1 }]];
        }
        if (sql.includes('UPDATE menuitem SET IsAvailable = 0')) {
          pendingIsAvailable = 0;
          return [{ affectedRows: 1 }];
        }
        if (/^\s*SELECT/i.test(sql)) return [[]];
        return [{ insertId: 1, affectedRows: 1 }];
      },
    };
  };

  pool.execute = async (sql, params) => {
    if (sql.includes('INFORMATION_SCHEMA.COLUMNS')) {
      return [[{ COLUMN_NAME: 'CategoryName' }, { COLUMN_NAME: 'UnitCode' }, { COLUMN_NAME: 'UnitName' }, { COLUMN_NAME: 'MenuItemID' }]];
    }
    if (sql.includes('FROM session s')) {
      const tok = params?.[0];
      return [[{
        SessionID: tok === 'tok-ban-1' ? 10 : 11,
        RestaurantID: 1,
        TableID: tok === 'tok-ban-1' ? 1 : 2,
        TableName: tok === 'tok-ban-1' ? 'Bàn 01' : 'Bàn 02',
        Status: SESSION_STATUS.OPEN,
        SessionToken: tok,
      }]];
    }
    if (sql.includes('FROM menuitem m') && sql.includes('WHERE m.MenuItemID = ?')) {
      return [[{ MenuItemID: 1, Name: 'Ba chỉ bò Mỹ', BasePrice: 120000, IsActive: 1, IsAvailable: 1, IsWeightBased: 0, MissingIngredientCount: 0 }]];
    }
    if (sql.includes('FROM `order` o')) {
      return [[{ OrderID: 501, OrderNumber: 'ORD-501', Status: 0, SessionID: 10, SessionToken: 'tok-ban-1' }]];
    }
    if (sql.includes('WHERE ol.OrderID = ?')) {
      return [[{ OrderLineID: 901, MenuItemID: 1, MenuItemName: 'Ba chỉ bò Mỹ', Quantity: 1, BaseUnitPrice: 120000, OptionsTotalPrice: 0, UnitPrice: 120000, LineTotal: 120000, Status: 0 }]];
    }
    if (/^\s*SELECT/i.test(sql)) return [[]];
    return [{ affectedRows: 1 }];
  };

  try {
    // Hai bàn (Bàn 01 và Bàn 02) gọi cùng 1 món tại cùng thời điểm
    const [r1, r2] = await Promise.allSettled([
      orderService.placeOrder({ sessionToken: 'tok-ban-1', participantId: 1, items: [{ menuItemId: 1, quantity: 1 }] }),
      orderService.placeOrder({ sessionToken: 'tok-ban-2', participantId: 2, items: [{ menuItemId: 1, quantity: 1 }] }),
    ]);

    const fulfilled = [r1, r2].filter((r) => r.status === 'fulfilled');
    const rejected = [r1, r2].filter((r) => r.status === 'rejected');

    assert.equal(fulfilled.length, 1, 'Chỉ đúng 1 bàn đặt thành công');
    assert.equal(rejected.length, 1, 'Bàn còn lại phải bị chặn');
    assert.equal(rejected[0].reason.statusCode, 409, 'Bàn còn lại nhận lỗi 409 Conflict');
    assert.equal(sharedDb.reservedStock, 200, 'Chỉ giữ chỗ đúng 200g, không âm kho');
    assert.equal(sharedDb.isAvailable, 0, 'Tự động khóa món IsAvailable = 0 khi hết nguyên liệu');
  } finally {
    pool.execute = origExec;
    pool.getConnection = origGetConn;
  }
});

// ============================================================================
// TC-24: NHÓM 1 — THU HỒI JWT TỨC THÌ KHI KHÓA TÀI KHOẢN / HẠ QUYỀN NHÂN VIÊN
// ============================================================================
test('TC-24 [Nhóm 1 - JWT Revocation]: Khóa tài khoản (Status=0) hoặc hạ quyền trong DB -> JWT cũ bị chặn ngay', async () => {
  const { setStaffStatusVerifier } = require('../src/middlewares/authMiddleware');
  try {
    // 1. Tài khoản bị khóa (Status = 0)
    setStaffStatusVerifier(async () => ({
      StaffID: 1, RestaurantID: 1, RoleCode: 'RestaurantAdmin', Status: 0, FullName: 'Admin Locked', Username: 'admin1',
    }));
    const lockedRes = await requestApp('GET', '/api/staff', { token: ADMIN_TOKEN });
    assert.equal(lockedRes.status, 401, 'JWT của nhân viên bị khóa phải bị chặn 401 ngay');

    // 2. Tài khoản bị hạ quyền từ RestaurantAdmin -> Waiter trong DB
    setStaffStatusVerifier(async () => ({
      StaffID: 1, RestaurantID: 1, RoleCode: 'Waiter', Status: 1, FullName: 'Demoted Admin', Username: 'admin1',
    }));
    const demotedRes = await requestApp('GET', '/api/staff', { token: ADMIN_TOKEN });
    assert.equal(demotedRes.status, 403, 'JWT cũ mang role RestaurantAdmin phải bị chặn 403 sau khi hạ quyền');
  } finally {
    setStaffStatusVerifier(null);
  }
});

// ============================================================================
// TC-25: NHÓM 2 — THANH TOÁN & KDS (KHÔNG MẤT MÓN COOKING/READY KHI ĐÓNG BÀN)
// ============================================================================
test('TC-25 [Nhóm 2 - Payment & KDS]: KDS giữ món chưa phục vụ khi phiên đã đóng & previewCheckout cảnh báo unfinishedItems', async () => {
  const orderModelSrc = fs.readFileSync(path.join(__dirname, '../src/models/order.model.js'), 'utf8');
  assert.ok(
    orderModelSrc.includes('s.Status != 2 OR ol.Status IN (0, 1, 2, 4, 5)'),
    'findAllOrders phải giữ hiển thị món chưa SERVED khi phiên đã đóng'
  );

  const origExec = pool.execute;
  pool.execute = async (sql) => {
    if (sql.includes('FROM invoice i')) return [[]];
    if (sql.includes('PreferredPromotionID')) return [[]];
    if (sql.includes('VATRate') || sql.includes('FROM restaurant')) return [[{ RestaurantID: 1, VATRate: 8, ServiceFeeRate: 5 }]];
    if (sql.includes('FROM orderline ol')) {
      return [[
        { OrderLineID: 1, MenuItemID: 1, MenuItemName: 'Lẩu Thái', Quantity: 1, UnitPrice: 250000, Status: 4 },
        { OrderLineID: 2, MenuItemID: 2, MenuItemName: 'Pepsi', Quantity: 2, UnitPrice: 25000, Status: 6 },
      ]];
    }
    if (sql.includes('FROM promotion')) return [[]];
    return [[]];
  };

  try {
    const previewRes = await requestApp('GET', '/api/payments/preview?sessionId=10', { token: CASHIER_TOKEN });
    assert.equal(previewRes.status, 200);
    assert.equal(previewRes.data.data.unfinishedItemsCount, 1);
    assert.equal(previewRes.data.data.unfinishedItems[0].menuItemName, 'Lẩu Thái');
  } finally {
    pool.execute = origExec;
  }
});

// ============================================================================
// TC-26: NHÓM 3 — CHUẨN HÓA LẤY IP CHỐNG GIẢ MẠO HEADER X-FORWARDED-FOR
// ============================================================================
test('TC-26 [Nhóm 3 - IP Security]: extractClientIp dùng req.ip, bỏ qua header x-forwarded-for giả mạo', () => {
  const { extractClientIp } = require('../src/utils/requestContext');
  const fakeReq = {
    ip: '14.161.10.20',
    headers: { 'x-forwarded-for': '127.0.0.1, 10.0.0.1' },
  };
  assert.equal(extractClientIp(fakeReq), '14.161.10.20');
});

// ============================================================================
// TC-27: NHÓM 4 — BÁO CÁO LỢI NHUẬN P&L CHỈ CỘNG LƯƠNG FINALIZED/PAID
// ============================================================================
test('TC-27 [Nhóm 4 - P&L Report]: Không cộng bảng lương DRAFT vào chi phí thực tế đã chốt', async () => {
  const origExec = pool.execute;
  pool.execute = async (sql) => {
    if (sql.includes('SELECT COUNT(*) AS cnt FROM attendance')) return [[{ cnt: 1 }]];
    if (sql.includes('FROM invoice i')) {
      return [[{ invoiceCount: 2, subTotal: 1000000, vatAmount: 80000, serviceFeeAmount: 50000, discountAmount: 0, totalRevenue: 1130000 }]];
    }
    if (sql.includes('FROM inventory_transaction t')) {
      return [[{ ingredientCost: 300000, wastageCost: 20000 }]];
    }
    if (sql.includes('FROM asset_maintenance')) {
      return [[{ maintenanceCost: 10000 }]];
    }
    if (sql.includes('FROM payroll_rule')) {
      return [[{ RuleID: 1, RoleCode: 'Waiter', HourlyRate: 35000, AllowancePerShift: 25000, StandardDailyHours: 6, OvertimeMultiplier: 1.5 }]];
    }
    if (sql.includes('FROM staff s') && sql.includes('INNER JOIN role rl')) {
      return [[
        { StaffID: 2, FullName: 'NV Finalized', Username: 'w1', RoleCode: 'Waiter', RoleName: 'Phục vụ' },
        { StaffID: 3, FullName: 'NV Draft', Username: 'w2', RoleCode: 'Waiter', RoleName: 'Phục vụ' },
      ]];
    }
    if (sql.includes('FROM attendance a')) {
      return [[
        { StaffID: 2, WorkDate: '2026-12-09', TotalMinutes: 360, Status: 'CONFIRMED' },
        { StaffID: 3, WorkDate: '2026-12-09', TotalMinutes: 360, Status: 'CONFIRMED' },
      ]];
    }
    if (sql.includes('FROM staff_payroll_adjustment')) {
      return [[
        { StaffID: 2, YearMonth: '2026-12', Bonus: 0, Deduction: 0, Status: 'FINALIZED' },
        { StaffID: 3, YearMonth: '2026-12', Bonus: 0, Deduction: 0, Status: 'DRAFT' },
      ]];
    }
    return [[]];
  };

  try {
    const plRes = await requestApp('GET', '/api/reports/profit-loss?month=2026-12', { token: ADMIN_TOKEN });
    assert.equal(plRes.status, 200);
    // 6h * 35.000 + 25.000 = 235.000đ cho mỗi người -> chỉ tính 235.000đ của NV FINALIZED
    assert.equal(plRes.data.data.payrollCost, 235000);
    assert.equal(plRes.data.data.draftPayrollCost, 235000);
    assert.equal(plRes.data.data.netProfit, 1130000 - (300000 + 20000 + 235000 + 10000));
  } finally {
    pool.execute = origExec;
  }
});
