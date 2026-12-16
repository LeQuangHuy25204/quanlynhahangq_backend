'use strict';

const { pool } = require('../config/db');
const inventoryModel = require('../models/inventory.model');
const activityLogService = require('./activityLog.service');
const { emitToRole, emitToStaff, getIO } = require('../utils/socket');
const { LOG_SEVERITY, PURCHASE_REQUEST_STATUS } = require('../constants/status');

const STANDARD_UNITS = [
  { UnitID: 1, Code: 'g', Name: 'Gram' },
  { UnitID: 2, Code: 'kg', Name: 'Kilogram' },
  { UnitID: 3, Code: 'ml', Name: 'Mililit' },
  { UnitID: 4, Code: 'l', Name: 'Lít' },
  { UnitID: 5, Code: 'qua', Name: 'Quả / Trái' },
  { UnitID: 6, Code: 'lon', Name: 'Lon / Chai' },
];
const STANDARD_INGREDIENT_CATEGORIES = [
  { IngredientCategoryID: 1, Name: 'Thịt tươi sống' },
  { IngredientCategoryID: 2, Name: 'Hải sản' },
  { IngredientCategoryID: 3, Name: 'Rau & Nấm' },
  { IngredientCategoryID: 4, Name: 'Gia vị & Nước sốt' },
  { IngredientCategoryID: 5, Name: 'Đồ uống đóng lon' },
];

const resolveUnit = (unitId, unitCode, unitName) => {
  const byCode = unitCode ? STANDARD_UNITS.find((u) => u.Code === String(unitCode).trim()) : null;
  const byId = unitId ? STANDARD_UNITS.find((u) => u.UnitID === Number(unitId)) : null;
  const matched = byCode || byId || STANDARD_UNITS[0];
  return {
    code: unitCode ? String(unitCode).trim() : matched.Code,
    name: unitName ? String(unitName).trim() : matched.Name,
  };
};

const resolveCategoryName = (categoryId, categoryName) => {
  if (categoryName && String(categoryName).trim()) return String(categoryName).trim();
  const matched = categoryId ? STANDARD_INGREDIENT_CATEGORIES.find((c) => c.IngredientCategoryID === Number(categoryId)) : null;
  return matched ? matched.Name : STANDARD_INGREDIENT_CATEGORIES[0].Name;
};

const listUnitsAndCategories = async () => {
  await inventoryModel.ensureSimplifiedInventorySchema();
  return { units: STANDARD_UNITS, categories: STANDARD_INGREDIENT_CATEGORIES };
};

const listIngredients = async () => {
  await inventoryModel.ensureSimplifiedInventorySchema();
  return await inventoryModel.findAllIngredients();
};

const createIngredient = async (data, actorUser) => {
  await inventoryModel.ensureSimplifiedInventorySchema();
  const { categoryId, categoryName, unitId, unitCode, unitName, code, name, actualStock = 0, minStock = 5, costPerUnit = 0, expiryDate = null } = data;
  if ((!categoryId && !categoryName) || (!unitId && !unitCode) || !code || !name) {
    throw Object.assign(new Error('Phân loại, đơn vị tính, mã và tên nguyên liệu là bắt buộc.'), { statusCode: 400 });
  }
  const finalCategoryName = resolveCategoryName(categoryId, categoryName);
  const finalUnit = resolveUnit(unitId, unitCode, unitName);
  const ingredientId = await inventoryModel.insertIngredient({
    categoryName: finalCategoryName,
    unitCode: finalUnit.code,
    unitName: finalUnit.name,
    code: String(code).trim(),
    name: String(name).trim(),
    actualStock: parseFloat(actualStock) || 0,
    minStock: parseFloat(minStock) || 5,
    costPerUnit: parseFloat(costPerUnit) || 0,
    expiryDate: expiryDate || null,
  });
  await activityLogService.logStaffAction(actorUser, {
    entityType: 'Ingredient',
    entityId: ingredientId,
    action: 'INGREDIENT_CREATE',
    severity: LOG_SEVERITY.INFO,
    description: `Thêm nguyên liệu "${name}" (${code}).`,
  });
  return { ingredientId };
};

