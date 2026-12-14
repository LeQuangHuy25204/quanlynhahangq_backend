'use strict';

const { pool } = require('../config/db');

let simplifiedSchemaEnsured = false;
let supplierTableEnsured = false;

const ensureSimplifiedInventorySchema = async (conn = pool) => {
  if (simplifiedSchemaEnsured) return;
  const [ingCols] = await conn.execute(
    `SELECT COLUMN_NAME FROM INFORMATION_SCHEMA.COLUMNS
     WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = 'ingredient'
       AND COLUMN_NAME IN ('CategoryName', 'UnitCode', 'UnitName')`
  );
  const ingColSet = new Set(ingCols.map((c) => c.COLUMN_NAME));
  if (!ingColSet.has('CategoryName')) {
    await conn.execute(`ALTER TABLE ingredient ADD COLUMN CategoryName varchar(100) NOT NULL DEFAULT 'Thịt tươi sống' AFTER IngredientID`);
    try {
      await conn.execute(`UPDATE ingredient i INNER JOIN ingredient_category c ON i.CategoryID = c.IngredientCategoryID SET i.CategoryName = c.Name`);
    } catch (_) { /* ignore */ }
  }
  if (!ingColSet.has('UnitCode')) {
    await conn.execute(`ALTER TABLE ingredient ADD COLUMN UnitCode varchar(20) NOT NULL DEFAULT 'g' AFTER CategoryName`);
    try {
      await conn.execute(`UPDATE ingredient i INNER JOIN unit u ON i.UnitID = u.UnitID SET i.UnitCode = u.Code`);
    } catch (_) { /* ignore */ }
  }
  if (!ingColSet.has('UnitName')) {
    await conn.execute(`ALTER TABLE ingredient ADD COLUMN UnitName varchar(50) NOT NULL DEFAULT 'Gram' AFTER UnitCode`);
    try {
      await conn.execute(`UPDATE ingredient i INNER JOIN unit u ON i.UnitID = u.UnitID SET i.UnitName = u.Name`);
    } catch (_) { /* ignore */ }
  }

  const [riCols] = await conn.execute(
    `SELECT COLUMN_NAME FROM INFORMATION_SCHEMA.COLUMNS
     WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = 'recipe_ingredient'
       AND COLUMN_NAME IN ('MenuItemID', 'UnitCode')`
  );
  const riColSet = new Set(riCols.map((c) => c.COLUMN_NAME));
  if (!riColSet.has('MenuItemID')) {
    await conn.execute(`ALTER TABLE recipe_ingredient ADD COLUMN MenuItemID bigint(20) DEFAULT NULL AFTER RecipeIngredientID`);
    try {
      await conn.execute(`UPDATE recipe_ingredient ri INNER JOIN recipe r ON ri.RecipeID = r.RecipeID SET ri.MenuItemID = r.MenuItemID`);
    } catch (_) { /* ignore */ }
  }
  if (!riColSet.has('UnitCode')) {
    await conn.execute(`ALTER TABLE recipe_ingredient ADD COLUMN UnitCode varchar(20) NOT NULL DEFAULT 'g' AFTER QuantityRequired`);
    try {
      await conn.execute(`UPDATE recipe_ingredient ri INNER JOIN unit u ON ri.UnitID = u.UnitID SET ri.UnitCode = u.Code`);
    } catch (_) { /* ignore */ }
  }

  const [prdCols] = await conn.execute(
    `SELECT COLUMN_NAME FROM INFORMATION_SCHEMA.COLUMNS
     WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = 'purchase_request_detail' AND COLUMN_NAME = 'UnitCode'`
  );
  if (prdCols.length === 0) {
    await conn.execute(`ALTER TABLE purchase_request_detail ADD COLUMN UnitCode varchar(20) NOT NULL DEFAULT 'g' AFTER RequestedQuantity`);
    try {
      await conn.execute(`UPDATE purchase_request_detail d INNER JOIN unit u ON d.UnitID = u.UnitID SET d.UnitCode = u.Code`);
    } catch (_) { /* ignore */ }
  }

  const nullableAlters = [
    'ALTER TABLE ingredient MODIFY COLUMN CategoryID bigint(20) DEFAULT NULL',
    'ALTER TABLE ingredient MODIFY COLUMN UnitID bigint(20) DEFAULT NULL',
    'ALTER TABLE recipe_ingredient MODIFY COLUMN RecipeID bigint(20) DEFAULT NULL',
    'ALTER TABLE recipe_ingredient MODIFY COLUMN UnitID bigint(20) DEFAULT NULL',
    'ALTER TABLE purchase_request_detail MODIFY COLUMN UnitID bigint(20) DEFAULT NULL',
  ];
  for (const sql of nullableAlters) {
    try {
      await conn.execute(sql);
    } catch (_) { /* ignore */ }
  }
  simplifiedSchemaEnsured = true;
};

