'use strict';

const fs = require('fs');
const path = require('path');
require('dotenv').config({ path: path.resolve(__dirname, '../.env') });
const mysql = require('mysql2/promise');
const { dbConfig } = require('../src/config/db');

const MIGRATIONS_DIR = path.join(__dirname, 'migrations');
const MAIN_SQL_FILE = path.join(__dirname, 'quanlynhahang.sql');

const ENSURE_MIGRATIONS_TABLE_SQL = `
  CREATE TABLE IF NOT EXISTS \`schema_migrations\` (
    \`MigrationName\` varchar(255) NOT NULL,
    \`AppliedAt\` datetime NOT NULL DEFAULT current_timestamp(),
    PRIMARY KEY (\`MigrationName\`)
  ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
`;

/**
 * Chạy file SQL khởi tạo/nâng cấp (ưu tiên thư mục migrations nếu có,
 * mặc định dùng file hợp nhất duy nhất sql/quanlynhahang.sql).
 * Lưu lịch sử vào bảng schema_migrations để tránh chạy lặp seed sau khi admin đã sửa/xóa dữ liệu.
 */
const runMigrations = async ({ force = false, createConnection = mysql.createConnection } = {}) => {
  const targets = [];
  if (fs.existsSync(MIGRATIONS_DIR)) {
    const dirFiles = fs.readdirSync(MIGRATIONS_DIR).filter((f) => f.endsWith('.sql')).sort();
    for (const f of dirFiles) {
      targets.push({ key: f, fullPath: path.join(MIGRATIONS_DIR, f) });
    }
  } else if (fs.existsSync(MAIN_SQL_FILE)) {
    targets.push({ key: 'quanlynhahang.sql', fullPath: MAIN_SQL_FILE });
  }

  if (targets.length === 0) {
    console.log('[MIGRATION] ℹ️ Không có file SQL nào cần áp dụng.');
    return { applied: [], skipped: [] };
  }

  const conn = await createConnection({
    ...dbConfig,
    multipleStatements: true,
  });

  const applied = [];
  const skipped = [];

  try {
    // Kiểm tra kết nối DB trước khi thực hiện bất kỳ thao tác migration nào
    await conn.query('SELECT 1');
    await conn.query(ENSURE_MIGRATIONS_TABLE_SQL);
    const [rows] = await conn.query('SELECT `MigrationName` FROM `schema_migrations`');
    const alreadyApplied = new Set(rows.map((r) => r.MigrationName));

    for (const target of targets) {
      if (!force && alreadyApplied.has(target.key)) {
        skipped.push(target.key);
        continue;
      }

      let sql = fs.readFileSync(target.fullPath, 'utf8');
      // Ensure SQL runs inside the configured dbConfig.database (e.g. 'railway' on Railway Cloud)
      sql = sql
        .replace(/CREATE\s+DATABASE\s+IF\s+NOT\s+EXISTS\s+`?quanlynhahang`?[\s\S]*?;/gi, '')
        .replace(/USE\s+`?quanlynhahang`?\s*;/gi, '');
      console.log(`[MIGRATION] Đang kiểm tra & chạy ${target.key} vào DB "${dbConfig.database}"...`);
      await conn.query(sql);
      await conn.query(ENSURE_MIGRATIONS_TABLE_SQL);
      await conn.query(
        'INSERT INTO `schema_migrations` (`MigrationName`) VALUES (?) ON DUPLICATE KEY UPDATE `AppliedAt` = CURRENT_TIMESTAMP()',
        [target.key]
      );
      applied.push(target.key);
      console.log(`[MIGRATION] ✅ Hoàn tất ${target.key}!`);
    }

    if (applied.length === 0) {
      console.log(`[MIGRATION] ✅ Dữ liệu migration đã cập nhật (${skipped.length} file đã áp dụng trước đó).`);
    }

    await ensureDemoTransactionsSeeded(conn);
    await ensureDemoInvoiceLinesAndPlSeeded(conn);
    await ensureExtraMenuItemsAndSqlInvoiceSeeded(conn);
    await ensureSection13Seeded(conn);
    await ensureSection14Seeded(conn);
    await ensureSection15Reconciled(conn);
    await ensureSection16Seeded(conn);
    await ensureSection17TablesSeeded(conn);
    await ensureSection17Seeded500Invoices(conn);

    return { applied, skipped };
  } finally {
    await conn.end();
  }
};

