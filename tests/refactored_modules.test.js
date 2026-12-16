'use strict';

const { describe, it, before, after } = require('node:test');
const assert = require('node:assert/strict');
const http = require('node:http');
const jwt = require('jsonwebtoken');

process.env.NODE_ENV = 'test';
process.env.USE_REAL_DB = 'false';
process.env.JWT_SECRET = process.env.JWT_SECRET || 'test_jwt_secret_refactored_modules';

const app = require('../src/app');
const { pool } = require('../src/config/db');
const activityLogService = require('../src/services/activityLog.service');
const inventoryService = require('../src/services/inventory.service');
const attendanceService = require('../src/services/attendance.service');

const ADMIN_TOKEN = jwt.sign(
  { staffId: 1, restaurantId: 1, roleCode: 'RestaurantAdmin', fullName: 'Admin', username: 'admin' },
  process.env.JWT_SECRET,
  { expiresIn: '2h' }
);
const WAITER_TOKEN = jwt.sign(
  { staffId: 2, restaurantId: 1, roleCode: 'Waiter', fullName: 'Phục vụ', username: 'waiter1' },
  process.env.JWT_SECRET,
  { expiresIn: '2h' }
);
const KITCHEN_TOKEN = jwt.sign(
  { staffId: 4, restaurantId: 1, roleCode: 'Kitchen', fullName: 'Bếp', username: 'kitchen1' },
  process.env.JWT_SECRET,
  { expiresIn: '2h' }
);

let server;
let baseUrl;

const reqApi = async (method, path, { token = null, body = null } = {}) => {
  const headers = { 'Content-Type': 'application/json' };
  if (token) headers.Authorization = `Bearer ${token}`;
  const res = await fetch(`${baseUrl}${path}`, {
    method,
    headers,
    body: body ? JSON.stringify(body) : undefined,
  });
  let data = null;
  try {
    data = await res.json();
  } catch {
    data = null;
  }
  return { status: res.status, data };
};