const ensureSupplierTable = async (conn = pool) => {
  if (supplierTableEnsured) return;
  await conn.execute(`
    CREATE TABLE IF NOT EXISTS supplier (
      SupplierID int NOT NULL AUTO_INCREMENT,
      RestaurantID int NOT NULL DEFAULT 1,
      Name varchar(150) COLLATE utf8mb4_unicode_ci NOT NULL,
      Phone varchar(30) COLLATE utf8mb4_unicode_ci DEFAULT NULL,
      Email varchar(120) COLLATE utf8mb4_unicode_ci DEFAULT NULL,
      Address varchar(255) COLLATE utf8mb4_unicode_ci DEFAULT NULL,
      CategoryNote varchar(255) COLLATE utf8mb4_unicode_ci DEFAULT NULL,
      IsActive tinyint(1) NOT NULL DEFAULT 1,
      CreatedAt datetime NOT NULL DEFAULT current_timestamp(),
      PRIMARY KEY (SupplierID)
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
  `);
  const [cntRows] = await conn.execute(`SELECT COUNT(*) AS cnt FROM supplier`);
  if (Number(cntRows[0]?.cnt || 0) === 0) {
    const seeds = [
      ['Công ty Thực phẩm Bò Mỹ An Phát', '0901223344', 'anphat.beef@bbqsupplier.vn', 'KCN Tân Bình, TP.HCM', 'Thịt bò Mỹ/Úc, thịt heo Iberico'],
      ['Hải Sản Tươi Sống Biển Đông', '0903556677', 'haisan@biendong.vn', 'Chợ Bình Điền, Quận 8, TP.HCM', 'Tôm càng, mực lá, bạch tuộc, hàu, cá hồi'],
      ['Nông Sản Đà Lạt Xanh', '0912889900', 'sales@dalatxanh.vn', 'Quận Thủ Đức, TP.HCM', 'Rau cuốn, cải thảo, nấm kim châm, nấm đùi gà'],
      ['Đại Lý Đồ Uống & Gia Vị Sài Gòn', '0987654321', 'giaohang@saigondrink.vn', 'Quận 5, TP.HCM', 'Bia, nước ngọt, rượu Soju, nước cốt lẩu & gia vị'],
    ];
    for (const [name, phone, email, addr, note] of seeds) {
      await conn.execute(
        `INSERT INTO supplier (RestaurantID, Name, Phone, Email, Address, CategoryNote, IsActive) VALUES (1, ?, ?, ?, ?, ?, 1)`,
        [name, phone, email, addr, note]
      );
    }
  }
  supplierTableEnsured = true;
};