/**
 * Nếu CSDL chưa có hóa đơn mẫu nào (fresh DB), nạp bộ giao dịch mẫu thực tế
 * (khuyến mãi, phiên bàn, đơn hàng, hóa đơn, thanh toán) để Báo cáo & P&L có số liệu ngay.
 */
const ensureDemoTransactionsSeeded = async (conn) => {
  const [invCnt] = await conn.query('SELECT COUNT(*) AS cnt FROM `invoice`');
  if (Number(invCnt[0]?.cnt || 0) > 0) return;

  console.log('[MIGRATION] Đang nạp dữ liệu giao dịch mẫu cho Báo cáo & Hóa đơn...');
  const [tables] = await conn.query('SELECT `TableID`, `Name` FROM `table` WHERE `IsActive` = 1 ORDER BY `TableID` ASC LIMIT 10');
  const [items] = await conn.query('SELECT `MenuItemID`, `Name`, `BasePrice` FROM `menuitem` WHERE `IsActive` = 1 ORDER BY `MenuItemID` ASC LIMIT 12');
  const [staffRows] = await conn.query('SELECT `StaffID` FROM `staff` WHERE `Status` = 1 ORDER BY `StaffID` ASC LIMIT 1');
  if (!tables.length || !items.length) return;

  const staffId = staffRows[0]?.StaffID || 1;

  // 1. Khuyến mãi mẫu
  await conn.query(
    `INSERT IGNORE INTO \`promotion\`
       (\`PromotionID\`, \`RestaurantID\`, \`Name\`, \`Description\`, \`ApplyLevel\`, \`DiscountType\`, \`DiscountValue\`,
        \`MinOrderAmount\`, \`MinItemQuantity\`, \`StartDate\`, \`EndDate\`, \`IsActive\`, \`UsedCount\`)
     VALUES
       (1, 1, 'Giảm 10% Hóa đơn từ 500K', 'Áp dụng cho bàn có tổng tạm tính từ 500.000đ', 'INVOICE', 'PERCENT', 10.00, 500000.00, 1, '2026-12-01 00:00:00', '2026-12-31 23:59:59', 1, 4),
       (2, 1, 'Ưu đãi Tiệc Nướng -50K', 'Giảm trực tiếp 50.000đ cho hóa đơn từ 800.000đ', 'INVOICE', 'FIXED', 50000.00, 800000.00, 1, '2026-12-01 00:00:00', '2026-12-31 23:59:59', 1, 2)`
  );

  // 2. 12 phiên bàn + đơn hàng + hóa đơn + thanh toán trải đều trong tháng 12/2026
  const sampleBills = [
    { day: '2026-12-02 18:45:00', method: 'CASH', guests: 4, promoId: 1, lines: [[0, 2], [1, 2], [2, 4]] },
    { day: '2026-12-03 19:30:00', method: 'VNPAY', guests: 6, promoId: 2, lines: [[3, 2], [4, 2], [5, 3]] },
    { day: '2026-12-05 20:15:00', method: 'VIETQR', guests: 4, promoId: 1, lines: [[0, 3], [6, 2], [7, 4]] },
    { day: '2026-12-06 19:00:00', method: 'CASH', guests: 2, promoId: null, lines: [[1, 1], [8, 2], [9, 2]] },
    { day: '2026-12-07 20:30:00', method: 'VNPAY', guests: 5, promoId: 1, lines: [[2, 3], [3, 2], [10, 3]] },
    { day: '2026-12-08 18:20:00', method: 'VIETQR', guests: 4, promoId: null, lines: [[4, 2], [5, 2], [11, 2]] },
    { day: '2026-12-10 19:50:00', method: 'CASH', guests: 6, promoId: 2, lines: [[0, 3], [1, 3], [6, 2]] },
    { day: '2026-12-11 20:10:00', method: 'VNPAY', guests: 4, promoId: 1, lines: [[3, 2], [7, 3], [8, 2]] },
    { day: '2026-12-12 19:40:00', method: 'VIETQR', guests: 8, promoId: 2, lines: [[0, 4], [2, 3], [4, 3]] },
    { day: '2026-12-13 18:55:00', method: 'CASH', guests: 4, promoId: null, lines: [[5, 2], [9, 2], [10, 2]] },
    { day: '2026-12-14 20:05:00', method: 'VNPAY', guests: 5, promoId: 1, lines: [[1, 3], [6, 2], [11, 3]] },
    { day: '2026-12-15 19:25:00', method: 'VIETQR', guests: 4, promoId: 1, lines: [[0, 2], [3, 2], [7, 2]] },
  ];

  for (let idx = 0; idx < sampleBills.length; idx++) {
    const b = sampleBills[idx];
    const table = tables[idx % tables.length];
    const token = `demo_seed_ses_${idx + 1}_${Date.now()}`;
    const joinCode = `DM${String(idx + 1).padStart(4, '0')}`;

    const [sesRes] = await conn.query(
      `INSERT INTO \`session\` (\`TableID\`, \`SessionToken\`, \`JoinCode\`, \`Status\`, \`GuestCount\`, \`StartTime\`, \`EndTime\`, \`CreatedAt\`)
       VALUES (?, ?, ?, 2, ?, ?, DATE_ADD(?, INTERVAL 90 MINUTE), ?)`,
      [table.TableID, token, joinCode, b.guests, b.day, b.day, b.day]
    );
    const sessionId = sesRes.insertId;

    const [partRes] = await conn.query(
      `INSERT INTO \`sessionparticipant\` (\`SessionID\`, \`JoinedAt\`, \`Status\`, \`GuestName\`)
       VALUES (?, ?, 1, ?)`,
      [sessionId, b.day, `Khách bàn ${table.Name}`]
    );
    const participantId = partRes.insertId;

    const orderNum = `ORD-202612-${String(idx + 1).padStart(3, '0')}`;
    const [ordRes] = await conn.query(
      `INSERT INTO \`order\` (\`SessionID\`, \`SourceTableID\`, \`ParticipantID\`, \`OrderNumber\`, \`CreatedByStaffID\`, \`Status\`, \`CreatedAt\`)
       VALUES (?, ?, ?, ?, ?, 1, ?)`,
      [sessionId, table.TableID, participantId, orderNum, staffId, b.day]
    );
    const orderId = ordRes.insertId;

    let subTotal = 0;
    const insertedLines = [];
    for (const [itemOffset, qty] of b.lines) {
      const mi = items[itemOffset % items.length];
      const unitPrice = Number(mi.BasePrice);
      const lineTotal = unitPrice * qty;
      subTotal += lineTotal;
      const [olRes] = await conn.query(
        `INSERT INTO \`orderline\` (\`OrderID\`, \`MenuItemID\`, \`Quantity\`, \`BaseUnitPrice\`, \`OptionsTotalPrice\`, \`UnitPrice\`, \`LineTotal\`, \`Status\`, \`HandledByStaffID\`, \`CreatedAt\`)
         VALUES (?, ?, ?, ?, 0.00, ?, ?, 6, ?, ?)`,
        [orderId, mi.MenuItemID, qty, unitPrice, unitPrice, lineTotal, staffId, b.day]
      );
      insertedLines.push({ orderLineId: olRes.insertId, name: mi.Name, qty, unitPrice, lineTotal });
    }

    const vatAmount = Math.round(subTotal * 0.08);
    const serviceFeeAmount = Math.round(subTotal * 0.05);
    let discountAmount = 0;
    if (b.promoId === 1 && subTotal >= 500000) discountAmount = Math.round(subTotal * 0.10);
    if (b.promoId === 2 && subTotal >= 800000) discountAmount = 50000;
    const totalAmount = Math.max(0, subTotal + vatAmount + serviceFeeAmount - discountAmount);

    const invNo = `INV-202612-${String(idx + 1).padStart(4, '0')}`;
    const [invRes] = await conn.query(
      `INSERT INTO \`invoice\` (\`SessionID\`, \`RestaurantID\`, \`PromotionID\`, \`InvoiceNumber\`, \`InvoiceDate\`, \`SubTotal\`, \`VATAmount\`, \`ServiceFeeAmount\`, \`DiscountAmount\`, \`TotalAmount\`, \`CreatedAt\`)
       VALUES (?, 1, ?, ?, ?, ?, ?, ?, ?, ?, ?)`,
      [sessionId, b.promoId, invNo, b.day, subTotal, vatAmount, serviceFeeAmount, discountAmount, totalAmount, b.day]
    );
    const invoiceId = invRes.insertId;

    for (const ln of insertedLines) {
      await conn.query(
        `INSERT INTO \`invoiceline\` (\`InvoiceID\`, \`OrderLineID\`, \`ItemNameSnapshot\`, \`OptionsSnapshot\`, \`Quantity\`, \`UnitPrice\`, \`Amount\`)
         VALUES (?, ?, ?, NULL, ?, ?, ?)`,
        [invoiceId, ln.orderLineId, ln.name, ln.qty, ln.unitPrice, ln.lineTotal]
      );
    }

    const txNo = b.method === 'CASH' ? null : `${b.method}_DEMO_${idx + 1}`;
    await conn.query(
      `INSERT INTO \`payment\` (\`InvoiceID\`, \`Amount\`, \`PaymentMethod\`, \`Status\`, \`TransactionNo\`, \`PaidAt\`, \`Note\`)
       VALUES (?, ?, ?, 1, ?, ?, ?)`,
      [invoiceId, totalAmount, b.method, txNo, b.day, `Thanh toán mẫu ${b.method} - ${invNo}`]
    );
  }
  console.log('[MIGRATION] ✅ Đã nạp 12 hóa đơn mẫu và khuyến mãi thành công!');
};

