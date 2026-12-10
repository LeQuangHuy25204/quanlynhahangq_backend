'use strict';

const { pool } = require('../config/db');
const activityLogService = require('./activityLog.service');
const { emitToRole, emitToStaff } = require('../utils/socket');
const { LOG_SEVERITY, PURCHASE_REQUEST_STATUS } = require('../constants/status');

const listUnitsAndCategories = async () => {
  const [units] = await pool.execute(`SELECT * FROM unit ORDER BY UnitID ASC`);
  const [categories] = await pool.execute(`SELECT * FROM ingredient_category ORDER BY IngredientCategoryID ASC`);
  return { units, categories };
};

const listIngredients = async () => {
  const [rows] = await pool.execute(
    `SELECT i.*, c.Name AS CategoryName, u.Code AS UnitCode, u.Name AS UnitName,
            (i.ActualStock - i.ReservedStock) AS AvailableStock,
            CASE WHEN (i.ActualStock - i.ReservedStock) <= i.MinStock THEN 1 ELSE 0 END AS IsLowStock,
            CASE WHEN i.ExpiryDate IS NOT NULL AND i.ExpiryDate <= DATE_ADD(CURDATE(), INTERVAL 7 DAY) THEN 1 ELSE 0 END AS IsNearExpiry
     FROM ingredient i
     INNER JOIN ingredient_category c ON i.CategoryID = c.IngredientCategoryID
     INNER JOIN unit u ON i.UnitID = u.UnitID
     ORDER BY IsLowStock DESC, IsNearExpiry DESC, i.Name ASC`
  );
  return rows;
};

const createIngredient = async (data, actorUser) => {
  const { categoryId, unitId, code, name, actualStock = 0, minStock = 5, costPerUnit = 0, expiryDate = null } = data;
  if (!categoryId || !unitId || !code || !name) {
    throw Object.assign(new Error('categoryId, unitId, code và name là bắt buộc.'), { statusCode: 400 });
  }
  const [res] = await pool.execute(
    `INSERT INTO ingredient (CategoryID, UnitID, Code, Name, ActualStock, ReservedStock, MinStock, CostPerUnit, ExpiryDate, IsActive)
     VALUES (?, ?, ?, ?, ?, 0, ?, ?, ?, 1)`,
    [categoryId, unitId, String(code).trim(), String(name).trim(), parseFloat(actualStock) || 0, parseFloat(minStock) || 5, parseFloat(costPerUnit) || 0, expiryDate || null]
  );
  await activityLogService.logStaffAction(actorUser, {
    entityType: 'Ingredient',
    entityId: res.insertId,
    action: 'INGREDIENT_CREATE',
    severity: LOG_SEVERITY.INFO,
    description: `Thêm nguyên liệu "${name}" (${code}).`,
  });
  return { ingredientId: res.insertId };
};

const updateIngredient = async (ingredientId, data) => {
  const { categoryId, unitId, name, minStock, costPerUnit, expiryDate, isActive } = data;
  await pool.execute(
    `UPDATE ingredient
     SET CategoryID = COALESCE(?, CategoryID),
         UnitID = COALESCE(?, UnitID),
         Name = COALESCE(?, Name),
         MinStock = COALESCE(?, MinStock),
         CostPerUnit = COALESCE(?, CostPerUnit),
         ExpiryDate = ?,
         IsActive = COALESCE(?, IsActive)
     WHERE IngredientID = ?`,
    [
      categoryId || null, unitId || null, name ? String(name).trim() : null,
      minStock !== undefined ? parseFloat(minStock) : null,
      costPerUnit !== undefined ? parseFloat(costPerUnit) : null,
      expiryDate !== undefined ? (expiryDate || null) : null,
      isActive !== undefined ? (isActive ? 1 : 0) : null,
      ingredientId,
    ]
  );
  return { ingredientId: Number(ingredientId) };
};