// ── Ingredients ────────────────────────────────────────────────
const findAllIngredients = async (conn = pool) => {
  const [rows] = await conn.execute(
    `SELECT i.*,
            (i.ActualStock - i.ReservedStock) AS AvailableStock,
            CASE WHEN (i.ActualStock - i.ReservedStock) <= i.MinStock THEN 1 ELSE 0 END AS IsLowStock,
            CASE WHEN i.ExpiryDate IS NOT NULL AND i.ExpiryDate <= DATE_ADD(CURDATE(), INTERVAL 7 DAY) THEN 1 ELSE 0 END AS IsNearExpiry
     FROM ingredient i
     ORDER BY IsLowStock DESC, IsNearExpiry DESC, i.Name ASC`
  );
  return rows;
};

const insertIngredient = async ({ categoryName, unitCode, unitName, code, name, actualStock, minStock, costPerUnit, expiryDate }, conn = pool) => {
  const [res] = await conn.execute(
    `INSERT INTO ingredient (CategoryName, UnitCode, UnitName, Code, Name, ActualStock, ReservedStock, MinStock, CostPerUnit, ExpiryDate, IsActive)
     VALUES (?, ?, ?, ?, ?, ?, 0, ?, ?, ?, 1)`,
    [categoryName, unitCode, unitName, code, name, actualStock, minStock, costPerUnit, expiryDate]
  );
  return res.insertId;
};

const updateIngredientById = async (ingredientId, { categoryName, unitCode, unitName, name, minStock, costPerUnit, expiryDate, isActive }, conn = pool) => {
  await conn.execute(
    `UPDATE ingredient
     SET CategoryName = COALESCE(?, CategoryName),
         UnitCode = COALESCE(?, UnitCode),
         UnitName = COALESCE(?, UnitName),
         Name = COALESCE(?, Name),
         MinStock = COALESCE(?, MinStock),
         CostPerUnit = COALESCE(?, CostPerUnit),
         ExpiryDate = ?,
         IsActive = COALESCE(?, IsActive)
     WHERE IngredientID = ?`,
    [categoryName, unitCode, unitName, name, minStock, costPerUnit, expiryDate, isActive, ingredientId]
  );
};

const findIngredientForUpdate = async (ingredientId, conn) => {
  const [rows] = await conn.execute(`SELECT * FROM ingredient WHERE IngredientID = ? FOR UPDATE`, [ingredientId]);
  return rows[0] || null;
};

const findIngredientStockForUpdate = async (ingredientId, conn) => {
  const [rows] = await conn.execute(
    `SELECT IngredientID, Name, ActualStock, ReservedStock, MinStock FROM ingredient WHERE IngredientID = ? FOR UPDATE`,
    [ingredientId]
  );
  return rows[0] || null;
};

const findIngredientActualReservedForUpdate = async (ingredientId, conn) => {
  const [rows] = await conn.execute(
    `SELECT ActualStock, ReservedStock FROM ingredient WHERE IngredientID = ? FOR UPDATE`,
    [ingredientId]
  );
  return rows[0] || null;
};

const findIngredientUnitAndStock = async (ingredientId, conn) => {
  const [rows] = await conn.execute(
    `SELECT UnitCode, ActualStock, ReservedStock FROM ingredient WHERE IngredientID = ?`,
    [ingredientId]
  );
  return rows[0] || null;
};

const updateIngredientActualCostExpiry = async (ingredientId, { actualStock, unitCost, expiryDate }, conn) => {
  await conn.execute(
    `UPDATE ingredient SET ActualStock = ?, CostPerUnit = CASE WHEN ? > 0 THEN ? ELSE CostPerUnit END, ExpiryDate = COALESCE(?, ExpiryDate) WHERE IngredientID = ?`,
    [actualStock, unitCost, unitCost, expiryDate, ingredientId]
  );
};

const updateIngredientActualStock = async (ingredientId, actualStock, conn) => {
  await conn.execute(`UPDATE ingredient SET ActualStock = ? WHERE IngredientID = ?`, [actualStock, ingredientId]);
};

const updateIngredientReservedStock = async (ingredientId, reservedStock, conn) => {
  await conn.execute(`UPDATE ingredient SET ReservedStock = ? WHERE IngredientID = ?`, [reservedStock, ingredientId]);
};