describe('Refactored 4-Layer Modules (Route -> Controller -> Service -> Model) Full Tests', () => {
  before(async () => {
    activityLogService.setTestWriter(async () => {});
    server = http.createServer(app);
    await new Promise((resolve) => {
      server.listen(0, '127.0.0.1', () => {
        baseUrl = `http://127.0.0.1:${server.address().port}`;
        resolve();
      });
    });
  });

  after(async () => {
    activityLogService.setTestWriter(null);
    server.closeAllConnections?.();
    await new Promise((resolve) => server.close(() => resolve()));
  });

  it('1. [restaurant] Public brand, GET/PUT cấu hình, hỗ trợ logo Base64 > 150KB và validate VAT 0-100%', async () => {
    const origExec = pool.execute;
    pool.execute = async (sql) => {
      if (sql.includes('INFORMATION_SCHEMA.COLUMNS')) {
        return [[
          { COLUMN_NAME: 'ClosingHour', DATA_TYPE: 'time' },
          { COLUMN_NAME: 'KitchenCloseHour', DATA_TYPE: 'time' },
          { COLUMN_NAME: 'Logo', DATA_TYPE: 'mediumtext' },
        ]];
      }
      if (sql.includes('SELECT Name, Logo, Description FROM restaurant')) {
        return [[{ Name: 'BBQ HUY BẢO', Logo: null, Description: 'Lẩu & Nướng' }]];
      }
      if (sql.includes('FROM restaurant WHERE RestaurantID = ?')) {
        return [[{
          RestaurantID: 1, Name: 'BBQ HUY BẢO', Logo: null, Description: 'Desc',
          Address: 'TP.HCM', Phone: '0909', TaxCode: '0123',
          BussinessStartHour: '17:00:00', ClosingHour: '01:00:00', KitchenCloseHour: '23:00:00',
          VATRate: 8, ServiceFeeRate: 5, Status: 1,
        }]];
      }
      return [{ affectedRows: 1 }];
    };

    try {
      const pub = await reqApi('GET', '/api/restaurant/public-brand');
      assert.equal(pub.status, 200);
      assert.equal(pub.data.data.Name, 'BBQ HUY BẢO');

      const info = await reqApi('GET', '/api/restaurant', { token: WAITER_TOKEN });
      assert.equal(info.status, 200);
      assert.equal(info.data.data.StartHour, '17:00');
      assert.equal(info.data.data.EndHour, '01:00');

      // Validate VAT > 100 -> 400
      const badVat = await reqApi('PUT', '/api/restaurant', {
        token: ADMIN_TOKEN,
        body: { vatRate: 150 },
      });
      assert.equal(badVat.status, 400);

      // Logo Base64 > 150KB phải vượt qua limit 5mb thành công (không 413)
      const largeLogo = `data:image/png;base64,${'A'.repeat(180000)}`;
      const okUpdate = await reqApi('PUT', '/api/restaurant', {
        token: ADMIN_TOKEN,
        body: { name: 'BBQ HUY BẢO PRO', logo: largeLogo, vatRate: 10, serviceFeeRate: 5 },
      });
      assert.equal(okUpdate.status, 200);
    } finally {
      pool.execute = origExec;
    }
  });

  it('2. [option] Full CRUD option groups/values + validate selectionType, min<=max và extraPrice>=0', async () => {
    const origExec = pool.execute;
    pool.execute = async (sql) => {
      if (sql.includes('FROM option_group')) {
        return [[{ OptionGroupID: 1, Name: 'Size', SelectionType: 'SINGLE', IsRequired: 1, MinSelect: 1, MaxSelect: 1, IsActive: 1 }]];
      }
      if (sql.includes('FROM option_value')) {
        return [[{ OptionValueID: 10, OptionGroupID: 1, Name: 'Size L', ExtraPrice: 30000, IsActive: 1, SortOrder: 1 }]];
      }
      return [{ insertId: 15, affectedRows: 1 }];
    };

    try {
      const list = await reqApi('GET', '/api/options/groups', { token: WAITER_TOKEN });
      assert.equal(list.status, 200);
      assert.equal(list.data.data[0].values[0].extraPrice, 30000);

      const badType = await reqApi('POST', '/api/options/groups', {
        token: ADMIN_TOKEN,
        body: { name: 'Topping', selectionType: 'INVALID' },
      });
      assert.equal(badType.status, 400);

      const badRange = await reqApi('POST', '/api/options/groups', {
        token: ADMIN_TOKEN,
        body: { name: 'Topping', selectionType: 'MULTIPLE', minSelect: 3, maxSelect: 1 },
      });
      assert.equal(badRange.status, 400);

      const okGroup = await reqApi('POST', '/api/options/groups', {
        token: ADMIN_TOKEN,
        body: { name: 'Topping', selectionType: 'MULTIPLE', minSelect: 0, maxSelect: 3 },
      });
      assert.equal(okGroup.status, 201);

      const updGroup = await reqApi('PUT', '/api/options/groups/1', {
        token: ADMIN_TOKEN,
        body: { name: 'Size Mới', selectionType: 'SINGLE' },
      });
      assert.equal(updGroup.status, 200);

      const delGroup = await reqApi('DELETE', '/api/options/groups/1', { token: ADMIN_TOKEN });
      assert.equal(delGroup.status, 200);

      const badPrice = await reqApi('POST', '/api/options/values', {
        token: ADMIN_TOKEN,
        body: { optionGroupId: 1, name: 'Phô mai', extraPrice: -5000 },
      });
      assert.equal(badPrice.status, 400);

      const okVal = await reqApi('POST', '/api/options/values', {
        token: ADMIN_TOKEN,
        body: { optionGroupId: 1, name: 'Phô mai', extraPrice: 15000 },
      });
      assert.equal(okVal.status, 201);

      const updVal = await reqApi('PUT', '/api/options/values/10', {
        token: ADMIN_TOKEN,
        body: { extraPrice: 20000 },
      });
      assert.equal(updVal.status, 200);

      const delVal = await reqApi('DELETE', '/api/options/values/10', { token: ADMIN_TOKEN });
      assert.equal(delVal.status, 200);
    } finally {
      pool.execute = origExec;
    }
  });

  it('3. [asset] Validate txType, giới hạn DAMAGE không vượt TotalQuantity, và CRUD bảo trì', async () => {
    const origExec = pool.execute;
    const origGetConn = pool.getConnection;
    let lastUpdatedQty = null;

    pool.execute = async (sql) => {
      if (sql.includes('INFORMATION_SCHEMA.COLUMNS')) {
        return [[{ COLUMN_NAME: 'CategoryName' }, { COLUMN_NAME: 'GroupType' }]];
      }
      if (sql.includes('FROM restaurant_asset')) {
        return [[{ AssetID: 1, Name: 'Vỉ nướng gang', TotalQuantity: 10, AvailableQuantity: 8, BrokenQuantity: 2 }]];
      }
      if (sql.includes('FROM asset_transaction')) return [[]];
      if (sql.includes('FROM asset_maintenance')) return [[]];
      return [{ insertId: 5, affectedRows: 1 }];
    };

    pool.getConnection = async () => ({
      beginTransaction: async () => {},
      commit: async () => {},
      rollback: async () => {},
      release: () => {},
      execute: async (sql, params) => {
        if (sql.includes('FOR UPDATE')) {
          return [[{ AssetID: 1, Name: 'Vỉ nướng gang', TotalQuantity: 10, AvailableQuantity: 5, BrokenQuantity: 2 }]];
        }
        if (sql.includes('UPDATE restaurant_asset SET TotalQuantity')) {
          lastUpdatedQty = { total: params[0], avail: params[1], broken: params[2] };
        }
        return [{ insertId: 9, affectedRows: 1 }];
      },
    });

    try {
      const cats = await reqApi('GET', '/api/assets/categories', { token: KITCHEN_TOKEN });
      assert.equal(cats.status, 200);
      assert.equal(cats.data.data.length, 3);

      const badTx = await reqApi('POST', '/api/assets/1/transaction', {
        token: ADMIN_TOKEN,
        body: { txType: 'HACKED_TYPE', quantity: 2 },
      });
      assert.equal(badTx.status, 400);

      // Báo hỏng 50 cái khi tổng chỉ có 10 (đã hỏng 2) -> broken chỉ tăng tối đa lên 10 (<= total)
      const dmg = await reqApi('POST', '/api/assets/1/transaction', {
        token: ADMIN_TOKEN,
        body: { txType: 'DAMAGE', quantity: 50 },
      });
      assert.equal(dmg.status, 200);
      assert.equal(lastUpdatedQty.broken, 10);
      assert.equal(lastUpdatedQty.avail, 0);

      const badMaint = await reqApi('PATCH', '/api/assets/maintenance/1', {
        token: ADMIN_TOKEN,
        body: { status: 'INVALID_STATUS' },
      });
      assert.equal(badMaint.status, 400);

      const okMaint = await reqApi('POST', '/api/assets/maintenance', {
        token: WAITER_TOKEN,
        body: { assetId: 1, quantity: 1, issueDescription: 'Lỏng tay cầm', cost: 50000 },
      });
      assert.equal(okMaint.status, 201);

      const doneMaint = await reqApi('PATCH', '/api/assets/maintenance/5', {
        token: ADMIN_TOKEN,
        body: { status: 'COMPLETED', cost: 45000 },
      });
      assert.equal(doneMaint.status, 200);
    } finally {
      pool.execute = origExec;
      pool.getConnection = origGetConn;
    }
  });

  it('4. [notification] Lấy danh sách, đánh dấu đọc 1 và đọc tất cả (chặn 401 chưa đăng nhập)', async () => {
    const origExec = pool.execute;
    pool.execute = async (sql) => {
      if (sql.includes('COUNT(*) AS unreadCount')) return [[{ unreadCount: 2 }]];
      if (sql.includes('FROM notification')) {
        return [[{
          NotificationID: 7, TargetRole: 'Waiter', TargetStaffID: null, Type: 'DISH_READY',
          Title: 'Món xong', Message: 'Ba chỉ bò xong', ReferenceType: 'OrderLine', ReferenceID: 12,
          IsRead: 0, CreatedAt: new Date(),
        }]];
      }
      return [{ affectedRows: 1 }];
    };

    try {
      const unauth = await reqApi('GET', '/api/notifications');
      assert.equal(unauth.status, 401);

      const list = await reqApi('GET', '/api/notifications', { token: WAITER_TOKEN });
      assert.equal(list.status, 200);
      assert.equal(list.data.data.unreadCount, 2);
      assert.equal(list.data.data.notifications[0].notificationId, 7);

      const readOne = await reqApi('PATCH', '/api/notifications/7/read', { token: WAITER_TOKEN });
      assert.equal(readOne.status, 200);

      const readAll = await reqApi('PATCH', '/api/notifications/read-all', { token: WAITER_TOKEN });
      assert.equal(readAll.status, 200);
    } finally {
      pool.execute = origExec;
    }
  });

  it('5. [inventory] Kiểm tra toàn bộ endpoints: meta, ingredients, stock-change, wastage, suppliers, recipes, purchase-requests', async () => {
    const origExec = pool.execute;
    const origGetConn = pool.getConnection;

    pool.execute = async (sql) => {
      if (sql.includes('INFORMATION_SCHEMA.COLUMNS')) {
        return [[
          { COLUMN_NAME: 'CategoryName' }, { COLUMN_NAME: 'UnitCode' }, { COLUMN_NAME: 'UnitName' },
          { COLUMN_NAME: 'MenuItemID' },
        ]];
      }
      if (sql.includes('SELECT COUNT(*) AS cnt FROM supplier')) return [[{ cnt: 4 }]];
      if (sql.includes('FROM supplier')) return [[{ SupplierID: 1, Name: 'NCC Bò Mỹ', IsActive: 1 }]];
      if (sql.includes('FROM ingredient i')) return [[{ IngredientID: 1, Name: 'Ba chỉ bò', ActualStock: 5000, ReservedStock: 500, AvailableStock: 4500 }]];
      if (sql.includes('FROM inventory_transaction')) return [[]];
      if (sql.includes('FROM recipe_ingredient')) return [[{ RecipeIngredientID: 1, IngredientID: 1, QuantityRequired: 200 }]];
      if (sql.includes('FROM purchase_request pr')) return [[{ RequestID: 3, RequestCode: 'YC-111', Status: 'PENDING' }]];
      if (sql.includes('FROM purchase_request_detail')) return [[{ DetailID: 1, RequestID: 3, IngredientID: 1, RequestedQuantity: 2000 }]];
      return [{ insertId: 12, affectedRows: 1 }];
    };

    pool.getConnection = async () => ({
      beginTransaction: async () => {},
      commit: async () => {},
      rollback: async () => {},
      release: () => {},
      execute: async (sql) => {
        if (sql.includes('FROM ingredient WHERE IngredientID = ? FOR UPDATE')) {
          return [[{ IngredientID: 1, Name: 'Ba chỉ bò', ActualStock: 1000, ReservedStock: 800, CostPerUnit: 250 }]];
        }
        if (sql.includes('SELECT UnitCode, ActualStock, ReservedStock FROM ingredient')) {
          return [[{ UnitCode: 'g', ActualStock: 1000, ReservedStock: 800 }]];
        }
        if (sql.includes('FROM purchase_request WHERE RequestID = ? FOR UPDATE')) {
          return [[{ RequestID: 3, RequestCode: 'YC-111', Status: 'APPROVED' }]];
        }
        if (sql.includes('FROM purchase_request_detail d INNER JOIN ingredient')) {
          return [[{ DetailID: 1, IngredientID: 1, ApprovedQuantity: 500, RequestedQuantity: 500, ActualStock: 1000, ReservedStock: 200, CostPerUnit: 250 }]];
        }
        if (sql.includes('SELECT DetailID, RequestedQuantity FROM purchase_request_detail')) {
          return [[{ DetailID: 1, RequestedQuantity: 500 }]];
        }
        return [{ insertId: 20, affectedRows: 1 }];
      },
    });

    try {
      assert.equal((await reqApi('GET', '/api/inventory/meta', { token: KITCHEN_TOKEN })).status, 200);
      assert.equal((await reqApi('GET', '/api/inventory/ingredients', { token: WAITER_TOKEN })).status, 200);
      assert.equal((await reqApi('POST', '/api/inventory/ingredients', {
        token: ADMIN_TOKEN,
        body: { categoryName: 'Thịt tươi sống', unitCode: 'g', code: 'NL99', name: 'Nạc vai bò', actualStock: 2000 },
      })).status, 201);
      assert.equal((await reqApi('PUT', '/api/inventory/ingredients/1', {
        token: ADMIN_TOKEN,
        body: { minStock: 500 },
      })).status, 200);

      // Xuất vượt tồn khả dụng (1000 - 800 = 200 < 500) -> 409
      assert.equal((await reqApi('POST', '/api/inventory/stock-change', {
        token: ADMIN_TOKEN,
        body: { ingredientId: 1, type: 'EXPORT', quantity: 500 },
      })).status, 409);

      // Nhập kho hợp lệ -> 200
      assert.equal((await reqApi('POST', '/api/inventory/stock-change', {
        token: ADMIN_TOKEN,
        body: { ingredientId: 1, type: 'IMPORT', quantity: 1000, unitCost: 260 },
      })).status, 200);

      // Báo hao hụt hợp lệ (<= 200) -> 201
      assert.equal((await reqApi('POST', '/api/inventory/wastage', {
        token: KITCHEN_TOKEN,
        body: { ingredientId: 1, quantity: 100, reason: 'Hết hạn' },
      })).status, 201);

      assert.equal((await reqApi('GET', '/api/inventory/suppliers', { token: KITCHEN_TOKEN })).status, 200);
      assert.equal((await reqApi('POST', '/api/inventory/suppliers', { token: ADMIN_TOKEN, body: { name: 'NCC Hải sản mới' } })).status, 201);
      assert.equal((await reqApi('PUT', '/api/inventory/suppliers/1', { token: ADMIN_TOKEN, body: { phone: '0909999999' } })).status, 200);
      assert.equal((await reqApi('GET', '/api/inventory/transactions', { token: ADMIN_TOKEN })).status, 200);
      assert.equal((await reqApi('GET', '/api/inventory/recipes/1', { token: KITCHEN_TOKEN })).status, 200);
      assert.equal((await reqApi('PUT', '/api/inventory/recipes/1', {
        token: ADMIN_TOKEN,
        body: { ingredients: [{ ingredientId: 1, quantityRequired: 150, unitCode: 'g' }] },
      })).status, 200);

      assert.equal((await reqApi('GET', '/api/inventory/purchase-requests', { token: KITCHEN_TOKEN })).status, 200);
      assert.equal((await reqApi('POST', '/api/inventory/purchase-requests', {
        token: KITCHEN_TOKEN,
        body: { reason: 'Thiếu bò tối nay', items: [{ ingredientId: 1, requestedQuantity: 500 }] },
      })).status, 201);
      assert.equal((await reqApi('PATCH', '/api/inventory/purchase-requests/3/review', {
        token: ADMIN_TOKEN,
        body: { status: 'APPROVED' },
      })).status, 200);
      assert.equal((await reqApi('POST', '/api/inventory/purchase-requests/3/complete', {
        token: ADMIN_TOKEN,
        body: { supplierName: 'NCC Bò Mỹ' },
      })).status, 200);
    } finally {
      pool.execute = origExec;
      pool.getConnection = origGetConn;
    }
  });

  it('6. [attendance & payroll] Kiểm tra đầy đủ Wi-Fi IP, định mức, đăng ký ca, check-in/out, duyệt/điều chỉnh và không auto-seed lương giả', async () => {
    const origExec = pool.execute;
    const origGetConn = pool.getConnection;
    const executedSqls = [];

    pool.execute = async (sql) => {
      executedSqls.push(sql);
      if (sql.includes('FROM restaurant WHERE RestaurantID = ?')) {
        return [[{ minStaffPerDay: 5, maxStaffPerDay: 12, minDaysPerWeek: 4, mondayOnly: 0, openStart: '06:00', openEnd: '12:00', forceOpen: 1 }]];
      }
      if (sql.includes('FROM restaurant_wifi_ip WHERE RestaurantID = ? AND IsActive = 1')) {
        return [[{ WifiIPID: 1, Label: 'WiFi Quán', IPAddress: '127.0.0.1' }]];
      }
      if (sql.includes('FROM restaurant_wifi_ip w')) {
        return [[{ WifiIPID: 1, Label: 'WiFi Quán', IPAddress: '127.0.0.1', IsActive: 1 }]];
      }
      if (sql.includes('FROM attendance a') && sql.includes('WHERE a.AttendanceID = ? LIMIT 1')) {
        return [[{ AttendanceID: 55, StaffID: 2, WorkDateStr: '2026-12-14', CheckInTime: '2026-12-14 16:30:00', CheckOutTime: '2026-12-14 22:30:00', StartTime: '16:30:00', EndTime: '22:30:00', Status: 'PENDING' }]];
      }
      if (sql.includes("r.Status IN ('APPROVED', 'CANCEL_REQUESTED')")) {
        const now = new Date();
        const vnDate = now.toLocaleString('sv-SE', { timeZone: 'Asia/Ho_Chi_Minh' }).split(' ')[0];
        const startStr = new Date(now.getTime() - 10 * 60000).toLocaleString('sv-SE', { timeZone: 'Asia/Ho_Chi_Minh' }).slice(11, 19);
        const endStr = new Date(now.getTime() + 4 * 3600000).toLocaleString('sv-SE', { timeZone: 'Asia/Ho_Chi_Minh' }).slice(11, 19);
        return [[{ RegistrationID: 8, AssignedAreaID: 1, ShiftID: 3, WorkDateStr: vnDate, ShiftName: 'Ca Hiện Tại', StartTime: startStr, EndTime: endStr }]];
      }
      if (sql.includes('FROM work_shift')) {
        return [[{ ShiftID: 3, Code: 'CA_PV_TOI', Name: 'Ca Tối', StartTime: '16:30:00', EndTime: '22:30:00', RoleScope: 'Service' }]];
      }
      if (sql.includes('FROM payroll_rule')) {
        return [[{ RuleID: 1, RoleCode: 'Waiter', HourlyRate: 35000, AllowancePerShift: 25000, StandardDailyHours: 6, OvertimeMultiplier: 1.5 }]];
      }
      if (sql.includes('FROM staff s') && sql.includes('INNER JOIN role rl')) {
        return [[{ StaffID: 2, FullName: 'Phục vụ', Username: 'waiter1', RoleCode: 'Waiter', RoleName: 'Phục vụ' }]];
      }
      if (sql.includes('FROM staff_shift_registration') && sql.includes('WHERE r.RegistrationID = ?')) {
        return [[{ RegistrationID: 8, StaffID: 2, ShiftID: 3, AssignedAreaID: 1, Status: 'PENDING', WorkDateStr: '2026-12-15', RoleCode: 'Waiter', StaffName: 'Phục vụ', ShiftName: 'Ca Tối' }]];
      }
      if (sql.includes("SHOW COLUMNS FROM area LIKE 'MaxStaff'")) {
        return [[{ Field: 'MaxStaff' }]];
      }
      if (sql.includes('FROM area WHERE AreaID = ?')) {
        return [[{ Name: 'Sảnh Tầng 1', MaxStaff: 4 }]];
      }
      if (sql.includes('COUNT(*) AS cnt')) {
        return [[{ cnt: 1 }]];
      }
      if (/^\s*SELECT/i.test(sql)) return [[]];
      return [{ insertId: 55, affectedRows: 1 }];
    };

    pool.getConnection = async () => ({
      beginTransaction: async () => {},
      commit: async () => {},
      rollback: async () => {},
      release: () => {},
      execute: async (sql) => {
        if (sql.includes('COUNT(DISTINCT StaffID)')) return [[{ cnt: 1 }]];
        return [{ insertId: 8, affectedRows: 1 }];
      },
    });

    try {
      assert.equal((await reqApi('GET', '/api/attendance/wifi-ips', { token: ADMIN_TOKEN })).status, 200);
      assert.equal((await reqApi('POST', '/api/attendance/wifi-ips', { token: ADMIN_TOKEN, body: { label: 'WiFi Lầu 2', ipAddress: '192.168.1.1' } })).status, 201);
      assert.equal((await reqApi('PUT', '/api/attendance/wifi-ips/1', { token: ADMIN_TOKEN, body: { label: 'WiFi Chính' } })).status, 200);
      assert.equal((await reqApi('DELETE', '/api/attendance/wifi-ips/1', { token: ADMIN_TOKEN })).status, 200);

      assert.equal((await reqApi('GET', '/api/attendance/capacity', { token: WAITER_TOKEN })).status, 200);
      assert.equal((await reqApi('PUT', '/api/attendance/capacity', { token: ADMIN_TOKEN, body: { minStaffPerDay: 4, maxStaffPerDay: 10, forceOpen: true } })).status, 200);
      assert.equal((await reqApi('GET', '/api/attendance/calendar-summary?month=2026-12', { token: WAITER_TOKEN })).status, 200);
      assert.equal((await reqApi('GET', '/api/attendance/shifts', { token: WAITER_TOKEN })).status, 200);
      assert.equal((await reqApi('GET', '/api/attendance/registrations', { token: WAITER_TOKEN })).status, 200);
      assert.equal((await reqApi('GET', '/api/attendance/my-assignment', { token: WAITER_TOKEN })).status, 200);
      assert.equal((await reqApi('GET', '/api/attendance/my', { token: WAITER_TOKEN })).status, 200);

      // Check-in từ IP hợp lệ 127.0.0.1 -> 201
      const ci = await reqApi('POST', '/api/attendance/check-in', { token: WAITER_TOKEN, body: { note: 'Vào ca' } });
      assert.equal(ci.status, 201);

      // Review & Adjust (adjust thiếu reason -> 400; đủ reason -> 200)
      assert.equal((await reqApi('PATCH', '/api/attendance/55/review', { token: ADMIN_TOKEN, body: { status: 'CONFIRMED' } })).status, 200);
      assert.equal((await reqApi('PUT', '/api/attendance/55/adjust', { token: ADMIN_TOKEN, body: { reason: 'ab' } })).status, 400);
      assert.equal((await reqApi('PUT', '/api/attendance/55/adjust', { token: ADMIN_TOKEN, body: { reason: 'Quên bấm check-out' } })).status, 200);
      assert.equal((await reqApi('GET', '/api/attendance/55/history', { token: ADMIN_TOKEN })).status, 200);
      assert.equal((await reqApi('GET', '/api/attendance', { token: ADMIN_TOKEN })).status, 200);

      // Duyệt đăng ký ca + phân khu
      assert.equal((await reqApi('PATCH', '/api/attendance/registrations/8/assign', {
        token: ADMIN_TOKEN,
        body: { status: 'APPROVED', assignedAreaId: 1 },
      })).status, 200);

      // Payroll summary khi attendance rỗng -> KHÔNG tự chèn dữ liệu chấm công giả 2026-12
      const paySummary = await reqApi('GET', '/api/payroll/summary?month=2026-12', { token: ADMIN_TOKEN });
      assert.equal(paySummary.status, 200);
      assert.equal(paySummary.data.data.items[0].confirmedShifts, 0);
      assert.equal(
        executedSqls.some((s) => s.includes('INSERT IGNORE INTO attendance')),
        false,
        'Không được tự động seed dữ liệu chấm công mẫu vào DB thật'
      );
    } finally {
      pool.execute = origExec;
      pool.getConnection = origGetConn;
    }
  });

  it('7. [weighing + inventory] Cân món kg tăng/giảm đồng bộ chính xác ReservedStock và chặn 409 nếu thiếu nguyên liệu', async () => {
    const txLogs = [];
    let currentReserved = 1000;
    const makeConn = (actualStock) => ({
      execute: async (sql, params) => {
        if (sql.includes("TransactionType = 'CONSUME'")) return [[{ consumedCnt: 0, releasedCnt: 0 }]];
        if (sql.includes("TransactionType = 'RESERVE'")) return [[{ IngredientID: 5, TotalQty: 1000 }]];
        if (sql.includes('FROM ingredient WHERE IngredientID = ? FOR UPDATE')) {
          return [[{ IngredientID: 5, Name: 'Cá tầm tươi', ActualStock: actualStock, ReservedStock: currentReserved, MinStock: 200 }]];
        }
        if (sql.includes('UPDATE ingredient SET ReservedStock')) {
          currentReserved = params[0];
        }
        if (sql.includes('INSERT INTO inventory_transaction')) {
          txLogs.push({ type: params[1], qty: params[2], afterReserved: params[6] });
        }
        return [{ affectedRows: 1 }];
      },
    });

    // Tăng cân từ 1.0kg -> 1.4kg (+400g) khi tồn thực 1500g (khả dụng 500g) -> thành công, ReservedStock = 1400g
    const upRes = await inventoryService.adjustReservedIngredientsForOrderLine(makeConn(1500), {
      orderLineId: 77, oldQuantity: 1.0, newQuantity: 1.4, staffId: 2,
    });
    assert.equal(upRes.adjusted, true);
    assert.equal(currentReserved, 1400);
    assert.equal(txLogs[0].type, 'RESERVE');
    assert.equal(txLogs[0].qty, 400);

    // Giảm cân từ 1.0kg -> 0.8kg (-200g) -> hoàn giữ chỗ 200g, ReservedStock = 1200g
    const downRes = await inventoryService.adjustReservedIngredientsForOrderLine(makeConn(1500), {
      orderLineId: 77, oldQuantity: 1.0, newQuantity: 0.8, staffId: 2,
    });
    assert.equal(downRes.adjusted, true);
    assert.equal(currentReserved, 1200);
    assert.equal(txLogs[1].type, 'RELEASE_RESERVE');
    assert.equal(txLogs[1].qty, 200);

    // Tăng cân từ 1.0kg -> 2.0kg (+1000g) khi khả dụng chỉ còn 300g -> chặn 409
    await assert.rejects(
      () => inventoryService.adjustReservedIngredientsForOrderLine(makeConn(1500), {
        orderLineId: 77, oldQuantity: 1.0, newQuantity: 2.0, staffId: 2,
      }),
      (err) => err.statusCode === 409
    );
  });

  it('8. [attendance rules] Tính đi trễ/về sớm với ân hạn 5 phút & hỗ trợ chuẩn ca qua đêm (22:00-01:00, 17:00-01:00)', async () => {
    // Ca tối 16:30 - 22:30: check-in 16:35 -> 0 phút (trong ân hạn 5p); 16:36 -> 6 phút trễ
    assert.equal(attendanceService.computeLateMinutes('2026-12-15 16:35:00', '2026-12-15', '16:30:00', '22:30:00'), 0);
    assert.equal(attendanceService.computeLateMinutes('2026-12-15 16:36:00', '2026-12-15', '16:30:00', '22:30:00'), 6);
    assert.equal(attendanceService.computeLateMinutes('2026-12-15 16:20:00', '2026-12-15', '16:30:00', '22:30:00'), 0);

    // Ca qua đêm 22:00 - 01:00 (hôm sau 2026-12-16 01:00):
    // Check-out lúc 00:40 hôm sau -> về sớm 20 phút; lúc 00:56 -> 0 phút (trong ân hạn 5p); lúc 01:10 -> 0 phút
    assert.equal(attendanceService.computeEarlyLeaveMinutes('2026-12-16 00:40:00', '2026-12-15', '22:00:00', '01:00:00'), 20);
    assert.equal(attendanceService.computeEarlyLeaveMinutes('2026-12-16 00:56:00', '2026-12-15', '22:00:00', '01:00:00'), 0);
    assert.equal(attendanceService.computeEarlyLeaveMinutes('2026-12-16 01:10:00', '2026-12-15', '22:00:00', '01:00:00'), 0);

    // Ca Full-time tối 17:00 - 01:00: check-out lúc 23:30 cùng ngày -> về sớm 90 phút
    assert.equal(attendanceService.computeEarlyLeaveMinutes('2026-12-15 23:30:00', '2026-12-15', '17:00:00', '01:00:00'), 90);

    // Kiểm tra cửa sổ giờ Check-in (sớm tối đa 30 phút trước giờ ca, chặn sau giờ kết thúc ca)
    const tooEarly = attendanceService.evaluateCheckInWindow('2026-12-15 15:59:00', '2026-12-15', '16:30:00', '22:30:00');
    assert.equal(tooEarly.allowed, false);
    assert.equal(tooEarly.code, 'TOO_EARLY');
    assert.equal(tooEarly.earliestHHmm, '16:00');

    const okEarly = attendanceService.evaluateCheckInWindow('2026-12-15 16:00:00', '2026-12-15', '16:30:00', '22:30:00');
    assert.equal(okEarly.allowed, true);

    const ended = attendanceService.evaluateCheckInWindow('2026-12-15 22:31:00', '2026-12-15', '16:30:00', '22:30:00');
    assert.equal(ended.allowed, false);
    assert.equal(ended.code, 'SHIFT_ENDED');

    // Ca qua đêm 22:00 - 01:00: check-in lúc 00:30 hôm sau vẫn trong khung hợp lệ
    const overnightOk = attendanceService.evaluateCheckInWindow('2026-12-16 00:30:00', '2026-12-15', '22:00:00', '01:00:00');
    assert.equal(overnightOk.allowed, true);
  });

  it('9. [attendance rules] Chặn Waiter check-in khi chưa có ca APPROVED, miễn cho Admin, và tự xử lý quên check-out >12h', async () => {
    const origExec = pool.execute;
    let overdueMarked = false;
    let notifInserted = false;

    pool.execute = async (sql) => {
      if (sql.includes('FROM restaurant_wifi_ip WHERE RestaurantID = ? AND IsActive = 1')) {
        return [[{ WifiIPID: 1, Label: 'WiFi Quán', IPAddress: '127.0.0.1' }]];
      }
      if (sql.includes('TIMESTAMPDIFF(MINUTE, a.CheckInTime, NOW()) >= ?')) {
        return overdueMarked ? [[]] : [[{ AttendanceID: 99, StaffID: 2, WorkDateStr: '2026-12-14', StaffName: 'Phục vụ', RoleCode: 'Waiter' }]];
      }
      if (sql.includes("SET Status = 'NEEDS_ADJUSTMENT'")) {
        overdueMarked = true;
        return [{ affectedRows: 1 }];
      }
      if (sql.includes('INSERT INTO notification')) {
        notifInserted = true;
        return [{ insertId: 1 }];
      }
      if (/^\s*SELECT/i.test(sql)) return [[]];
      return [{ insertId: 101, affectedRows: 1 }];
    };

    try {
      // Waiter không có ca APPROVED -> tự quét ca quên checkout >12h thành NEEDS_ADJUSTMENT, rồi chặn check-in 403
      const waiterRes = await reqApi('POST', '/api/attendance/check-in', { token: WAITER_TOKEN });
      assert.equal(waiterRes.status, 403);
      assert.equal(overdueMarked, true, 'Phải tự động chuyển ca >12h sang NEEDS_ADJUSTMENT');
      assert.equal(notifInserted, true, 'Phải gửi thông báo cho Admin về ca quên check-out');

      // RestaurantAdmin không có ca APPROVED vẫn được check-in linh hoạt (201)
      const adminRes = await reqApi('POST', '/api/attendance/check-in', { token: ADMIN_TOKEN });
      assert.equal(adminRes.status, 201);
    } finally {
      pool.execute = origExec;
    }

    // Chặn Waiter check-in quá sớm (>30 phút trước giờ ca) -> 403
    const origExec2 = pool.execute;
    const futureStart = new Date(Date.now() + 3 * 3600000);
    const futureEnd = new Date(Date.now() + 8 * 3600000);
    const vnFutureDate = futureStart.toLocaleString('sv-SE', { timeZone: 'Asia/Ho_Chi_Minh' }).split(' ')[0];
    const startHHmmss = futureStart.toLocaleString('sv-SE', { timeZone: 'Asia/Ho_Chi_Minh' }).slice(11, 19);
    const endHHmmss = futureEnd.toLocaleString('sv-SE', { timeZone: 'Asia/Ho_Chi_Minh' }).slice(11, 19);
    pool.execute = async (sql) => {
      if (sql.includes('FROM restaurant_wifi_ip WHERE RestaurantID = ? AND IsActive = 1')) {
        return [[{ WifiIPID: 1, Label: 'WiFi Quán', IPAddress: '127.0.0.1' }]];
      }
      if (sql.includes("r.Status IN ('APPROVED', 'CANCEL_REQUESTED')")) {
        return [[{ RegistrationID: 88, AssignedAreaID: 1, ShiftID: 3, WorkDateStr: vnFutureDate, ShiftName: 'Ca Tối', StartTime: startHHmmss, EndTime: endHHmmss }]];
      }
      if (/^\s*SELECT/i.test(sql)) return [[]];
      return [{ insertId: 102, affectedRows: 1 }];
    };
    try {
      const earlyRes = await reqApi('POST', '/api/attendance/check-in', { token: WAITER_TOKEN });
      assert.equal(earlyRes.status, 403);
      assert.match(earlyRes.data.message, /Chưa đến giờ vào ca/);
    } finally {
      pool.execute = origExec2;
    }
  });

  it('10. [shift approval] Duyệt ca Bếp KHÔNG bắt buộc chọn khu vực; khu vực full trả 409 nhưng cho phép Override kèm lý do & Admin xếp ca trực tiếp', async () => {
    const origExec = pool.execute;
    const origGetConn = pool.getConnection;

    pool.execute = async (sql, params) => {
      if (sql.includes('FROM staff_shift_registration') && sql.includes('WHERE r.RegistrationID = ?')) {
        const regId = Number(params[0]);
        if (regId === 20) {
          return [[{ RegistrationID: 20, StaffID: 4, ShiftID: 1, AssignedAreaID: null, Status: 'PENDING', WorkDateStr: '2026-12-20', RoleCode: 'Kitchen', StaffName: 'Bếp 1', ShiftName: 'Ca Bếp Tối' }]];
        }
        return [[{ RegistrationID: 21, StaffID: 2, ShiftID: 3, AssignedAreaID: 1, Status: 'PENDING', WorkDateStr: '2026-12-20', RoleCode: 'Waiter', StaffName: 'Phục vụ 1', ShiftName: 'Ca PV Tối' }]];
      }
      if (sql.includes('FROM staff s') && sql.includes('WHERE s.StaffID = ?')) {
        return [[{ StaffID: 4, FullName: 'Bếp 1', Status: 1, RoleCode: 'Kitchen', RoleName: 'Bếp' }]];
      }
      if (sql.includes('FROM work_shift WHERE ShiftID = ?')) {
        return [[{ ShiftID: 1, Name: 'Ca Bếp Tối', StartTime: '16:00:00', EndTime: '23:00:00', RoleScope: 'Kitchen' }]];
      }
      if (sql.includes("SHOW COLUMNS FROM area LIKE 'MaxStaff'")) {
        return [[{ Field: 'MaxStaff' }]];
      }
      if (sql.includes('FROM area WHERE AreaID = ?')) {
        return [[{ AreaID: 1, Name: 'Sảnh T1', MaxStaff: 4 }]];
      }
      if (sql.includes('COUNT(*) AS cnt')) {
        return [[{ cnt: 4 }]]; // Khu Sảnh T1 ca này đã full 4/4
      }
      if (/^\s*SELECT/i.test(sql)) return [[]];
      return [{ insertId: 88, affectedRows: 1 }];
    };

    pool.getConnection = async () => ({
      beginTransaction: async () => {},
      commit: async () => {},
      rollback: async () => {},
      release: () => {},
      execute: async (sql) => {
        if (/^\s*SELECT/i.test(sql)) return [[]];
        return [{ insertId: 90, affectedRows: 1 }];
      },
    });

    try {
      // Bếp duyệt thành công với assignedAreaId: null
      const kitchenOk = await reqApi('PATCH', '/api/attendance/registrations/20/assign', {
        token: ADMIN_TOKEN,
        body: { status: 'APPROVED', assignedAreaId: null },
      });
      assert.equal(kitchenOk.status, 200);
      assert.equal(kitchenOk.data.data.assignedAreaId, null);

      // Phục vụ vào khu đã full 4/4 -> trả 409
      const fullErr = await reqApi('PATCH', '/api/attendance/registrations/21/assign', {
        token: ADMIN_TOKEN,
        body: { status: 'APPROVED', assignedAreaId: 1 },
      });
      assert.equal(fullErr.status, 409);

      // Phục vụ duyệt Override nhưng thiếu lý do -> 400
      const overrideNoReason = await reqApi('PATCH', '/api/attendance/registrations/21/assign', {
        token: ADMIN_TOKEN,
        body: { status: 'APPROVED', assignedAreaId: 1, forceOverride: true, note: '' },
      });
      assert.equal(overrideNoReason.status, 400);

      // Phục vụ duyệt Override CÓ lý do -> 200
      const overrideOk = await reqApi('PATCH', '/api/attendance/registrations/21/assign', {
        token: ADMIN_TOKEN,
        body: { status: 'APPROVED', assignedAreaId: 1, forceOverride: true, note: 'Tăng cường cuối tuần đông khách' },
      });
      assert.equal(overrideOk.status, 200);
      assert.equal(overrideOk.data.data.forceOverride, true);

      // Admin xếp ca trực tiếp cho Bếp (bỏ qua cổng T2, không cần khu vực) -> 201
      const directOk = await reqApi('POST', '/api/attendance/registrations/admin-assign', {
        token: ADMIN_TOKEN,
        body: { staffId: 4, shiftId: 1, workDate: '2026-12-22', note: 'Gán ca bù' },
      });
      assert.equal(directOk.status, 201);
    } finally {
      pool.execute = origExec;
      pool.getConnection = origGetConn;
    }
  });

  it('11. [shift registration] Chặn 2 ca/ngày, kiểm tra MinDaysPerWeek=4, tự co giãn khi chỉ còn 2 ngày trống, và tự hủy PENDING / xin hủy APPROVED', async () => {
    const origExec = pool.execute;
    const origGetConn = pool.getConnection;

    // Chọn 4 ngày thuộc tuần tới (luôn nằm trong minDate..maxDate)
    const now = new Date();
    const vnDate = now.toLocaleString('sv-SE', { timeZone: 'Asia/Ho_Chi_Minh' }).split(' ')[0];
    const [y, m, d] = vnDate.split('-').map(Number);
    const utcNow = new Date(Date.UTC(y, m - 1, d));
    const dow = utcNow.getUTCDay();
    const daysToNextMon = dow === 0 ? 1 : 8 - dow;
    const nextWeekDays = Array.from({ length: 7 }, (_, i) =>
      new Date(utcNow.getTime() + (daysToNextMon + i) * 86400000).toISOString().slice(0, 10)
    );

    let fullWeekMode = false;

    pool.execute = async (sql, params) => {
      if (sql.includes('FROM restaurant WHERE RestaurantID = ?')) {
        return [[{ minStaffPerDay: 5, maxStaffPerDay: 12, minDaysPerWeek: 4, mondayOnly: 0, openStart: '06:00', openEnd: '12:00', forceOpen: 1 }]];
      }
      if (sql.includes('FROM work_shift WHERE')) {
        return [[{ ShiftID: 3, Code: 'CA_PV_TOI', Name: 'Ca PV Tối', StartTime: '16:30:00', EndTime: '22:30:00', RoleScope: 'Service' }]];
      }
      if (sql.includes('WHERE r.WorkDate BETWEEN ? AND ? AND r.Status != \'REJECTED\'')) {
        if (fullWeekMode) {
          // 5 ngày đầu tuần tới đã full khối Service (8/8), chỉ còn 2 ngày cuối trống
          return [nextWeekDays.slice(0, 5).map((wd) => ({ workDate: wd, totalCount: 8, kitchenCount: 0, serviceCount: 8 }))];
        }
        return [[]];
      }
      if (sql.includes('WHERE r.RegistrationID = ?')) {
        const regId = Number(params[0]);
        if (regId === 30) {
          return [[{ RegistrationID: 30, StaffID: 2, ShiftID: 3, Status: 'PENDING', WorkDateStr: nextWeekDays[0], RoleCode: 'Waiter', StaffName: 'Phục vụ', ShiftName: 'Ca PV Tối' }]];
        }
        return [[{ RegistrationID: 31, StaffID: 2, ShiftID: 3, Status: 'APPROVED', WorkDateStr: nextWeekDays[1], RoleCode: 'Waiter', StaffName: 'Phục vụ', ShiftName: 'Ca PV Tối' }]];
      }
      if (/^\s*SELECT/i.test(sql)) return [[]];
      return [{ insertId: 77, affectedRows: 1 }];
    };

    pool.getConnection = async () => ({
      beginTransaction: async () => {},
      commit: async () => {},
      rollback: async () => {},
      release: () => {},
      execute: async (sql) => {
        if (sql.includes('groupCnt')) return [[{ groupCnt: 1, totalCnt: 1 }]];
        if (/^\s*SELECT/i.test(sql)) return [[]];
        return [{ insertId: 77, affectedRows: 1 }];
      },
    });

    try {
      // 1) Trùng 2 ca cùng 1 ngày -> 400
      const dupDay = await reqApi('POST', '/api/attendance/shifts/register', {
        token: WAITER_TOKEN,
        body: {
          entries: [
            { workDate: nextWeekDays[0], shiftId: 3 },
            { workDate: nextWeekDays[0], shiftId: 3 },
          ],
        },
      });
      assert.equal(dupDay.status, 400);

      // 2) Chỉ gửi 2 ngày khi tuần tới còn đủ 7 ngày trống (yêu cầu >= 4) -> 400
      const underMin = await reqApi('POST', '/api/attendance/shifts/register', {
        token: WAITER_TOKEN,
        body: {
          entries: [
            { workDate: nextWeekDays[0], shiftId: 3 },
            { workDate: nextWeekDays[1], shiftId: 3 },
          ],
        },
      });
      assert.equal(underMin.status, 400);

      // 3) Nhân viên cuối cùng: 5 ngày đã full, chỉ còn 2 ngày trống -> ngưỡng tự co giãn xuống 2 -> gửi 2 ngày thành công 201!
      fullWeekMode = true;
      const lastStaffOk = await reqApi('POST', '/api/attendance/shifts/register', {
        token: WAITER_TOKEN,
        body: {
          entries: [
            { workDate: nextWeekDays[5], shiftId: 3 },
            { workDate: nextWeekDays[6], shiftId: 3 },
          ],
        },
      });
      assert.equal(lastStaffOk.status, 201);

      // 4) Nhân viên tự hủy đơn PENDING khi cổng mở -> 200
      const cancelPending = await reqApi('DELETE', '/api/attendance/registrations/30', { token: WAITER_TOKEN });
      assert.equal(cancelPending.status, 200);

      // 5) Nhân viên xin hủy ca APPROVED có lý do -> 200 (CANCEL_REQUESTED)
      const reqCancel = await reqApi('POST', '/api/attendance/registrations/31/request-cancel', {
        token: WAITER_TOKEN,
        body: { reason: 'Bận lịch thi cuối kỳ đột xuất' },
      });
      assert.equal(reqCancel.status, 200);
      assert.equal(reqCancel.data.data.status, 'CANCEL_REQUESTED');
    } finally {
      pool.execute = origExec;
      pool.getConnection = origGetConn;
    }
  });

  it('12. [shift cancel flow] Chặn xin hủy < 2 ngày, cho phép gửi batch >= 2 ngày, Admin duyệt xóa ca & nút Hủy ca làm riêng', async () => {
    const origExec = pool.execute;
    const origGetConn = pool.getConnection;

    const now = new Date();
    const vnDate = now.toLocaleString('sv-SE', { timeZone: 'Asia/Ho_Chi_Minh' }).split(' ')[0];
    const [y, m, d] = vnDate.split('-').map(Number);
    const utcNow = new Date(Date.UTC(y, m - 1, d));
    const tomorrowStr = new Date(utcNow.getTime() + 1 * 86400000).toISOString().slice(0, 10);
    const day2Str = new Date(utcNow.getTime() + 2 * 86400000).toISOString().slice(0, 10);
    const day3Str = new Date(utcNow.getTime() + 3 * 86400000).toISOString().slice(0, 10);

    const deletedIds = [];
    const notifications = [];
    let hasAttOnDay3 = false;

    const runMockSql = async (sql, params = []) => {
      if (sql.includes('INSERT INTO notification')) {
        notifications.push({ targetRole: params[0], targetStaffId: params[1], type: params[2], title: params[3], message: params[4] });
        return [{ insertId: 500 + notifications.length, affectedRows: 1 }];
      }
      if (sql.includes('DELETE FROM staff_shift_registration WHERE RegistrationID = ?')) {
        deletedIds.push(Number(params[0]));
        return [{ affectedRows: 1 }];
      }
      if (sql.includes('SELECT AttendanceID FROM attendance WHERE StaffID = ? AND WorkDate = ?')) {
        return [hasAttOnDay3 && params[1] === day3Str ? [{ AttendanceID: 999 }] : []];
      }
      if (sql.includes('WHERE r.RegistrationID = ?')) {
        const regId = Number(params[0]);
        if (regId === 41) {
          return [[{ RegistrationID: 41, StaffID: 2, ShiftID: 3, Status: 'APPROVED', WorkDateStr: tomorrowStr, RoleCode: 'Waiter', StaffName: 'Phục vụ', ShiftName: 'Ca PV Tối' }]];
        }
        if (regId === 42) {
          return [[{ RegistrationID: 42, StaffID: 2, ShiftID: 3, Status: 'APPROVED', WorkDateStr: day2Str, RoleCode: 'Waiter', StaffName: 'Phục vụ', ShiftName: 'Ca PV Tối' }]];
        }
        if (regId === 43) {
          return [[{ RegistrationID: 43, StaffID: 2, ShiftID: 3, Status: 'APPROVED', WorkDateStr: day3Str, RoleCode: 'Waiter', StaffName: 'Phục vụ', ShiftName: 'Ca PV Tối' }]];
        }
        if (regId === 44) {
          return [[{ RegistrationID: 44, StaffID: 2, ShiftID: 3, Status: 'CANCEL_REQUESTED', CancelReason: 'Đi khám bệnh 2 ngày sau', WorkDateStr: day2Str, RoleCode: 'Waiter', StaffName: 'Phục vụ', ShiftName: 'Ca PV Tối' }]];
        }
      }
      if (/^\s*SELECT/i.test(sql)) return [[]];
      return [{ insertId: 88, affectedRows: 1 }];
    };

    pool.execute = runMockSql;
    pool.getConnection = async () => ({
      beginTransaction: async () => {},
      commit: async () => {},
      rollback: async () => {},
      release: () => {},
      execute: runMockSql,
    });

    try {
      // 1) Ca ngày mai (< 2 ngày) -> chặn 400
      const tooClose = await reqApi('POST', '/api/attendance/registrations/41/request-cancel', {
        token: WAITER_TOKEN,
        body: { reason: 'Xin nghỉ gấp ngày mai' },
      });
      assert.equal(tooClose.status, 400);

      // 2) Gửi batch 2 ca cách 2, 3 ngày -> 200 + thông báo gửi Admin
      const batchOk = await reqApi('POST', '/api/attendance/registrations/request-cancel-batch', {
        token: WAITER_TOKEN,
        body: { registrationIds: [42, 43], reason: 'Bận việc gia đình 2 ngày' },
      });
      assert.equal(batchOk.status, 200);
      assert.equal(batchOk.data.data.count, 2);
      assert.ok(notifications.some((n) => n.targetRole === 'RestaurantAdmin' && n.type === 'SHIFT_CANCEL_REQUEST'));

      // 3) Admin xem lý do và bấm Duyệt & Xóa ca -> xóa bản ghi + gửi thông báo cho nhân viên
      const approveCancel = await reqApi('POST', '/api/attendance/registrations/44/review-cancel', {
        token: ADMIN_TOKEN,
        body: { action: 'APPROVE_CANCEL', note: 'Đã duyệt nghỉ và xếp người thay' },
      });
      assert.equal(approveCancel.status, 200);
      assert.equal(approveCancel.data.data.deleted, true);
      assert.ok(deletedIds.includes(44));
      assert.ok(notifications.some((n) => Number(n.targetStaffId) === 2 && n.type === 'SHIFT_CANCEL_APPROVED'));

      // 4) Nút riêng Hủy ca làm của Admin trên ca APPROVED: chặn 409 nếu đã có chấm công, xóa thành công nếu chưa có
      hasAttOnDay3 = true;
      const blockedAdminCancel = await reqApi('DELETE', '/api/attendance/registrations/43/admin-cancel', {
        token: ADMIN_TOKEN,
        body: { reason: 'Thử xóa ca đã chấm công' },
      });
      assert.equal(blockedAdminCancel.status, 409);

      hasAttOnDay3 = false;
      const okAdminCancel = await reqApi('DELETE', '/api/attendance/registrations/43/admin-cancel', {
        token: ADMIN_TOKEN,
        body: { reason: 'Điều chỉnh nhân sự ca tối' },
      });
      assert.equal(okAdminCancel.status, 200);
      assert.equal(okAdminCancel.data.data.deleted, true);
      assert.ok(deletedIds.includes(43));
      assert.ok(notifications.some((n) => Number(n.targetStaffId) === 2 && n.type === 'SHIFT_ADMIN_CANCELLED'));
    } finally {
      pool.execute = origExec;
      pool.getConnection = origGetConn;
    }
  });
});