const adjustOrImportStock = async ({ ingredientId, type, quantity, unitCost = 0, supplierName = '', expiryDate = null, note = '' }, actorUser) => {
  const qty = parseFloat(quantity);
  if (!ingredientId || isNaN(qty) || qty === 0) {
    throw Object.assign(new Error('ingredientId và số lượng hợp lệ là bắt buộc.'), { statusCode: 400 });
  }
  const conn = await pool.getConnection();
  try {
    await conn.beginTransaction();
    const [rows] = await conn.execute(`SELECT * FROM ingredient WHERE IngredientID = ? FOR UPDATE`, [ingredientId]);
    const ing = rows[0];
    if (!ing) throw Object.assign(new Error('Không tìm thấy nguyên liệu.'), { statusCode: 404 });

    const beforeActual = parseFloat(ing.ActualStock);
    const beforeReserved = parseFloat(ing.ReservedStock);
    let afterActual = beforeActual;

    if (type === 'IMPORT') {
      afterActual = beforeActual + Math.abs(qty);
    } else if (type === 'EXPORT') {
      if (beforeActual - beforeReserved < Math.abs(qty)) {
        throw Object.assign(new Error(`Không đủ tồn kho khả dụng để xuất "${ing.Name}".`), { statusCode: 409 });
      }
      afterActual = beforeActual - Math.abs(qty);
    } else {
      // ADJUST: quantity is delta or target
      afterActual = Math.max(beforeReserved, beforeActual + qty);
    }

    await conn.execute(
      `UPDATE ingredient SET ActualStock = ?, CostPerUnit = CASE WHEN ? > 0 THEN ? ELSE CostPerUnit END, ExpiryDate = COALESCE(?, ExpiryDate) WHERE IngredientID = ?`,
      [afterActual, parseFloat(unitCost) || 0, parseFloat(unitCost) || 0, expiryDate || null, ingredientId]
    );

    if (type === 'IMPORT') {
      const receiptCode = `NK-${Date.now().toString().slice(-6)}`;
      const [rec] = await conn.execute(
        `INSERT INTO stock_receipt (ReceiptCode, CreatedBy, SupplierName, TotalCost, Note) VALUES (?, ?, ?, ?, ?)`,
        [receiptCode, actorUser.staffId, supplierName || 'Nhập trực tiếp', Math.abs(qty) * (parseFloat(unitCost) || parseFloat(ing.CostPerUnit) || 0), note || 'Nhập kho nguyên liệu']
      );
      await conn.execute(
        `INSERT INTO stock_receipt_detail (ReceiptID, IngredientID, Quantity, UnitCost, ExpiryDate) VALUES (?, ?, ?, ?, ?)`,
        [rec.insertId, ingredientId, Math.abs(qty), parseFloat(unitCost) || parseFloat(ing.CostPerUnit) || 0, expiryDate || null]
      );
    }

    await conn.execute(
      `INSERT INTO inventory_transaction (IngredientID, TransactionType, Quantity, BeforeActualStock, AfterActualStock, BeforeReservedStock, AfterReservedStock, ReferenceType, StaffID, Note)
       VALUES (?, ?, ?, ?, ?, ?, ?, 'MANUAL', ?, ?)`,
      [ingredientId, type, Math.abs(qty), beforeActual, afterActual, beforeReserved, beforeReserved, actorUser.staffId, note || type]
    );

    await conn.commit();
    await activityLogService.logStaffAction(actorUser, {
      entityType: 'Ingredient',
      entityId: Number(ingredientId),
      action: type === 'IMPORT' ? 'INVENTORY_IMPORT' : type === 'EXPORT' ? 'INVENTORY_EXPORT' : 'INVENTORY_ADJUST',
      severity: type === 'EXPORT' ? LOG_SEVERITY.WARNING : LOG_SEVERITY.INFO,
      description: `${type === 'IMPORT' ? 'Nhập kho' : type === 'EXPORT' ? 'Xuất kho' : 'Điều chỉnh'} nguyên liệu "${ing.Name}" (${Math.abs(qty)}).`,
      oldValue: { actualStock: beforeActual },
      newValue: { actualStock: afterActual },
    });
    emitToStaff('inventory:updated', { ingredientId: Number(ingredientId), actualStock: afterActual });
    return { ingredientId: Number(ingredientId), beforeActual, afterActual };
  } catch (err) {
    await conn.rollback();
    throw err;
  } finally {
    conn.release();
  }
};

const listTransactions = async (ingredientId = null) => {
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
  const [rows] = await pool.execute(sql, params);
  return rows;
};

// ── RECIPES (ĐỊNH LƯỢNG MÓN) ─────────────────────────────────────────

const getRecipeByMenuItem = async (menuItemId) => {
  const [rRows] = await pool.execute(`SELECT * FROM recipe WHERE MenuItemID = ? LIMIT 1`, [menuItemId]);
  if (rRows.length === 0) return { menuItemId: Number(menuItemId), note: '', ingredients: [] };
  const recipe = rRows[0];
  const [items] = await pool.execute(
    `SELECT ri.*, i.Name AS IngredientName, i.Code AS IngredientCode, u.Code AS UnitCode, ov.Name AS OptionValueName
     FROM recipe_ingredient ri
     INNER JOIN ingredient i ON ri.IngredientID = i.IngredientID
     INNER JOIN unit u ON ri.UnitID = u.UnitID
     LEFT JOIN option_value ov ON ri.OptionValueID = ov.OptionValueID
     WHERE ri.RecipeID = ?
     ORDER BY ri.RecipeIngredientID ASC`,
    [recipe.RecipeID]
  );
  return { recipeId: recipe.RecipeID, menuItemId: Number(menuItemId), note: recipe.Note || '', ingredients: items };
};