const updateIngredientActualAndReserved = async (ingredientId, actualStock, reservedStock, conn) => {
  await conn.execute(
    `UPDATE ingredient SET ActualStock = ?, ReservedStock = ? WHERE IngredientID = ?`,
    [actualStock, reservedStock, ingredientId]
  );
};

// ── Stock Receipts & Inventory Transactions ────────────────────
const insertStockReceipt = async ({ receiptCode, purchaseRequestId = null, createdBy, supplierName, totalCost, note }, conn) => {
  if (purchaseRequestId !== null) {
    const [rec] = await conn.execute(
      `INSERT INTO stock_receipt (ReceiptCode, PurchaseRequestID, CreatedBy, SupplierName, TotalCost, Note) VALUES (?, ?, ?, ?, ?, ?)`,
      [receiptCode, purchaseRequestId, createdBy, supplierName, totalCost, note]
    );
    return rec.insertId;
  }
  const [rec] = await conn.execute(
    `INSERT INTO stock_receipt (ReceiptCode, CreatedBy, SupplierName, TotalCost, Note) VALUES (?, ?, ?, ?, ?)`,
    [receiptCode, createdBy, supplierName, totalCost, note]
  );
  return rec.insertId;
};

const updateStockReceiptTotalCost = async (receiptId, totalCost, conn) => {
  await conn.execute(`UPDATE stock_receipt SET TotalCost = ? WHERE ReceiptID = ?`, [totalCost, receiptId]);
};

const insertStockReceiptDetail = async ({ receiptId, ingredientId, quantity, unitCost, expiryDate = undefined }, conn) => {
  if (expiryDate !== undefined) {
    await conn.execute(
      `INSERT INTO stock_receipt_detail (ReceiptID, IngredientID, Quantity, UnitCost, ExpiryDate) VALUES (?, ?, ?, ?, ?)`,
      [receiptId, ingredientId, quantity, unitCost, expiryDate]
    );
    return;
  }
  await conn.execute(
    `INSERT INTO stock_receipt_detail (ReceiptID, IngredientID, Quantity, UnitCost) VALUES (?, ?, ?, ?)`,
    [receiptId, ingredientId, quantity, unitCost]
  );
};

const insertInventoryTransaction = async (
  { ingredientId, transactionType, quantity, beforeActual, afterActual, beforeReserved, afterReserved, referenceType, referenceId = undefined, staffId, note },
  conn
) => {
  if (referenceId !== undefined) {
    await conn.execute(
      `INSERT INTO inventory_transaction (IngredientID, TransactionType, Quantity, BeforeActualStock, AfterActualStock, BeforeReservedStock, AfterReservedStock, ReferenceType, ReferenceID, StaffID, Note)
       VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)`,
      [ingredientId, transactionType, quantity, beforeActual, afterActual, beforeReserved, afterReserved, referenceType, referenceId, staffId, note]
    );
    return;
  }
  await conn.execute(
    `INSERT INTO inventory_transaction (IngredientID, TransactionType, Quantity, BeforeActualStock, AfterActualStock, BeforeReservedStock, AfterReservedStock, ReferenceType, StaffID, Note)
     VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)`,
    [ingredientId, transactionType, quantity, beforeActual, afterActual, beforeReserved, afterReserved, referenceType, staffId, note]
  );
};

const findInventoryTransactions = async (ingredientId = null, conn = pool) => {
  const params = [];
  let sql = `SELECT t.*, i.Name AS IngredientName, i.Code AS IngredientCode, s.FullName AS StaffName
             FROM inventory_transaction t
             INNER JOIN ingredient i ON t.IngredientID = i.IngredientID
             LEFT JOIN staff s ON t.StaffID = s.StaffID`;
  if (ingredientId) {
    sql += ` WHERE t.IngredientID = ?`;
    params.push(Number(ingredientId));
  }
  sql += ` ORDER BY t.TransactionID DESC LIMIT 150`;
  const [rows] = await conn.execute(sql, params);
  return rows;
};