const updateIngredient = async (ingredientId, data) => {
  await inventoryModel.ensureSimplifiedInventorySchema();
  const { categoryId, categoryName, unitId, unitCode, unitName, name, minStock, costPerUnit, expiryDate, isActive } = data;
  const finalCat = (categoryId || categoryName) ? resolveCategoryName(categoryId, categoryName) : null;
  const finalUnit = (unitId || unitCode) ? resolveUnit(unitId, unitCode, unitName) : null;
  await inventoryModel.updateIngredientById(ingredientId, {
    categoryName: finalCat,
    unitCode: finalUnit ? finalUnit.code : null,
    unitName: finalUnit ? finalUnit.name : null,
    name: name ? String(name).trim() : null,
    minStock: minStock !== undefined ? parseFloat(minStock) : null,
    costPerUnit: costPerUnit !== undefined ? parseFloat(costPerUnit) : null,
    expiryDate: expiryDate !== undefined ? (expiryDate || null) : null,
    isActive: isActive !== undefined ? (isActive ? 1 : 0) : null,
  });
  return { ingredientId: Number(ingredientId) };
};

const syncMenuStockByMenuItemIds = async (conn, menuItemIds = []) => {
  const uniqueIds = [...new Set(menuItemIds.map(Number).filter((id) => id > 0))];
  if (uniqueIds.length === 0) return [];
  const placeholders = uniqueIds.map(() => '?').join(', ');
  const [rows] = await conn.execute(
    `SELECT ri.MenuItemID,
            LEAST(999, FLOOR(MIN(GREATEST(0, i.ActualStock - i.ReservedStock) / ri.QuantityRequired))) AS CalcStock
     FROM recipe_ingredient ri
     INNER JOIN ingredient i ON i.IngredientID = ri.IngredientID
     WHERE ri.MenuItemID IN (${placeholders})
       AND ri.OptionValueID IS NULL
       AND ri.QuantityRequired > 0
     GROUP BY ri.MenuItemID`,
    uniqueIds
  );
  if (!Array.isArray(rows) || rows.length === 0) return [];
  for (const r of rows) {
    if (!r || !r.MenuItemID) continue;
    const nextStock = Number(r.CalcStock || 0);
    await conn.execute(
      `UPDATE menuitem
       SET StockQuantity = ?, IsAvailable = CASE WHEN ? <= 0 THEN 0 ELSE 1 END
       WHERE MenuItemID = ?`,
      [nextStock, nextStock, r.MenuItemID]
    );
  }
  return rows.map((r) => ({ menuItemId: Number(r.MenuItemID), stockQuantity: Number(r.CalcStock || 0) }));
};

const syncMenuStockByIngredientIds = async (conn, ingredientIds = []) => {
  const uniqueIngs = [...new Set(ingredientIds.map(Number).filter((id) => id > 0))];
  if (uniqueIngs.length === 0) return [];
  const placeholders = uniqueIngs.map(() => '?').join(', ');
  const [menuRows] = await conn.execute(
    `SELECT DISTINCT MenuItemID FROM recipe_ingredient WHERE IngredientID IN (${placeholders}) AND OptionValueID IS NULL`,
    uniqueIngs
  );
  if (!Array.isArray(menuRows) || !menuRows.length) return [];
  return syncMenuStockByMenuItemIds(conn, menuRows.map((m) => m?.MenuItemID).filter(Boolean));
};