const ensureDemoInvoiceLinesAndPlSeeded = async (conn) => {
  // 1. Backfill invoiceline nếu đã có invoice nhưng thiếu invoiceline
  const [ilCnt] = await conn.query('SELECT COUNT(*) AS cnt FROM `invoiceline`');
  if (Number(ilCnt[0]?.cnt || 0) === 0) {
    await conn.query(
      `INSERT INTO \`invoiceline\` (\`InvoiceID\`, \`OrderLineID\`, \`ItemNameSnapshot\`, \`OptionsSnapshot\`, \`Quantity\`, \`UnitPrice\`, \`Amount\`)
       SELECT i.InvoiceID, ol.OrderLineID, m.Name, NULL, ol.Quantity, ol.UnitPrice, ol.LineTotal
       FROM \`invoice\` i
       INNER JOIN \`order\` o ON o.SessionID = i.SessionID
       INNER JOIN \`orderline\` ol ON ol.OrderID = o.OrderID AND ol.Status != 3
       INNER JOIN \`menuitem\` m ON m.MenuItemID = ol.MenuItemID`
    );
    console.log('[MIGRATION] ✅ Đã đồng bộ chi tiết món (invoiceline) cho các hóa đơn.');
  }

  // 2. Nạp dữ liệu Giá vốn & Hao hụt mẫu cho P&L nếu chưa có
  const [txCnt] = await conn.query("SELECT COUNT(*) AS cnt FROM `inventory_transaction` WHERE `TransactionType` IN ('CONSUME', 'EXPORT')");
  if (Number(txCnt[0]?.cnt || 0) === 0) {
    const [ings] = await conn.query('SELECT `IngredientID`, `ActualStock`, `ReservedStock`, `CostPerUnit` FROM `ingredient` WHERE `CostPerUnit` > 0 ORDER BY `IngredientID` ASC LIMIT 4');
    const [staffRows] = await conn.query('SELECT `StaffID` FROM `staff` WHERE `Status` = 1 ORDER BY `StaffID` ASC LIMIT 1');
    const staffId = staffRows[0]?.StaffID || 1;
    for (let i = 0; i < ings.length; i++) {
      const ing = ings[i];
      const cost = Number(ing.CostPerUnit || 1);
      // Target ~1,200,000đ per ingredient so total COGS ~4.8M (healthy positive profit vs 19.7M revenue)
      const qty = Math.max(10, Math.round(1200000 / cost));
      const cur = Number(ing.ActualStock || 0);
      await conn.query(
        `INSERT INTO \`inventory_transaction\` (\`IngredientID\`, \`TransactionType\`, \`Quantity\`, \`BeforeActualStock\`, \`AfterActualStock\`, \`BeforeReservedStock\`, \`AfterReservedStock\`, \`ReferenceType\`, \`StaffID\`, \`Note\`, \`CreatedAt\`)
         VALUES (?, 'CONSUME', ?, ?, ?, ?, ?, 'ORDER_SERVE', ?, 'Xuất kho chế biến các đơn hàng tháng 12/2026', '2026-12-12 21:00:00')`,
        [ing.IngredientID, qty, cur, Math.max(0, cur - qty), ing.ReservedStock, ing.ReservedStock, staffId]
      );
    }
    if (ings[0]) {
      const cost0 = Number(ings[0].CostPerUnit || 1);
      const wQty = Math.max(1, Math.round(150000 / cost0));
      const cur0 = Number(ings[0].ActualStock || 0);
      await conn.query(
        `INSERT INTO \`inventory_transaction\` (\`IngredientID\`, \`TransactionType\`, \`Quantity\`, \`BeforeActualStock\`, \`AfterActualStock\`, \`BeforeReservedStock\`, \`AfterReservedStock\`, \`ReferenceType\`, \`StaffID\`, \`Note\`, \`CreatedAt\`)
         VALUES (?, 'EXPORT', ?, ?, ?, ?, ?, 'WASTAGE', ?, '[Hao hụt: Hư hỏng / Cận date] Kiểm kê kho tháng 12', '2026-12-13 22:00:00')`,
        [ings[0].IngredientID, wQty, cur0, Math.max(0, cur0 - wQty), ings[0].ReservedStock, ings[0].ReservedStock, staffId]
      );
    }
    console.log('[MIGRATION] ✅ Đã nạp dữ liệu giá vốn & hao hụt mẫu cho báo cáo P&L.');
  }
};