const countOrderLineConsumeTx = async (orderLineId, conn) => {
  const [[row]] = await conn.execute(
    `SELECT COUNT(*) AS cnt FROM inventory_transaction WHERE ReferenceType = 'ORDER_LINE' AND ReferenceID = ? AND TransactionType = 'CONSUME'`,
    [orderLineId]
  );
  return Number(row?.cnt || 0);
};

const countOrderLineConsumeOrReleaseTx = async (orderLineId, conn) => {
  const [[row]] = await conn.execute(
    `SELECT
       SUM(CASE WHEN TransactionType = 'CONSUME' THEN 1 ELSE 0 END) AS consumedCnt,
       SUM(CASE WHEN TransactionType = 'RELEASE_RESERVE' THEN 1 ELSE 0 END) AS releasedCnt
     FROM inventory_transaction
     WHERE ReferenceType = 'ORDER_LINE' AND ReferenceID = ?`,
    [orderLineId]
  );
  return {
    consumedCnt: Number(row?.consumedCnt || 0),
    releasedCnt: Number(row?.releasedCnt || 0),
  };
};

const findReservedTotalsByOrderLine = async (orderLineId, conn) => {
  const [rows] = await conn.execute(
    `SELECT IngredientID, SUM(Quantity) AS TotalQty
     FROM inventory_transaction
     WHERE ReferenceType = 'ORDER_LINE' AND ReferenceID = ? AND TransactionType = 'RESERVE'
     GROUP BY IngredientID`,
    [orderLineId]
  );
  return rows;
};

// ── Recipes & Depleted Menu Items ──────────────────────────────
const findRecipeIngredientsByMenuItem = async (menuItemId, conn = pool) => {
  const [items] = await conn.execute(
    `SELECT ri.*, i.Name AS IngredientName, i.Code AS IngredientCode, COALESCE(ri.UnitCode, i.UnitCode) AS UnitCode, ov.Name AS OptionValueName
     FROM recipe_ingredient ri
     INNER JOIN ingredient i ON ri.IngredientID = i.IngredientID
     LEFT JOIN option_value ov ON ri.OptionValueID = ov.OptionValueID
     WHERE ri.MenuItemID = ?
     ORDER BY ri.RecipeIngredientID ASC`,
    [menuItemId]
  );
  return items;
};

const deleteRecipeByMenuItem = async (menuItemId, conn) => {
  await conn.execute(`DELETE FROM recipe_ingredient WHERE MenuItemID = ?`, [menuItemId]);
};

const insertRecipeIngredient = async ({ menuItemId, ingredientId, optionValueId, quantityRequired, unitCode }, conn) => {
  await conn.execute(
    `INSERT INTO recipe_ingredient (MenuItemID, IngredientID, OptionValueID, QuantityRequired, UnitCode)
     VALUES (?, ?, ?, ?, ?)`,
    [menuItemId, ingredientId, optionValueId, quantityRequired, unitCode]
  );
};

const findRecipeRequirementsForOrderLine = async (menuItemId, optionValueIds = [], conn) => {
  const optIds = Array.isArray(optionValueIds) ? optionValueIds.map(Number).filter(Boolean) : [];
  let riQuery = `SELECT IngredientID, QuantityRequired FROM recipe_ingredient WHERE MenuItemID = ? AND OptionValueID IS NULL`;
  const riParams = [menuItemId];
  if (optIds.length > 0) {
    const ph = optIds.map(() => '?').join(', ');
    riQuery = `SELECT IngredientID, QuantityRequired FROM recipe_ingredient WHERE MenuItemID = ? AND (OptionValueID IS NULL OR OptionValueID IN (${ph}))`;
    riParams.push(...optIds);
  }
  const [rows] = await conn.execute(riQuery, riParams);
  return rows;
};