const adjustOrImportStock = async ({ ingredientId, type, transactionType, quantity, unitCost = 0, supplierName = '', expiryDate = null, note = '' }, actorUser) => {
  const effectiveType = String(type || transactionType || 'ADJUST').toUpperCase();
  const qty = parseFloat(quantity);
  if (!ingredientId || isNaN(qty) || qty === 0) {
    throw Object.assign(new Error('ingredientId và số lượng hợp lệ là bắt buộc.'), { statusCode: 400 });
  }
  const conn = await pool.getConnection();
  try {
    await conn.beginTransaction();
    const ing = await inventoryModel.findIngredientForUpdate(ingredientId, conn);
    if (!ing) throw Object.assign(new Error('Không tìm thấy nguyên liệu.'), { statusCode: 404 });

    const beforeActual = parseFloat(ing.ActualStock);
    const beforeReserved = parseFloat(ing.ReservedStock);
    let afterActual = beforeActual;

    if (effectiveType === 'IMPORT') {
      afterActual = beforeActual + Math.abs(qty);
    } else if (effectiveType === 'EXPORT') {
      if (beforeActual - beforeReserved < Math.abs(qty)) {
        throw Object.assign(new Error(`Không đủ tồn kho khả dụng để xuất "${ing.Name}".`), { statusCode: 409 });
      }
      afterActual = beforeActual - Math.abs(qty);
    } else {
      afterActual = Math.max(beforeReserved, beforeActual + qty);
    }

    const parsedUnitCost = parseFloat(unitCost) || 0;
    await inventoryModel.updateIngredientActualCostExpiry(
      ingredientId,
      { actualStock: afterActual, unitCost: parsedUnitCost, expiryDate: expiryDate || null },
      conn
    );

    if (effectiveType === 'IMPORT') {
      const receiptCode = `NK-${Date.now().toString().slice(-6)}`;
      const effectiveCost = parsedUnitCost || parseFloat(ing.CostPerUnit) || 0;
      const receiptId = await inventoryModel.insertStockReceipt(
        {
          receiptCode,
          createdBy: actorUser.staffId,
          supplierName: supplierName || 'Nhập trực tiếp',
          totalCost: Math.abs(qty) * effectiveCost,
          note: note || 'Nhập kho nguyên liệu',
        },
        conn
      );
      await inventoryModel.insertStockReceiptDetail(
        {
          receiptId,
          ingredientId,
          quantity: Math.abs(qty),
          unitCost: effectiveCost,
          expiryDate: expiryDate || null,
        },
        conn
      );
    }

    await inventoryModel.insertInventoryTransaction(
      {
        ingredientId,
        transactionType: effectiveType,
        quantity: Math.abs(qty),
        beforeActual,
        afterActual,
        beforeReserved,
        afterReserved: beforeReserved,
        referenceType: 'MANUAL',
        staffId: actorUser.staffId,
        note: note || effectiveType,
      },
      conn
    );

    const syncedMenus = await syncMenuStockByIngredientIds(conn, [ingredientId]);

    await conn.commit();
    await activityLogService.logStaffAction(actorUser, {
      entityType: 'Ingredient',
      entityId: Number(ingredientId),
      action: effectiveType === 'IMPORT' ? 'INVENTORY_IMPORT' : effectiveType === 'EXPORT' ? 'INVENTORY_EXPORT' : 'INVENTORY_ADJUST',
      severity: effectiveType === 'EXPORT' ? LOG_SEVERITY.WARNING : LOG_SEVERITY.INFO,
      description: `${effectiveType === 'IMPORT' ? 'Nhập kho' : effectiveType === 'EXPORT' ? 'Xuất kho' : 'Điều chỉnh'} nguyên liệu "${ing.Name}" (${Math.abs(qty)}).`,
      oldValue: { actualStock: beforeActual },
      newValue: { actualStock: afterActual },
    });
    emitToStaff('inventory:updated', { ingredientId: Number(ingredientId), actualStock: afterActual });
    if (syncedMenus.length > 0) {
      getIO()?.emit('menu:updated', { type: 'STOCK_SYNC_FROM_INVENTORY', syncedMenus });
    }
    return { ingredientId: Number(ingredientId), beforeActual, afterActual, syncedMenusCount: syncedMenus.length };
  } catch (err) {
    await conn.rollback();
    throw err;
  } finally {
    conn.release();
  }
};

const listTransactions = async (ingredientId = null) => {
  return await inventoryModel.findInventoryTransactions(ingredientId);
};

// ── RECIPES (ĐỊNH LƯỢNG MÓN) ─────────────────────────────────────────
const getRecipeByMenuItem = async (menuItemId) => {
  await inventoryModel.ensureSimplifiedInventorySchema();
  const items = await inventoryModel.findRecipeIngredientsByMenuItem(menuItemId);
  return { menuItemId: Number(menuItemId), note: '', ingredients: items };
};

const saveRecipe = async (menuItemId, { ingredients = [] }, actorUser) => {
  await inventoryModel.ensureSimplifiedInventorySchema();
  const conn = await pool.getConnection();
  try {
    await conn.beginTransaction();
    await inventoryModel.deleteRecipeByMenuItem(menuItemId, conn);
    for (const row of ingredients) {
      if (!row.ingredientId || !row.quantityRequired || parseFloat(row.quantityRequired) <= 0) continue;
      const unitInfo = resolveUnit(row.unitId, row.unitCode);
      await inventoryModel.insertRecipeIngredient(
        {
          menuItemId: Number(menuItemId),
          ingredientId: row.ingredientId,
          optionValueId: row.optionValueId || null,
          quantityRequired: parseFloat(row.quantityRequired),
          unitCode: unitInfo.code,
        },
        conn
      );
    }
    const syncedMenus = await syncMenuStockByMenuItemIds(conn, [Number(menuItemId)]);
    await conn.commit();
    await activityLogService.logStaffAction(actorUser, {
      entityType: 'Recipe',
      entityId: Number(menuItemId),
      action: 'RECIPE_UPDATE',
      severity: LOG_SEVERITY.INFO,
      description: `Cập nhật định lượng nguyên liệu cho món #${menuItemId} (${ingredients.length} thành phần).`,
    });
    if (syncedMenus.length > 0) {
      getIO()?.emit('menu:updated', { type: 'RECIPE_STOCK_SYNC', syncedMenus });
    }
    return { menuItemId: Number(menuItemId) };
  } catch (err) {
    await conn.rollback();
    throw err;
  } finally {
    conn.release();
  }
};