const saveRecipe = async (menuItemId, { note = '', ingredients = [] }, actorUser) => {
  const conn = await pool.getConnection();
  try {
    await conn.beginTransaction();
    let [rRows] = await conn.execute(`SELECT RecipeID FROM recipe WHERE MenuItemID = ? LIMIT 1`, [menuItemId]);
    let recipeId;
    if (rRows.length === 0) {
      const [ins] = await conn.execute(`INSERT INTO recipe (MenuItemID, Note) VALUES (?, ?)`, [menuItemId, note]);
      recipeId = ins.insertId;
    } else {
      recipeId = rRows[0].RecipeID;
      await conn.execute(`UPDATE recipe SET Note = ? WHERE RecipeID = ?`, [note, recipeId]);
    }
    await conn.execute(`DELETE FROM recipe_ingredient WHERE RecipeID = ?`, [recipeId]);
    for (const row of ingredients) {
      if (!row.ingredientId || !row.quantityRequired || parseFloat(row.quantityRequired) <= 0) continue;
      await conn.execute(
        `INSERT INTO recipe_ingredient (RecipeID, IngredientID, OptionValueID, QuantityRequired, UnitID)
         VALUES (?, ?, ?, ?, ?)`,
        [recipeId, row.ingredientId, row.optionValueId || null, parseFloat(row.quantityRequired), row.unitId || 1]
      );
    }
    await conn.commit();
    await activityLogService.logStaffAction(actorUser, {
      entityType: 'Recipe',
      entityId: Number(menuItemId),
      action: 'RECIPE_UPDATE',
      severity: LOG_SEVERITY.INFO,
      description: `Cập nhật định lượng nguyên liệu cho món #${menuItemId} (${ingredients.length} thành phần).`,
    });
    return { recipeId, menuItemId: Number(menuItemId) };
  } catch (err) {
    await conn.rollback();
    throw err;
  } finally {
    conn.release();
  }
};

// ── PURCHASE REQUESTS (BẾP YÊU CẦU NHẬP KHO -> QUẢN LÝ DUYỆT & NHẬP) ─

const listPurchaseRequests = async () => {
  const [reqs] = await pool.execute(
    `SELECT pr.*, s1.FullName AS RequestedByName, s2.FullName AS ReviewedByName
     FROM purchase_request pr
     INNER JOIN staff s1 ON pr.RequestedBy = s1.StaffID
     LEFT JOIN staff s2 ON pr.ReviewedBy = s2.StaffID
     ORDER BY pr.RequestID DESC LIMIT 100`
  );
  if (reqs.length === 0) return [];
  const [details] = await pool.execute(
    `SELECT d.*, i.Name AS IngredientName, i.Code AS IngredientCode, u.Code AS UnitCode,
            (i.ActualStock - i.ReservedStock) AS CurrentAvailableStock
     FROM purchase_request_detail d
     INNER JOIN ingredient i ON d.IngredientID = i.IngredientID
     INNER JOIN unit u ON d.UnitID = u.UnitID`
  );
  const detMap = new Map();
  for (const d of details) {
    if (!detMap.has(d.RequestID)) detMap.set(d.RequestID, []);
    detMap.get(d.RequestID).push(d);
  }
  return reqs.map((r) => ({ ...r, details: detMap.get(r.RequestID) || [] }));
};

const createPurchaseRequest = async ({ reason, items = [] }, actorUser) => {
  if (!reason || !Array.isArray(items) || items.length === 0) {
    throw Object.assign(new Error('Lý do và ít nhất 1 nguyên liệu là bắt buộc.'), { statusCode: 400 });
  }
  const conn = await pool.getConnection();
  try {
    await conn.beginTransaction();
    const code = `YC-${Date.now().toString().slice(-6)}`;
    const [pr] = await conn.execute(
      `INSERT INTO purchase_request (RequestCode, RequestedBy, Status, Reason) VALUES (?, ?, 'PENDING', ?)`,
      [code, actorUser.staffId, String(reason).trim()]
    );
    for (const it of items) {
      const [ingRows] = await conn.execute(`SELECT UnitID, ActualStock, ReservedStock FROM ingredient WHERE IngredientID = ?`, [it.ingredientId]);
      if (!ingRows.length) continue;
      const avail = parseFloat(ingRows[0].ActualStock) - parseFloat(ingRows[0].ReservedStock);
      await conn.execute(
        `INSERT INTO purchase_request_detail (RequestID, IngredientID, CurrentStockSnapshot, RequestedQuantity, UnitID, Note)
         VALUES (?, ?, ?, ?, ?, ?)`,
        [pr.insertId, it.ingredientId, avail, parseFloat(it.requestedQuantity), ingRows[0].UnitID, it.note || null]
      );
    }
    await conn.execute(
      `INSERT INTO notification (TargetRole, Type, Title, Message, ReferenceType, ReferenceID)
       VALUES ('RestaurantAdmin', 'PURCHASE_REQUEST', 'Yêu cầu nhập nguyên liệu từ Bếp', ?, 'PurchaseRequest', ?)`,
      [`${actorUser.fullName} gửi phiếu ${code}: ${reason}`, pr.insertId]
    );
    await conn.commit();
    await activityLogService.logStaffAction(actorUser, {
      entityType: 'PurchaseRequest',
      entityId: pr.insertId,
      action: 'PURCHASE_REQUEST_CREATE',
      severity: LOG_SEVERITY.INFO,
      description: `Bếp gửi yêu cầu nhập kho ${code} (${items.length} nguyên liệu): ${reason}`,
      newValue: { requestCode: code, itemsCount: items.length },
    });
    emitToRole('RestaurantAdmin', 'purchase_request:created', { requestId: pr.insertId, requestCode: code, reason });
    return { requestId: pr.insertId, requestCode: code };
  } catch (err) {
    await conn.rollback();
    throw err;
  } finally {
    conn.release();
  }
};