const ensureExtraMenuItemsAndSqlInvoiceSeeded = async (conn) => {
  const [chk] = await conn.query("SELECT 1 FROM `menuitem` WHERE `Name` = 'Bò Wagyu Úc Nướng Đá' LIMIT 1");
  if (chk.length > 0) return;

  const mainSql = fs.readFileSync(MAIN_SQL_FILE, 'utf8');
  const marker = '-- 12. BỔ SUNG MÓN MỚI VÀO THỰC ĐƠN & DỮ LIỆU HÓA ĐƠN MẪU (IDEMPOTENT)';
  const idx = mainSql.indexOf(marker);
  if (idx !== -1) {
    const endMarker = '-- 13. BỔ SUNG 50 MÓN THỰC ĐƠN MỚI';
    const endIdx = mainSql.indexOf(endMarker);
    const extraSql = endIdx !== -1 ? mainSql.slice(idx, endIdx) : mainSql.slice(idx);
    await conn.query(extraSql);
    console.log('[MIGRATION] ✅ Đã nạp 5 món thực đơn mới & hóa đơn mẫu INV-202612-0013 từ quanlynhahang.sql!');
  }
};

const ensureSection13Seeded = async (conn) => {
  const [chk] = await conn.query("SELECT 1 FROM `menuitem` WHERE `Name` = 'Dẻ Sườn Bò Mỹ Nướng Mật Ong' LIMIT 1");
  if (chk.length > 0) return;

  const mainSql = fs.readFileSync(MAIN_SQL_FILE, 'utf8');
  const marker = '-- 13. BỔ SUNG 50 MÓN THỰC ĐƠN MỚI & 30 HÓA ĐƠN LỊCH SỬ 3 THÁNG TRƯỚC (09-11/2026)';
  const idx = mainSql.indexOf(marker);
  if (idx !== -1) {
    const endMarker = '-- 14. ĐỒNG BỘ TỒN KHO MÓN THEO NGUYÊN LIỆU';
    const endIdx = mainSql.indexOf(endMarker);
    const sql13 = endIdx !== -1 ? mainSql.slice(idx, endIdx) : mainSql.slice(idx);
    await conn.query(sql13);
    console.log('[MIGRATION] ✅ Đã nạp 50 món thực đơn mới & 30 hóa đơn 3 tháng (09–11/2026)!');
  }
};