// ── PURCHASE REQUESTS ────────────────────────────────────────────────
const listPurchaseRequests = async () => {
  await inventoryModel.ensureSimplifiedInventorySchema();
  const reqs = await inventoryModel.findPurchaseRequests();
  if (reqs.length === 0) return [];
  const details = await inventoryModel.findAllPurchaseRequestDetails();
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
    const requestId = await inventoryModel.insertPurchaseRequest(
      { requestCode: code, requestedBy: actorUser.staffId, reason: String(reason).trim() },
      conn
    );
    for (const it of items) {
      const ing = await inventoryModel.findIngredientUnitAndStock(it.ingredientId, conn);
      if (!ing) continue;
      const avail = parseFloat(ing.ActualStock) - parseFloat(ing.ReservedStock);
      await inventoryModel.insertPurchaseRequestDetail(
        {
          requestId,
          ingredientId: it.ingredientId,
          currentStockSnapshot: avail,
          requestedQuantity: parseFloat(it.requestedQuantity),
          unitCode: ing.UnitCode || 'g',
          note: it.note || null,
        },
        conn
      );
    }
    await inventoryModel.insertNotificationInTx(
      {
        targetRole: 'RestaurantAdmin',
        type: 'PURCHASE_REQUEST',
        title: 'Yêu cầu nhập nguyên liệu từ Bếp',
        message: `${actorUser.fullName} gửi phiếu ${code}: ${reason}`,
        referenceType: 'PurchaseRequest',
        referenceId: requestId,
      },
      conn
    );
    await conn.commit();
    await activityLogService.logStaffAction(actorUser, {
      entityType: 'PurchaseRequest',
      entityId: requestId,
      action: 'PURCHASE_REQUEST_CREATE',
      severity: LOG_SEVERITY.INFO,
      description: `Bếp gửi yêu cầu nhập kho ${code} (${items.length} nguyên liệu): ${reason}`,
      newValue: { requestCode: code, itemsCount: items.length },
    });
    emitToRole('RestaurantAdmin', 'purchase_request:created', { requestId, requestCode: code, reason });
    return { requestId, requestCode: code };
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
    await inventoryModel.updatePurchaseRequestReview(
      requestId,
      { status, reviewedBy: actorUser.staffId, reviewNote: reviewNote || null },
      conn
    );
    if (status === PURCHASE_REQUEST_STATUS.APPROVED) {
      const details = await inventoryModel.findPurchaseRequestDetailsById(requestId, conn);
      for (const d of details) {
        const qty = approvedQuantities[d.DetailID] !== undefined ? parseFloat(approvedQuantities[d.DetailID]) : parseFloat(d.RequestedQuantity);
        await inventoryModel.updatePurchaseRequestDetailApprovedQty(d.DetailID, qty, conn);
      }
    }
    await inventoryModel.insertNotificationInTx(
      {
        targetRole: 'Kitchen',
        type: 'PURCHASE_REQUEST_REVIEW',
        title: 'Kết quả duyệt yêu cầu nhập kho',
        message: `Phiếu yêu cầu #${requestId} đã được chuyển sang ${status}. ${reviewNote || ''}`,
        referenceType: 'PurchaseRequest',
        referenceId: requestId,
      },
      conn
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
    const pr = await inventoryModel.findPurchaseRequestForUpdate(requestId, conn);
    if (!pr || pr.Status === PURCHASE_REQUEST_STATUS.COMPLETED || pr.Status === PURCHASE_REQUEST_STATUS.REJECTED) {
      throw Object.assign(new Error('Phiếu yêu cầu không hợp lệ hoặc đã hoàn tất.'), { statusCode: 409 });
    }
    const details = await inventoryModel.findPurchaseRequestImportDetails(requestId, conn);
    const receiptCode = `NK-${Date.now().toString().slice(-6)}`;
    let totalCost = 0;
    const receiptId = await inventoryModel.insertStockReceipt(
      {
        receiptCode,
        purchaseRequestId: requestId,
        createdBy: actorUser.staffId,
        supplierName: supplierName || 'Nhà cung cấp',
        totalCost: 0,
        note: note || `Nhập kho từ phiếu ${pr.RequestCode}`,
      },
      conn
    );
    for (const d of details) {
      const qty = parseFloat(d.ApprovedQuantity ?? d.RequestedQuantity);
      const beforeActual = parseFloat(d.ActualStock);
      const afterActual = beforeActual + qty;
      const reserved = parseFloat(d.ReservedStock);
      totalCost += qty * parseFloat(d.CostPerUnit || 0);

      await inventoryModel.updateIngredientActualStock(d.IngredientID, afterActual, conn);
      await inventoryModel.insertStockReceiptDetail(
        { receiptId, ingredientId: d.IngredientID, quantity: qty, unitCost: d.CostPerUnit || 0 },
        conn
      );
      await inventoryModel.insertInventoryTransaction(
        {
          ingredientId: d.IngredientID,
          transactionType: 'IMPORT',
          quantity: qty,
          beforeActual,
          afterActual,
          beforeReserved: reserved,
          afterReserved: reserved,
          referenceType: 'STOCK_RECEIPT',
          referenceId: receiptId,
          staffId: actorUser.staffId,
          note: `Nhập từ phiếu ${pr.RequestCode}`,
        },
        conn
      );
    }
    await inventoryModel.updateStockReceiptTotalCost(receiptId, totalCost, conn);
    await inventoryModel.completePurchaseRequestStatus(requestId, actorUser.staffId, conn);
    const syncedMenus = await syncMenuStockByIngredientIds(conn, details.map((d) => d.IngredientID));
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
    if (syncedMenus.length > 0) {
      getIO()?.emit('menu:updated', { type: 'PURCHASE_STOCK_SYNC', syncedMenus });
    }
    return { requestId: Number(requestId), receiptCode, status: 'COMPLETED' };
  } catch (err) {
    await conn.rollback();
    throw err;
  } finally {
    conn.release();
  }
};