const reviewPurchaseRequest = async (requestId, { status, reviewNote = '', approvedQuantities = {} }, actorUser) => {
  if (![PURCHASE_REQUEST_STATUS.APPROVED, PURCHASE_REQUEST_STATUS.REJECTED].includes(status)) {
    throw Object.assign(new Error('Trạng thái duyệt không hợp lệ (APPROVED hoặc REJECTED).'), { statusCode: 400 });
  }
  const conn = await pool.getConnection();
  try {
    await conn.beginTransaction();
    await conn.execute(
      `UPDATE purchase_request SET Status = ?, ReviewedBy = ?, ReviewedAt = NOW(), ReviewNote = ? WHERE RequestID = ?`,
      [status, actorUser.staffId, reviewNote || null, requestId]
    );
    if (status === PURCHASE_REQUEST_STATUS.APPROVED) {
      const [details] = await conn.execute(`SELECT DetailID, RequestedQuantity FROM purchase_request_detail WHERE RequestID = ?`, [requestId]);
      for (const d of details) {
        const qty = approvedQuantities[d.DetailID] !== undefined ? parseFloat(approvedQuantities[d.DetailID]) : parseFloat(d.RequestedQuantity);
        await conn.execute(`UPDATE purchase_request_detail SET ApprovedQuantity = ? WHERE DetailID = ?`, [qty, d.DetailID]);
      }
    }
    await conn.execute(
      `INSERT INTO notification (TargetRole, Type, Title, Message, ReferenceType, ReferenceID)
       VALUES ('Kitchen', 'PURCHASE_REQUEST_REVIEW', 'Kết quả duyệt yêu cầu nhập kho', ?, 'PurchaseRequest', ?)`,
      [`Phiếu yêu cầu #${requestId} đã được chuyển sang ${status}. ${reviewNote || ''}`, requestId]
    );
    await conn.commit();
    await activityLogService.logStaffAction(actorUser, {
      entityType: 'PurchaseRequest',
      entityId: Number(requestId),
      action: 'PURCHASE_REQUEST_REVIEW',
      severity: status === PURCHASE_REQUEST_STATUS.REJECTED ? LOG_SEVERITY.WARNING : LOG_SEVERITY.INFO,
      description: `${status === PURCHASE_REQUEST_STATUS.APPROVED ? 'Duyệt' : 'Từ chối'} phiếu yêu cầu nhập kho #${requestId}.`,
      newValue: { status, reviewNote },
    });
    emitToRole('Kitchen', 'purchase_request:updated', { requestId: Number(requestId), status });
    return { requestId: Number(requestId), status };
  } catch (err) {
    await conn.rollback();
    throw err;
  } finally {
    conn.release();
  }
};