const ensureSection14Seeded = async (conn) => {
  const [chkInv] = await conn.query("SELECT 1 FROM `invoice` WHERE `InvoiceNumber` = 'INV-202612-0017' LIMIT 1");
  const [chkNullStock] = await conn.query('SELECT 1 FROM `menuitem` WHERE `StockQuantity` IS NULL LIMIT 1');
  if (chkInv.length > 0 && chkNullStock.length === 0) return;

  const mainSql = fs.readFileSync(MAIN_SQL_FILE, 'utf8');
  const marker = '-- 14. ĐỒNG BỘ TỒN KHO MÓN THEO NGUYÊN LIỆU, THÊM KHUYẾN MÃI & HÓA ĐƠN ÁP DỤNG';
  const idx = mainSql.indexOf(marker);
  if (idx !== -1) {
    const endMarker = '-- 15. ĐỐI CHIẾU ĐỊNH LƯỢNG 5 MÓN CÒN LẠI';
    const endIdx = mainSql.indexOf(endMarker);
    const sql14 = endIdx !== -1 ? mainSql.slice(idx, endIdx) : mainSql.slice(idx);
    await conn.query(sql14);
    console.log('[MIGRATION] ✅ Đã đồng bộ tồn kho món theo nguyên liệu, thêm 3 khuyến mãi & 6 hóa đơn áp dụng!');
  }
};