const findDepletedMenuItemIds = async (ingredientId, remainingAvail, conn) => {
  const [rows] = await conn.execute(
    `SELECT DISTINCT ri.MenuItemID
     FROM recipe_ingredient ri
     INNER JOIN menuitem m ON m.MenuItemID = ri.MenuItemID
     WHERE ri.IngredientID = ? AND ri.OptionValueID IS NULL AND ri.QuantityRequired > ? AND m.IsAvailable = 1`,
    [ingredientId, remainingAvail]
  );
  return rows;
};

const disableMenuItem = async (menuItemId, conn) => {
  await conn.execute(`UPDATE menuitem SET IsAvailable = 0 WHERE MenuItemID = ?`, [menuItemId]);
};

const insertNotificationInTx = async ({ targetRole, type, title, message, referenceType, referenceId }, conn) => {
  await conn.execute(
    `INSERT INTO notification (TargetRole, Type, Title, Message, ReferenceType, ReferenceID)
     VALUES (?, ?, ?, ?, ?, ?)`,
    [targetRole, type, title, message, referenceType, referenceId]
  );
};

// ── Purchase Requests ──────────────────────────────────────────
const findPurchaseRequests = async (conn = pool) => {
  const [rows] = await conn.execute(
    `SELECT pr.*, s1.FullName AS RequestedByName, s2.FullName AS ReviewedByName
     FROM purchase_request pr
     INNER JOIN staff s1 ON pr.RequestedBy = s1.StaffID
     LEFT JOIN staff s2 ON pr.ReviewedBy = s2.StaffID
     ORDER BY pr.RequestID DESC LIMIT 100`
  );
  return rows;
};

const findAllPurchaseRequestDetails = async (conn = pool) => {
  const [rows] = await conn.execute(
    `SELECT d.*, i.Name AS IngredientName, i.Code AS IngredientCode, COALESCE(d.UnitCode, i.UnitCode) AS UnitCode,
            (i.ActualStock - i.ReservedStock) AS CurrentAvailableStock
     FROM purchase_request_detail d
     INNER JOIN ingredient i ON d.IngredientID = i.IngredientID`
  );
  return rows;
};

const insertPurchaseRequest = async ({ requestCode, requestedBy, reason }, conn) => {
  const [pr] = await conn.execute(
    `INSERT INTO purchase_request (RequestCode, RequestedBy, Status, Reason) VALUES (?, ?, 'PENDING', ?)`,
    [requestCode, requestedBy, reason]
  );
  return pr.insertId;
};

const insertPurchaseRequestDetail = async ({ requestId, ingredientId, currentStockSnapshot, requestedQuantity, unitCode, note }, conn) => {
  await conn.execute(
    `INSERT INTO purchase_request_detail (RequestID, IngredientID, CurrentStockSnapshot, RequestedQuantity, UnitCode, Note)
     VALUES (?, ?, ?, ?, ?, ?)`,
    [requestId, ingredientId, currentStockSnapshot, requestedQuantity, unitCode, note]
  );
};

const updatePurchaseRequestReview = async (requestId, { status, reviewedBy, reviewNote }, conn) => {
  await conn.execute(
    `UPDATE purchase_request SET Status = ?, ReviewedBy = ?, ReviewedAt = NOW(), ReviewNote = ? WHERE RequestID = ?`,
    [status, reviewedBy, reviewNote, requestId]
  );
};

const findPurchaseRequestDetailsById = async (requestId, conn) => {
  const [rows] = await conn.execute(
    `SELECT DetailID, RequestedQuantity FROM purchase_request_detail WHERE RequestID = ?`,
    [requestId]
  );
  return rows;
};