const completePurchaseRequestImport = async (requestId, { supplierName = '', note = '' }, actorUser) => {
  const conn = await pool.getConnection();
  try {
    await conn.beginTransaction();
    const [prRows] = await conn.execute(`SELECT * FROM purchase_request WHERE RequestID = ? FOR UPDATE`, [requestId]);
    const pr = prRows[0];
    if (!pr || pr.Status === PURCHASE_REQUEST_STATUS.COMPLETED || pr.Status === PURCHASE_REQUEST_STATUS.REJECTED) {
      throw Object.assign(new Error('Phiếu yêu cầu không hợp lệ hoặc đã hoàn tất.'), { statusCode: 409 });
    }
    const [details] = await conn.execute(
      `SELECT d.*, i.ActualStock, i.ReservedStock, i.CostPerUnit FROM purchase_request_detail d INNER JOIN ingredient i ON d.IngredientID = i.IngredientID WHERE d.RequestID = ?`,
      [requestId]
    );
    const receiptCode = `NK-${Date.now().toString().slice(-6)}`;
    let totalCost = 0;
    const [rec] = await conn.execute(
      `INSERT INTO stock_receipt (ReceiptCode, PurchaseRequestID, CreatedBy, SupplierName, TotalCost, Note) VALUES (?, ?, ?, ?, 0, ?)`,
      [receiptCode, requestId, actorUser.staffId, supplierName || 'Nhà cung cấp', note || `Nhập kho từ phiếu ${pr.RequestCode}`]
    );
    for (const d of details) {
      const qty = parseFloat(d.ApprovedQuantity ?? d.RequestedQuantity);
      const beforeActual = parseFloat(d.ActualStock);
      const afterActual = beforeActual + qty;
      const reserved = parseFloat(d.ReservedStock);
      totalCost += qty * parseFloat(d.CostPerUnit || 0);

      await conn.execute(`UPDATE ingredient SET ActualStock = ? WHERE IngredientID = ?`, [afterActual, d.IngredientID]);
      await conn.execute(
        `INSERT INTO stock_receipt_detail (ReceiptID, IngredientID, Quantity, UnitCost) VALUES (?, ?, ?, ?)`,
        [rec.insertId, d.IngredientID, qty, d.CostPerUnit || 0]
      );
      await conn.execute(
        `INSERT INTO inventory_transaction (IngredientID, TransactionType, Quantity, BeforeActualStock, AfterActualStock, BeforeReservedStock, AfterReservedStock, ReferenceType, ReferenceID, StaffID, Note)
         VALUES (?, 'IMPORT', ?, ?, ?, ?, ?, 'STOCK_RECEIPT', ?, ?, ?)`,
        [d.IngredientID, qty, beforeActual, afterActual, reserved, reserved, rec.insertId, actorUser.staffId, `Nhập từ phiếu ${pr.RequestCode}`]
      );
    }
    await conn.execute(`UPDATE stock_receipt SET TotalCost = ? WHERE ReceiptID = ?`, [totalCost, rec.insertId]);
    await conn.execute(`UPDATE purchase_request SET Status = 'COMPLETED', ReviewedBy = COALESCE(ReviewedBy, ?), ReviewedAt = COALESCE(ReviewedAt, NOW()) WHERE RequestID = ?`, [actorUser.staffId, requestId]);
    await conn.commit();
    await activityLogService.logStaffAction(actorUser, {
      entityType: 'PurchaseRequest',
      entityId: Number(requestId),
      action: 'PURCHASE_REQUEST_IMPORT',
      severity: LOG_SEVERITY.INFO,
      description: `Hoàn tất nhập kho từ phiếu ${pr.RequestCode} (phiếu nhập ${receiptCode}, tổng ${totalCost}đ).`,
      newValue: { receiptCode, totalCost },
    });
    emitToRole('Kitchen', 'purchase_request:updated', { requestId: Number(requestId), status: 'COMPLETED' });
    emitToStaff('inventory:updated', { requestId: Number(requestId) });
    return { requestId: Number(requestId), receiptCode, status: 'COMPLETED' };
  } catch (err) {
    await conn.rollback();
    throw err;
  } finally {
    conn.release();
  }
};

/**
 * Giữ chỗ nguyên liệu theo công thức định lượng (Recipe) khi xác nhận order.
 * Chỉ tăng ReservedStock, kiểm tra ActualStock - ReservedStock >= reqQty.
 */
const reserveIngredientsForOrderLine = async (conn, { orderLineId, menuItemId, quantity, optionValueIds = [], staffId = null }) => {
  const [recipes] = await conn.execute(
    `SELECT RecipeID FROM recipe WHERE MenuItemID = ? AND IsActive = 1 LIMIT 1`,
    [menuItemId]
  );
  if (!recipes.length) return { reserved: false };

  const recipeId = recipes[0].RecipeID;
  const optIds = Array.isArray(optionValueIds) ? optionValueIds.map(Number).filter(Boolean) : [];
  let riQuery = `SELECT IngredientID, QuantityRequired FROM recipe_ingredient WHERE RecipeID = ? AND OptionValueID IS NULL`;
  const riParams = [recipeId];
  if (optIds.length > 0) {
    const ph = optIds.map(() => '?').join(', ');
    riQuery = `SELECT IngredientID, QuantityRequired FROM recipe_ingredient WHERE RecipeID = ? AND (OptionValueID IS NULL OR OptionValueID IN (${ph}))`;
    riParams.push(...optIds);
  }
  const [riRows] = await conn.execute(riQuery, riParams);
  if (!riRows.length) return { reserved: false };

  const neededByIng = new Map();
  const lineQty = parseFloat(quantity || 0);
  for (const r of riRows) {
    const prev = neededByIng.get(r.IngredientID) || 0;
    neededByIng.set(r.IngredientID, prev + parseFloat(r.QuantityRequired) * lineQty);
  }

  for (const [ingredientId, reqQty] of neededByIng.entries()) {
    if (reqQty <= 0) continue;
    const [ingRows] = await conn.execute(
      `SELECT IngredientID, Name, ActualStock, ReservedStock, MinStock FROM ingredient WHERE IngredientID = ? FOR UPDATE`,
      [ingredientId]
    );
    const ing = ingRows[0];
    if (!ing) continue;

    const actual = parseFloat(ing.ActualStock);
    const beforeReserved = parseFloat(ing.ReservedStock);
    const avail = actual - beforeReserved;
    if (avail < reqQty) {
      const err = new Error(`Nguyên liệu "${ing.Name}" không đủ để chế biến món (còn khả dụng ${avail.toFixed(2)}, cần ${reqQty.toFixed(2)}).`);
      err.statusCode = 409;
      throw err;
    }

    const afterReserved = beforeReserved + reqQty;
    await conn.execute(
      `UPDATE ingredient SET ReservedStock = ? WHERE IngredientID = ?`,
      [afterReserved, ingredientId]
    );
    await conn.execute(
      `INSERT INTO inventory_transaction (IngredientID, TransactionType, Quantity, BeforeActualStock, AfterActualStock, BeforeReservedStock, AfterReservedStock, ReferenceType, ReferenceID, StaffID, Note)
       VALUES (?, 'RESERVE', ?, ?, ?, ?, ?, 'ORDER_LINE', ?, ?, ?)`,
      [ingredientId, reqQty, actual, actual, beforeReserved, afterReserved, orderLineId, staffId, `Giữ nguyên liệu cho dòng món #${orderLineId}`]
    );

    if (actual - afterReserved <= parseFloat(ing.MinStock || 0)) {
      await conn.execute(
        `INSERT INTO notification (TargetRole, Type, Title, Message, ReferenceType, ReferenceID)
         VALUES ('RestaurantAdmin', 'LOW_STOCK', 'Cảnh báo nguyên liệu sắp hết', ?, 'Ingredient', ?)`,
        [`Nguyên liệu "${ing.Name}" còn khả dụng ${(actual - afterReserved).toFixed(2)} (dưới mức tối thiểu ${ing.MinStock}).`, ingredientId]
      );
      emitToRole('RestaurantAdmin', 'inventory:low_stock', { ingredientId, name: ing.Name, available: actual - afterReserved });
    }
  }
  return { reserved: true };
};