const ensureSection15Reconciled = async (conn) => {
  const [chk] = await conn.query(
    "SELECT 1 FROM `menuitem` WHERE `StockQuantity` IS NULL LIMIT 1"
  );
  if (chk.length === 0) return;

  const mainSql = fs.readFileSync(MAIN_SQL_FILE, 'utf8');
  const marker = '-- 15. ĐỐI CHIẾU ĐỊNH LƯỢNG 5 MÓN CÒN LẠI & ĐỒNG BỘ TOÀN BỘ TỒN KHO MENU - KHO';
  const idx = mainSql.indexOf(marker);
  if (idx !== -1) {
    const endMarker = '-- 16. BỔ SUNG HÓA ĐƠN NGẪU NHIÊN';
    const endIdx = mainSql.indexOf(endMarker);
    const sql15 = endIdx !== -1 ? mainSql.slice(idx, endIdx) : mainSql.slice(idx);
    await conn.query(sql15);
    console.log('[MIGRATION] ✅ Đã đối chiếu & đồng bộ toàn bộ StockQuantity thực đơn với kho nguyên liệu!');
  }
};

const ensureSection16Seeded = async (conn) => {
  const [chk] = await conn.query(
    "SELECT 1 FROM `invoice` WHERE `InvoiceNumber` = 'INV-202610-R001' LIMIT 1"
  );
  if (chk.length > 0) return;

  const mainSql = fs.readFileSync(MAIN_SQL_FILE, 'utf8');
  const marker = '-- 16. BỔ SUNG HÓA ĐƠN NGẪU NHIÊN';
  const idx = mainSql.indexOf(marker);
  if (idx !== -1) {
    const endMarker = '-- 17. BỔ SUNG ĐỦ 4 KHU VỰC';
    const endIdx = mainSql.indexOf(endMarker);
    const sql16 = endIdx !== -1 ? mainSql.slice(idx, endIdx) : mainSql.slice(idx);
    await conn.query(sql16);
    console.log('[MIGRATION] ✅ Đã nạp 27 hóa đơn ngẫu nhiên 3 tháng gần đây (10–12/2026)!');
  }
};

const ensureSection17TablesSeeded = async (conn) => {
  const [chk] = await conn.query(
    "SELECT 1 FROM `table` WHERE `Name` = 'Bàn T2-03' AND `IsActive` = 1 LIMIT 1"
  );
  if (chk.length > 0) return;

  const mainSql = fs.readFileSync(MAIN_SQL_FILE, 'utf8');
  const marker = '-- 17. BỔ SUNG ĐỦ 4 KHU VỰC';
  const idx = mainSql.indexOf(marker);
  if (idx !== -1) {
    await conn.query(mainSql.slice(idx));
    console.log('[MIGRATION] ✅ Đã nạp đủ 4 khu vực & 14 bàn ăn!');
  }
};