const updatePurchaseRequestDetailApprovedQty = async (detailId, approvedQuantity, conn) => {
  await conn.execute(
    `UPDATE purchase_request_detail SET ApprovedQuantity = ? WHERE DetailID = ?`,
    [approvedQuantity, detailId]
  );
};

const findPurchaseRequestForUpdate = async (requestId, conn) => {
  const [rows] = await conn.execute(`SELECT * FROM purchase_request WHERE RequestID = ? FOR UPDATE`, [requestId]);
  return rows[0] || null;
};

const findPurchaseRequestImportDetails = async (requestId, conn) => {
  const [rows] = await conn.execute(
    `SELECT d.*, i.ActualStock, i.ReservedStock, i.CostPerUnit FROM purchase_request_detail d INNER JOIN ingredient i ON d.IngredientID = i.IngredientID WHERE d.RequestID = ?`,
    [requestId]
  );
  return rows;
};

const completePurchaseRequestStatus = async (requestId, staffId, conn) => {
  await conn.execute(
    `UPDATE purchase_request SET Status = 'COMPLETED', ReviewedBy = COALESCE(ReviewedBy, ?), ReviewedAt = COALESCE(ReviewedAt, NOW()) WHERE RequestID = ?`,
    [staffId, requestId]
  );
};

// ── Suppliers ──────────────────────────────────────────────────
const findAllSuppliers = async (conn = pool) => {
  const [rows] = await conn.execute(`SELECT * FROM supplier ORDER BY IsActive DESC, SupplierID DESC`);
  return rows;
};

const insertSupplier = async ({ name, phone, email, address, categoryNote }, conn = pool) => {
  const [res] = await conn.execute(
    `INSERT INTO supplier (RestaurantID, Name, Phone, Email, Address, CategoryNote, IsActive) VALUES (1, ?, ?, ?, ?, ?, 1)`,
    [name, phone, email, address, categoryNote]
  );
  return res.insertId;
};

const updateSupplierById = async (supplierId, { name, phone, email, address, categoryNote, isActive }, conn = pool) => {
  await conn.execute(
    `UPDATE supplier
     SET Name = COALESCE(?, Name),
         Phone = COALESCE(?, Phone),
         Email = COALESCE(?, Email),
         Address = COALESCE(?, Address),
         CategoryNote = COALESCE(?, CategoryNote),
         IsActive = COALESCE(?, IsActive)
     WHERE SupplierID = ?`,
    [name, phone, email, address, categoryNote, isActive, supplierId]
  );
};

module.exports = {
  ensureSimplifiedInventorySchema,
  ensureSupplierTable,
  findAllIngredients,
  insertIngredient,
  updateIngredientById,
  findIngredientForUpdate,
  findIngredientStockForUpdate,
  findIngredientActualReservedForUpdate,
  findIngredientUnitAndStock,
  updateIngredientActualCostExpiry,
  updateIngredientActualStock,
  updateIngredientReservedStock,
  updateIngredientActualAndReserved,
  insertStockReceipt,
  updateStockReceiptTotalCost,
  insertStockReceiptDetail,
  insertInventoryTransaction,
  findInventoryTransactions,
  countOrderLineConsumeTx,
  countOrderLineConsumeOrReleaseTx,
  findReservedTotalsByOrderLine,
  findRecipeIngredientsByMenuItem,
  deleteRecipeByMenuItem,
  insertRecipeIngredient,
  findRecipeRequirementsForOrderLine,
  findDepletedMenuItemIds,
  disableMenuItem,
  insertNotificationInTx,
  findPurchaseRequests,
  findAllPurchaseRequestDetails,
  insertPurchaseRequest,
  insertPurchaseRequestDetail,
  updatePurchaseRequestReview,
  findPurchaseRequestDetailsById,
  updatePurchaseRequestDetailApprovedQty,
  findPurchaseRequestForUpdate,
  findPurchaseRequestImportDetails,
  completePurchaseRequestStatus,
  findAllSuppliers,
  insertSupplier,
  updateSupplierById,
};