// ── TWO-PHASE RECIPE INVENTORY RESERVATION / CONSUME / RELEASE ───────
const reserveIngredientsForOrderLine = async (conn, { orderLineId, menuItemId, quantity, optionValueIds = [], staffId = null }) => {
  await inventoryModel.ensureSimplifiedInventorySchema();
  const riRows = await inventoryModel.findRecipeRequirementsForOrderLine(menuItemId, optionValueIds, conn);
  if (!riRows.length) return { reserved: false, pendingEvents: [] };

  const neededByIng = new Map();
  const lineQty = parseFloat(quantity || 0);
  for (const r of riRows) {
    const prev = neededByIng.get(r.IngredientID) || 0;
    neededByIng.set(r.IngredientID, prev + parseFloat(r.QuantityRequired) * lineQty);
  }

  // Khóa các dòng nguyên liệu theo thứ tự IngredientID tăng dần để tránh deadlock khi nhiều bàn đặt món đồng thời
  const sortedEntries = [...neededByIng.entries()].sort((a, b) => a[0] - b[0]);
  const depletedMenuItemIds = new Set();
  const pendingEvents = [];

  for (const [ingredientId, reqQty] of sortedEntries) {
    if (reqQty <= 0) continue;
    const ing = await inventoryModel.findIngredientStockForUpdate(ingredientId, conn);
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
    const remainingAvail = actual - afterReserved;
    await inventoryModel.updateIngredientReservedStock(ingredientId, afterReserved, conn);
    await inventoryModel.insertInventoryTransaction(
      {
        ingredientId,
        transactionType: 'RESERVE',
        quantity: reqQty,
        beforeActual: actual,
        afterActual: actual,
        beforeReserved,
        afterReserved,
        referenceType: 'ORDER_LINE',
        referenceId: orderLineId,
        staffId,
        note: `Giữ nguyên liệu cho dòng món #${orderLineId}`,
      },
      conn
    );

    const affectedMenuRows = await inventoryModel.findDepletedMenuItemIds(ingredientId, remainingAvail, conn);
    if (Array.isArray(affectedMenuRows) && affectedMenuRows.length > 0) {
      for (const row of affectedMenuRows) {
        if (row.MenuItemID) depletedMenuItemIds.add(row.MenuItemID);
      }
    }

    if (remainingAvail <= parseFloat(ing.MinStock || 0)) {
      await inventoryModel.insertNotificationInTx(
        {
          targetRole: 'RestaurantAdmin',
          type: 'LOW_STOCK',
          title: 'Cảnh báo nguyên liệu sắp hết',
          message: `Nguyên liệu "${ing.Name}" còn khả dụng ${remainingAvail.toFixed(2)} (dưới mức tối thiểu ${ing.MinStock}).`,
          referenceType: 'Ingredient',
          referenceId: ingredientId,
        },
        conn
      );
      pendingEvents.push({
        target: 'role',
        role: 'RestaurantAdmin',
        event: 'inventory:low_stock',
        payload: { ingredientId, name: ing.Name, available: remainingAvail },
      });
    }
  }

  for (const depMenuId of depletedMenuItemIds) {
    await inventoryModel.disableMenuItem(depMenuId, conn);
    pendingEvents.push({
      target: 'all',
      event: 'menu:updated',
      payload: { menuItemId: depMenuId, isAvailable: false, reason: 'OUT_OF_INGREDIENT' },
    });
  }
  return { reserved: true, pendingEvents };
};