/**
 * Thực xuất kho nguyên liệu (giảm cả ActualStock và ReservedStock) khi Bếp bắt đầu chế biến/hoàn thành.
 * Có cơ chế chống trừ lặp (idempotent theo ORDER_LINE + CONSUME).
 */
const consumeReservedIngredientsForOrderLine = async (conn, { orderLineId, staffId = null }) => {
  const [[consumedCheck]] = await conn.execute(
    `SELECT COUNT(*) AS cnt FROM inventory_transaction WHERE ReferenceType = 'ORDER_LINE' AND ReferenceID = ? AND TransactionType = 'CONSUME'`,
    [orderLineId]
  );
  if (Number(consumedCheck?.cnt || 0) > 0) return { alreadyConsumed: true };

  const [resRows] = await conn.execute(
    `SELECT IngredientID, SUM(Quantity) AS TotalQty
     FROM inventory_transaction
     WHERE ReferenceType = 'ORDER_LINE' AND ReferenceID = ? AND TransactionType = 'RESERVE'
     GROUP BY IngredientID`,
    [orderLineId]
  );
  if (!resRows.length) return { consumed: false };

  for (const r of resRows) {
    const qty = parseFloat(r.TotalQty || 0);
    if (qty <= 0) continue;
    const [ingRows] = await conn.execute(
      `SELECT ActualStock, ReservedStock FROM ingredient WHERE IngredientID = ? FOR UPDATE`,
      [r.IngredientID]
    );
    if (!ingRows.length) continue;
    const beforeActual = parseFloat(ingRows[0].ActualStock);
    const beforeReserved = parseFloat(ingRows[0].ReservedStock);
    const afterActual = Math.max(0, beforeActual - qty);
    const afterReserved = Math.max(0, beforeReserved - qty);

    await conn.execute(
      `UPDATE ingredient SET ActualStock = ?, ReservedStock = ? WHERE IngredientID = ?`,
      [afterActual, afterReserved, r.IngredientID]
    );
    await conn.execute(
      `INSERT INTO inventory_transaction (IngredientID, TransactionType, Quantity, BeforeActualStock, AfterActualStock, BeforeReservedStock, AfterReservedStock, ReferenceType, ReferenceID, StaffID, Note)
       VALUES (?, 'CONSUME', ?, ?, ?, ?, ?, 'ORDER_LINE', ?, ?, ?)`,
      [r.IngredientID, qty, beforeActual, afterActual, beforeReserved, afterReserved, orderLineId, staffId, `Xuất kho chế biến dòng món #${orderLineId}`]
    );
  }
  emitToStaff('inventory:updated', { orderLineId });
  return { consumed: true };
};

/**
 * Hoàn trả nguyên liệu đã giữ chỗ khi hủy món TRƯỚC khi chế biến.
 */