const ensureSection17Seeded500Invoices = async (conn) => {
  const [chk] = await conn.query(
    "SELECT 1 FROM `invoice` WHERE `InvoiceNumber` = 'INV-202610-B001' LIMIT 1"
  );
  if (chk.length > 0) return;

  const [tables] = await conn.query(
    'SELECT `TableID` FROM `table` WHERE `IsActive` = 1 ORDER BY `TableID` ASC'
  );
  const [staffRows] = await conn.query(
    "SELECT `StaffID` FROM `staff` WHERE `Username` = 'waiter1' LIMIT 1"
  );
  const [menuRows] = await conn.query(
    "SELECT `MenuItemID`, `Name`, `BasePrice` FROM `menuitem` WHERE `IsAvailable` = 1 AND `BasePrice` > 0 AND `Name` NOT LIKE 'TEST_%'"
  );
  const [promoRows] = await conn.query(
    'SELECT `PromotionID` FROM `promotion` WHERE `IsActive` = 1 ORDER BY `PromotionID` ASC LIMIT 1'
  );

  if (tables.length === 0 || menuRows.length < 3) return;

  const staffId = staffRows[0]?.StaffID || 1;
  const promoId = promoRows[0]?.PromotionID || null;
  const methods = ['CASH', 'VNPAY', 'VIETQR'];

  let seed = 500202612;
  const rand = () => {
    seed = (seed * 1664525 + 1013904223) % 4294967296;
    return seed / 4294967296;
  };
  const pick = (arr) => arr[Math.floor(rand() * arr.length)];
  const randInt = (min, max) => Math.floor(rand() * (max - min + 1)) + min;

  const months = [
    { ym: '2026-10', tag: '202610', maxDay: 31, count: 158 },
    { ym: '2026-11', tag: '202611', maxDay: 30, count: 189 },
    { ym: '2026-12', tag: '202612', maxDay: 16, count: 153 },
  ];

  await conn.beginTransaction();
  try {
    for (const m of months) {
      for (let i = 1; i <= m.count; i++) {
        const day = String(randInt(1, m.maxDay)).padStart(2, '0');
        const hour = randInt(10, 21);
        const min = pick(['05', '15', '25', '35', '45', '55']);
        const startDt = `${m.ym}-${day} ${String(hour).padStart(2, '0')}:${min}:00`;
        const endDt = `${m.ym}-${day} ${String(Math.min(23, hour + 1)).padStart(2, '0')}:${min}:00`;

        const tableId = pick(tables).TableID;
        const guestCount = randInt(2, 6);
        const sesTok = `batch500_${m.tag}_${i}`;
        const joinCode = `B${m.tag.slice(-2)}${String(i).padStart(3, '0')}`;
        const invNo = `INV-${m.tag}-B${String(i).padStart(3, '0')}`;
        const ordNo = `ORD-${m.tag}-B${String(i).padStart(3, '0')}`;

        const [sesRes] = await conn.query(
          'INSERT INTO `session` (`TableID`, `SessionToken`, `JoinCode`, `Status`, `GuestCount`, `StartTime`, `EndTime`, `CreatedAt`) VALUES (?, ?, ?, 2, ?, ?, ?, ?)',
          [tableId, sesTok, joinCode, guestCount, startDt, endDt, startDt]
        );
        const sessionId = sesRes.insertId;

        const [partRes] = await conn.query(
          'INSERT INTO `sessionparticipant` (`SessionID`, `JoinedAt`, `Status`, `GuestName`) VALUES (?, ?, 1, ?)',
          [sessionId, startDt, `Khách ${joinCode}`]
        );
        const participantId = partRes.insertId;

        const [ordRes] = await conn.query(
          'INSERT INTO `order` (`SessionID`, `SourceTableID`, `ParticipantID`, `OrderNumber`, `CreatedByStaffID`, `Status`, `CreatedAt`) VALUES (?, ?, ?, ?, ?, 1, ?)',
          [sessionId, tableId, participantId, ordNo, staffId, startDt]
        );
        const orderId = ordRes.insertId;

        const dishCount = randInt(2, 4);
        const chosen = [];
        const usedIds = new Set();
        while (chosen.length < dishCount) {
          const item = pick(menuRows);
          if (!usedIds.has(item.MenuItemID)) {
            usedIds.add(item.MenuItemID);
            chosen.push({ item, qty: randInt(1, 3) });
          }
        }

        let subTotal = 0;
        const orderLineValues = chosen.map(({ item, qty }) => {
          const unitPrice = parseFloat(item.BasePrice);
          const lineTotal = unitPrice * qty;
          subTotal += lineTotal;
          return [orderId, item.MenuItemID, qty, unitPrice, 0, unitPrice, lineTotal, 6, staffId, startDt];
        });

        await conn.query(
          'INSERT INTO `orderline` (`OrderID`, `MenuItemID`, `Quantity`, `BaseUnitPrice`, `OptionsTotalPrice`, `UnitPrice`, `LineTotal`, `Status`, `HandledByStaffID`, `CreatedAt`) VALUES ?',
          [orderLineValues]
        );

        const [insertedLines] = await conn.query(
          'SELECT ol.`OrderLineID`, m.`Name`, ol.`Quantity`, ol.`UnitPrice`, ol.`LineTotal` FROM `orderline` ol INNER JOIN `menuitem` m ON m.`MenuItemID` = ol.`MenuItemID` WHERE ol.`OrderID` = ?',
          [orderId]
        );

        const vat = Math.round(subTotal * 0.08);
        const svc = Math.round(subTotal * 0.05);
        const applyPromo = promoId && subTotal >= 1000000 && rand() > 0.7;
        const discount = applyPromo ? Math.round(subTotal * 0.1) : 0;
        const total = subTotal + vat + svc - discount;
        const method = pick(methods);

        const [invRes] = await conn.query(
          'INSERT INTO `invoice` (`SessionID`, `RestaurantID`, `PromotionID`, `InvoiceNumber`, `InvoiceDate`, `SubTotal`, `VATAmount`, `ServiceFeeAmount`, `DiscountAmount`, `TotalAmount`, `CreatedAt`) VALUES (?, 1, ?, ?, ?, ?, ?, ?, ?, ?, ?)',
          [sessionId, applyPromo ? promoId : null, invNo, endDt, subTotal, vat, svc, discount, total, endDt]
        );
        const invoiceId = invRes.insertId;

        const invLineValues = insertedLines.map((l) => [
          invoiceId,
          l.OrderLineID,
          l.Name,
          null,
          l.Quantity,
          l.UnitPrice,
          l.LineTotal,
        ]);
        await conn.query(
          'INSERT INTO `invoiceline` (`InvoiceID`, `OrderLineID`, `ItemNameSnapshot`, `OptionsSnapshot`, `Quantity`, `UnitPrice`, `Amount`) VALUES ?',
          [invLineValues]
        );

        await conn.query(
          'INSERT INTO `payment` (`InvoiceID`, `Amount`, `PaymentMethod`, `Status`, `TransactionNo`, `PaidAt`, `Note`) VALUES (?, ?, ?, 1, ?, ?, ?)',
          [invoiceId, total, method, `${method}_500_${invNo}`, endDt, `Thanh toán ${method} - ${invNo}`]
        );
      }
    }
    await conn.commit();
    console.log('[MIGRATION] ✅ Đã nạp thêm 500 hóa đơn ngẫu nhiên cho 3 tháng gần đây (10–12/2026)!');
  } catch (err) {
    await conn.rollback();
    throw err;
  }
};

if (require.main === module) {
  const force = process.argv.includes('--force');
  const allowProdForce = process.argv.includes('--allow-prod-force');
  if (force && process.env.NODE_ENV === 'production' && !allowProdForce) {
    console.error('[MIGRATION] ❌ Chặn chạy --force trên môi trường production (dùng --allow-prod-force nếu thực sự cần).');
    process.exit(1);
  }
  runMigrations({ force })
    .then(() => process.exit(0))
    .catch((err) => {
      console.error('[MIGRATION] ❌ Lỗi migration:', err.message);
      process.exit(1);
    });
}

module.exports = { runMigrations };