const consumeReservedIngredientsForOrderLine = async (conn, { orderLineId, staffId = null }) => {
  const consumedCnt = await inventoryModel.countOrderLineConsumeTx(orderLineId, conn);
  if (consumedCnt > 0) return { alreadyConsumed: true, pendingEvents: [] };

  const resRows = await inventoryModel.findReservedTotalsByOrderLine(orderLineId, conn);
  if (!resRows.length) return { consumed: false, pendingEvents: [] };

  for (const r of resRows) {
    const qty = parseFloat(r.TotalQty || 0);
    if (qty <= 0) continue;
    const ing = await inventoryModel.findIngredientActualReservedForUpdate(r.IngredientID, conn);
    if (!ing) continue;
    const beforeActual = parseFloat(ing.ActualStock);
    const beforeReserved = parseFloat(ing.ReservedStock);
    const afterActual = Math.max(0, beforeActual - qty);
    const afterReserved = Math.max(0, beforeReserved - qty);

    await inventoryModel.updateIngredientActualAndReserved(r.IngredientID, afterActual, afterReserved, conn);
    await inventoryModel.insertInventoryTransaction(
      {
        ingredientId: r.IngredientID,
        transactionType: 'CONSUME',
        quantity: qty,
        beforeActual,
        afterActual,
        beforeReserved,
        afterReserved,
        referenceType: 'ORDER_LINE',
        referenceId: orderLineId,
        staffId,
        note: `Xuất kho chế biến dòng món #${orderLineId}`,
      },
      conn
    );
  }
  return {
    consumed: true,
    pendingEvents: [
      { target: 'staff', event: 'inventory:updated', payload: { orderLineId } },
    ],
  };
};

const releaseReservedIngredientsForOrderLine = async (conn, { orderLineId, staffId = null, reason = 'Hủy món' }) => {
  const { consumedCnt, releasedCnt } = await inventoryModel.countOrderLineConsumeOrReleaseTx(orderLineId, conn);
  if (consumedCnt > 0 || releasedCnt > 0) {
    return { released: false, pendingEvents: [] };
  }

  const resRows = await inventoryModel.findReservedTotalsByOrderLine(orderLineId, conn);
  if (!resRows.length) return { released: false, pendingEvents: [] };

  for (const r of resRows) {
    const qty = parseFloat(r.TotalQty || 0);
    if (qty <= 0) continue;
    const ing = await inventoryModel.findIngredientActualReservedForUpdate(r.IngredientID, conn);
    if (!ing) continue;
    const actual = parseFloat(ing.ActualStock);
    const beforeReserved = parseFloat(ing.ReservedStock);
    const afterReserved = Math.max(0, beforeReserved - qty);

    await inventoryModel.updateIngredientReservedStock(r.IngredientID, afterReserved, conn);
    await inventoryModel.insertInventoryTransaction(
      {
        ingredientId: r.IngredientID,
        transactionType: 'RELEASE_RESERVE',
        quantity: qty,
        beforeActual: actual,
        afterActual: actual,
        beforeReserved,
        afterReserved,
        referenceType: 'ORDER_LINE',
        referenceId: orderLineId,
        staffId,
        note: reason,
      },
      conn
    );
  }
  return {
    released: true,
    pendingEvents: [
      { target: 'staff', event: 'inventory:updated', payload: { orderLineId } },
    ],
  };
};