const releaseReservedIngredientsForOrderLine = async (conn, { orderLineId, staffId = null, reason = 'Hủy món' }) => {
  const [[check]] = await conn.execute(
    `SELECT
       SUM(CASE WHEN TransactionType = 'CONSUME' THEN 1 ELSE 0 END) AS consumedCnt,
       SUM(CASE WHEN TransactionType = 'RELEASE_RESERVE' THEN 1 ELSE 0 END) AS releasedCnt
     FROM inventory_transaction
     WHERE ReferenceType = 'ORDER_LINE' AND ReferenceID = ?`,
    [orderLineId]
  );
  if (Number(check?.consumedCnt || 0) > 0 || Number(check?.releasedCnt || 0) > 0) {
    return { released: false };
  }

  const [resRows] = await conn.execute(
    `SELECT IngredientID, SUM(Quantity) AS TotalQty
     FROM inventory_transaction
     WHERE ReferenceType = 'ORDER_LINE' AND ReferenceID = ? AND TransactionType = 'RESERVE'
     GROUP BY IngredientID`,
    [orderLineId]
  );
  if (!resRows.length) return { released: false };

  for (const r of resRows) {
    const qty = parseFloat(r.TotalQty || 0);
    if (qty <= 0) continue;
    const [ingRows] = await conn.execute(
      `SELECT ActualStock, ReservedStock FROM ingredient WHERE IngredientID = ? FOR UPDATE`,
      [r.IngredientID]
    );
    if (!ingRows.length) continue;
    const actual = parseFloat(ingRows[0].ActualStock);
    const beforeReserved = parseFloat(ingRows[0].ReservedStock);
    const afterReserved = Math.max(0, beforeReserved - qty);

    await conn.execute(`UPDATE ingredient SET ReservedStock = ? WHERE IngredientID = ?`, [afterReserved, r.IngredientID]);
    await conn.execute(
      `INSERT INTO inventory_transaction (IngredientID, TransactionType, Quantity, BeforeActualStock, AfterActualStock, BeforeReservedStock, AfterReservedStock, ReferenceType, ReferenceID, StaffID, Note)
       VALUES (?, 'RELEASE_RESERVE', ?, ?, ?, ?, ?, 'ORDER_LINE', ?, ?, ?)`,
      [r.IngredientID, qty, actual, actual, beforeReserved, afterReserved, orderLineId, staffId, reason]
    );
  }
  emitToStaff('inventory:updated', { orderLineId });
  return { released: true };
};

// ── Nhà cung cấp (Supplier Management) ─────────────────────────
let supplierTableEnsured = false;
const ensureSupplierTable = async () => {
  if (supplierTableEnsured) return;
  await pool.execute(`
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
  const [cntRows] = await pool.execute(`SELECT COUNT(*) AS cnt FROM supplier`);
  if (Number(cntRows[0]?.cnt || 0) === 0) {
    const seeds = [
      ['Công ty Thực phẩm Bò Mỹ An Phát', '0901223344', 'anphat.beef@bbqsupplier.vn', 'KCN Tân Bình, TP.HCM', 'Thịt bò Mỹ/Úc, thịt heo Iberico'],
      ['Hải Sản Tươi Sống Biển Đông', '0903556677', 'haisan@biendong.vn', 'Chợ Bình Điền, Quận 8, TP.HCM', 'Tôm càng, mực lá, bạch tuộc, hàu, cá hồi'],
      ['Nông Sản Đà Lạt Xanh', '0912889900', 'sales@dalatxanh.vn', 'Quận Thủ Đức, TP.HCM', 'Rau cuốn, cải thảo, nấm kim châm, nấm đùi gà'],
      ['Đại Lý Đồ Uống & Gia Vị Sài Gòn', '0987654321', 'giaohang@saigondrink.vn', 'Quận 5, TP.HCM', 'Bia, nước ngọt, rượu Soju, nước cốt lẩu & gia vị'],
    ];
    for (const [name, phone, email, addr, note] of seeds) {
      await pool.execute(
        `INSERT INTO supplier (RestaurantID, Name, Phone, Email, Address, CategoryNote, IsActive) VALUES (1, ?, ?, ?, ?, ?, 1)`,
        [name, phone, email, addr, note]
      );
    }
  }
  supplierTableEnsured = true;
};

const listSuppliers = async () => {
  await ensureSupplierTable();
  const [rows] = await pool.execute(`SELECT * FROM supplier ORDER BY IsActive DESC, SupplierID DESC`);
  return rows;
};

const createSupplier = async ({ name, phone = '', email = '', address = '', categoryNote = '' }, actorUser) => {
  await ensureSupplierTable();
  if (!name || !String(name).trim()) {
    throw Object.assign(new Error('Tên nhà cung cấp là bắt buộc.'), { statusCode: 400 });
  }
  const [res] = await pool.execute(
    `INSERT INTO supplier (RestaurantID, Name, Phone, Email, Address, CategoryNote, IsActive) VALUES (1, ?, ?, ?, ?, ?, 1)`,
    [String(name).trim(), phone || null, email || null, address || null, categoryNote || null]
  );
  await activityLogService.logStaffAction(actorUser, {
    entityType: 'Ingredient',
    entityId: res.insertId,
    action: 'SUPPLIER_CREATE',
    severity: LOG_SEVERITY.INFO,
    description: `Thêm nhà cung cấp "${name}".`,
  });
  return { supplierId: res.insertId };
};

const updateSupplier = async (supplierId, { name, phone, email, address, categoryNote, isActive }, actorUser) => {
  await ensureSupplierTable();
  await pool.execute(
    `UPDATE supplier
     SET Name = COALESCE(?, Name),
         Phone = COALESCE(?, Phone),
         Email = COALESCE(?, Email),
         Address = COALESCE(?, Address),
         CategoryNote = COALESCE(?, CategoryNote),
         IsActive = COALESCE(?, IsActive)
     WHERE SupplierID = ?`,
    [
      name ? String(name).trim() : null,
      phone !== undefined ? phone : null,
      email !== undefined ? email : null,
      address !== undefined ? address : null,
      categoryNote !== undefined ? categoryNote : null,
      isActive !== undefined ? (isActive ? 1 : 0) : null,
      supplierId,
    ]
  );
  await activityLogService.logStaffAction(actorUser, {
    entityType: 'Ingredient',
    entityId: Number(supplierId),
    action: 'SUPPLIER_UPDATE',
    severity: LOG_SEVERITY.INFO,
    description: `Cập nhật thông tin nhà cung cấp #${supplierId}.`,
  });
  return { supplierId: Number(supplierId) };
};