const adjustReservedIngredientsForOrderLine = async (conn, { orderLineId, oldQuantity, newQuantity, staffId = null }) => {
  const oldQ = parseFloat(oldQuantity || 0);
  const newQ = parseFloat(newQuantity || 0);
  if (oldQ <= 0 || newQ <= 0 || oldQ === newQ) {
    return { adjusted: false, pendingEvents: [] };
  }

  const { consumedCnt, releasedCnt } = await inventoryModel.countOrderLineConsumeOrReleaseTx(orderLineId, conn);
  if (consumedCnt > 0 || releasedCnt > 0) {
    return { adjusted: false, pendingEvents: [] };
  }

  const resRows = await inventoryModel.findReservedTotalsByOrderLine(orderLineId, conn);
  if (!resRows.length) return { adjusted: false, pendingEvents: [] };

  // Khóa theo IngredientID tăng dần để tránh deadlock
  const sortedRows = [...resRows].sort((a, b) => Number(a.IngredientID) - Number(b.IngredientID));
  const ratioDelta = (newQ - oldQ) / oldQ;
  const pendingEvents = [];

  for (const r of sortedRows) {
    const prevReservedQty = parseFloat(r.TotalQty || 0);
    const deltaIng = Number((prevReservedQty * ratioDelta).toFixed(3));
    if (deltaIng === 0) continue;

    const ing = await inventoryModel.findIngredientStockForUpdate(r.IngredientID, conn);
    if (!ing) continue;

    const actual = parseFloat(ing.ActualStock);
    const beforeReserved = parseFloat(ing.ReservedStock);

    if (deltaIng > 0) {
      const avail = actual - beforeReserved;
      if (avail < deltaIng) {
        throw Object.assign(
          new Error(`Nguyên liệu "${ing.Name}" không đủ để tăng khối lượng món sau cân (còn khả dụng ${avail.toFixed(2)}, cần thêm ${deltaIng.toFixed(2)}).`),
          { statusCode: 409 }
        );
      }
      const afterReserved = beforeReserved + deltaIng;
      await inventoryModel.updateIngredientReservedStock(r.IngredientID, afterReserved, conn);
      await inventoryModel.insertInventoryTransaction(
        {
          ingredientId: r.IngredientID,
          transactionType: 'RESERVE',
          quantity: deltaIng,
          beforeActual: actual,
          afterActual: actual,
          beforeReserved,
          afterReserved,
          referenceType: 'ORDER_LINE',
          referenceId: orderLineId,
          staffId,
          note: `Tăng giữ nguyên liệu sau cân món #${orderLineId} (${oldQ} -> ${newQ} kg)`,
        },
        conn
      );
    } else {
      const releaseQty = Math.abs(deltaIng);
      const afterReserved = Math.max(0, beforeReserved - releaseQty);
      await inventoryModel.updateIngredientReservedStock(r.IngredientID, afterReserved, conn);
      await inventoryModel.insertInventoryTransaction(
        {
          ingredientId: r.IngredientID,
          transactionType: 'RELEASE_RESERVE',
          quantity: releaseQty,
          beforeActual: actual,
          afterActual: actual,
          beforeReserved,
          afterReserved,
          referenceType: 'ORDER_LINE',
          referenceId: orderLineId,
          staffId,
          note: `Hoàn giữ nguyên liệu chênh lệch sau cân món #${orderLineId} (${oldQ} -> ${newQ} kg)`,
        },
        conn
      );
    }
  }

  pendingEvents.push({ target: 'staff', event: 'inventory:updated', payload: { orderLineId } });
  return { adjusted: true, pendingEvents };
};

const flushInventoryEvents = (events = []) => {
  if (!Array.isArray(events) || events.length === 0) return;
  const seenMenuIds = new Set();
  for (const item of events) {
    if (!item || !item.event) continue;
    if (item.event === 'menu:updated' && item.payload?.menuItemId) {
      if (seenMenuIds.has(item.payload.menuItemId)) continue;
      seenMenuIds.add(item.payload.menuItemId);
    }
    if (item.target === 'role' && item.role) {
      emitToRole(item.role, item.event, item.payload);
    } else if (item.target === 'all') {
      getIO()?.emit(item.event, item.payload);
    } else {
      emitToStaff(item.event, item.payload);
    }
  }
};

// ── SUPPLIERS ────────────────────────────────────────────────────────
const listSuppliers = async () => {
  await inventoryModel.ensureSupplierTable();
  return await inventoryModel.findAllSuppliers();
};

const createSupplier = async ({ name, phone = '', email = '', address = '', categoryNote = '' }, actorUser) => {
  await inventoryModel.ensureSupplierTable();
  if (!name || !String(name).trim()) {
    throw Object.assign(new Error('Tên nhà cung cấp là bắt buộc.'), { statusCode: 400 });
  }
  const supplierId = await inventoryModel.insertSupplier({
    name: String(name).trim(),
    phone: phone || null,
    email: email || null,
    address: address || null,
    categoryNote: categoryNote || null,
  });
  await activityLogService.logStaffAction(actorUser, {
    entityType: 'Ingredient',
    entityId: supplierId,
    action: 'SUPPLIER_CREATE',
    severity: LOG_SEVERITY.INFO,
    description: `Thêm nhà cung cấp "${name}".`,
  });
  return { supplierId };
};

const updateSupplier = async (supplierId, { name, phone, email, address, categoryNote, isActive }, actorUser) => {
  await inventoryModel.ensureSupplierTable();
  await inventoryModel.updateSupplierById(supplierId, {
    name: name ? String(name).trim() : null,
    phone: phone !== undefined ? phone : null,
    email: email !== undefined ? email : null,
    address: address !== undefined ? address : null,
    categoryNote: categoryNote !== undefined ? categoryNote : null,
    isActive: isActive !== undefined ? (isActive ? 1 : 0) : null,
  });
  await activityLogService.logStaffAction(actorUser, {
    entityType: 'Ingredient',
    entityId: Number(supplierId),
    action: 'SUPPLIER_UPDATE',
    severity: LOG_SEVERITY.INFO,
    description: `Cập nhật thông tin nhà cung cấp #${supplierId}.`,
  });
  return { supplierId: Number(supplierId) };
};

// ── WASTAGE ──────────────────────────────────────────────────────────
const recordWastage = async ({ ingredientId, quantity, reason = 'Hư hỏng / Hết hạn', note = '' }, actorUser) => {
  const qty = parseFloat(quantity);
  if (!ingredientId || isNaN(qty) || qty <= 0) {
    throw Object.assign(new Error('Nguyên liệu và số lượng hao hụt > 0 là bắt buộc.'), { statusCode: 400 });
  }
  const conn = await pool.getConnection();
  try {
    await conn.beginTransaction();
    const ing = await inventoryModel.findIngredientForUpdate(ingredientId, conn);
    if (!ing) throw Object.assign(new Error('Không tìm thấy nguyên liệu.'), { statusCode: 404 });

    const beforeActual = parseFloat(ing.ActualStock);
    const beforeReserved = parseFloat(ing.ReservedStock);
    if (beforeActual - beforeReserved < qty) {
      throw Object.assign(new Error(`Tồn khả dụng của "${ing.Name}" không đủ để ghi nhận hao hụt ${qty}.`), { statusCode: 409 });
    }
    const afterActual = beforeActual - qty;
    const fullNote = `[Hao hụt: ${reason}] ${note || ''}`.trim();

    await inventoryModel.updateIngredientActualStock(ingredientId, afterActual, conn);
    await inventoryModel.insertInventoryTransaction(
      {
        ingredientId,
        transactionType: 'EXPORT',
        quantity: qty,
        beforeActual,
        afterActual,
        beforeReserved,
        afterReserved: beforeReserved,
        referenceType: 'WASTAGE',
        staffId: actorUser.staffId,
        note: fullNote,
      },
      conn
    );
    await inventoryModel.insertNotificationInTx(
      {
        targetRole: 'RestaurantAdmin',
        type: 'INVENTORY_WASTAGE',
        title: 'Ghi nhận hao hụt nguyên liệu',
        message: `${actorUser.fullName} báo hủy/hao hụt ${qty} ${ing.Name} (${reason}).`,
        referenceType: 'Ingredient',
        referenceId: ingredientId,
      },
      conn
    );
    const syncedMenus = await syncMenuStockByIngredientIds(conn, [ingredientId]);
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
    if (syncedMenus.length > 0) {
      getIO()?.emit('menu:updated', { type: 'WASTAGE_STOCK_SYNC', syncedMenus });
    }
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
  adjustReservedIngredientsForOrderLine,
  flushInventoryEvents,
  listSuppliers,
  createSupplier,
  updateSupplier,
  recordWastage,
};