// ── Ghi nhận Hao hụt / Hủy hàng (Wastage) ──────────────────────
const recordWastage = async ({ ingredientId, quantity, reason = 'Hư hỏng / Hết hạn', note = '' }, actorUser) => {
  const qty = parseFloat(quantity);
  if (!ingredientId || isNaN(qty) || qty <= 0) {
    throw Object.assign(new Error('Nguyên liệu và số lượng hao hụt > 0 là bắt buộc.'), { statusCode: 400 });
  }
  const conn = await pool.getConnection();
  try {
    await conn.beginTransaction();
    const [rows] = await conn.execute(`SELECT * FROM ingredient WHERE IngredientID = ? FOR UPDATE`, [ingredientId]);
    const ing = rows[0];
    if (!ing) throw Object.assign(new Error('Không tìm thấy nguyên liệu.'), { statusCode: 404 });

    const beforeActual = parseFloat(ing.ActualStock);
    const beforeReserved = parseFloat(ing.ReservedStock);
    if (beforeActual - beforeReserved < qty) {
      throw Object.assign(new Error(`Tồn khả dụng của "${ing.Name}" không đủ để ghi nhận hao hụt ${qty}.`), { statusCode: 409 });
    }
    const afterActual = beforeActual - qty;
    const fullNote = `[Hao hụt: ${reason}] ${note || ''}`.trim();

    await conn.execute(`UPDATE ingredient SET ActualStock = ? WHERE IngredientID = ?`, [afterActual, ingredientId]);
    await conn.execute(
      `INSERT INTO inventory_transaction (IngredientID, TransactionType, Quantity, BeforeActualStock, AfterActualStock, BeforeReservedStock, AfterReservedStock, ReferenceType, StaffID, Note)
       VALUES (?, 'EXPORT', ?, ?, ?, ?, ?, 'WASTAGE', ?, ?)`,
      [ingredientId, qty, beforeActual, afterActual, beforeReserved, beforeReserved, actorUser.staffId, fullNote]
    );
    await conn.execute(
      `INSERT INTO notification (TargetRole, Type, Title, Message, ReferenceType, ReferenceID)
       VALUES ('RestaurantAdmin', 'INVENTORY_WASTAGE', 'Ghi nhận hao hụt nguyên liệu', ?, 'Ingredient', ?)`,
      [`${actorUser.fullName} báo hủy/hao hụt ${qty} ${ing.Name} (${reason}).`, ingredientId]
    );
    await conn.commit();
    await activityLogService.logStaffAction(actorUser, {
      entityType: 'Ingredient',
      entityId: Number(ingredientId),
      action: 'INVENTORY_WASTAGE',
      severity: LOG_SEVERITY.WARNING,
      description: `Báo hao hụt/hủy "${ing.Name}" (${qty}): ${reason}.`,
      oldValue: { actualStock: beforeActual },
      newValue: { actualStock: afterActual },
    });
    emitToStaff('inventory:updated', { ingredientId: Number(ingredientId), actualStock: afterActual });
    return { ingredientId: Number(ingredientId), beforeActual, afterActual };
  } catch (err) {
    await conn.rollback();
    throw err;
  } finally {
    conn.release();
  }
};

module.exports = {
  listUnitsAndCategories,
  listIngredients,
  createIngredient,
  updateIngredient,
  adjustOrImportStock,
  listTransactions,
  getRecipeByMenuItem,
  saveRecipe,
  listPurchaseRequests,
  createPurchaseRequest,
  reviewPurchaseRequest,
  completePurchaseRequestImport,
  reserveIngredientsForOrderLine,
  consumeReservedIngredientsForOrderLine,
  releaseReservedIngredientsForOrderLine,
  listSuppliers,
  createSupplier,
  updateSupplier,
  recordWastage,
};
