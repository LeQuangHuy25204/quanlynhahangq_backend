'use strict';

const { pool } = require('../config/db');

/**
 * Tạo Order record.
 * OrderNumber tự sinh theo pattern: ORD-{YYYYMMDD}-{random 6 hex}
 */
const createOrder = async ({ sessionId, participantId, status, createdByStaffId = null }, conn = pool) => {
  const vnDate = new Intl.DateTimeFormat('en-CA', {
    timeZone: 'Asia/Ho_Chi_Minh',
    year: 'numeric',
    month: '2-digit',
    day: '2-digit',
  }).format(new Date());
  const dateStr = vnDate.replace(/-/g, '');
  const random = Math.floor(Math.random() * 0xFFFFFF).toString(16).toUpperCase().padStart(6, '0');
  const orderNumber = `ORD-${dateStr}-${random}`;

  const [result] = await conn.execute(
    `INSERT INTO \`order\` (SessionID, ParticipantID, OrderNumber, Status, CreatedByStaffID)
     VALUES (?, ?, ?, ?, ?)`,
    [sessionId, participantId, orderNumber, status, createdByStaffId]
  );
  return { orderId: result.insertId, orderNumber };
};

/**
 * Tạo các OrderLines kèm snapshot giá gốc, phụ thu tùy chọn và lưu orderline_option.
 * Trả về danh sách { orderLineId, ...line }.
 */
const createOrderLines = async (orderId, lines, conn = pool) => {
  if (!lines || lines.length === 0) return [];
  const inserted = [];

  for (const line of lines) {
    const qty = parseFloat(line.quantity);
    const basePrice = parseFloat(line.baseUnitPrice ?? line.unitPrice ?? 0);
    const optionsPrice = parseFloat(line.optionsTotalPrice ?? 0);
    const unitPrice = parseFloat(line.unitPrice ?? (basePrice + optionsPrice));
    const lineTotal = Math.round(qty * unitPrice * 100) / 100;

    const [res] = await conn.execute(
      `INSERT INTO orderline
         (OrderID, MenuItemID, PromotionID, Quantity, BaseUnitPrice, OptionsTotalPrice, UnitPrice, LineTotal, Note, Status, DiscountApplied)
       VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, 0.00)`,
      [
        orderId,
        line.menuItemId,
        line.promotionId || null,
        qty,
        basePrice,
        optionsPrice,
        unitPrice,
        lineTotal,
        line.note || null,
        line.status,
      ]
    );
    const orderLineId = res.insertId;

    if (Array.isArray(line.selectedOptions) && line.selectedOptions.length > 0) {
      const optPlaceholders = line.selectedOptions.map(() => '(?, ?, ?, ?, ?, ?)').join(', ');
      const optValues = line.selectedOptions.flatMap((opt) => [
        orderLineId,
        opt.optionGroupId || null,
        opt.optionValueId || null,
        opt.optionGroupName,
        opt.optionValueName,
        parseFloat(opt.extraPrice || 0),
      ]);
      await conn.execute(
        `INSERT INTO orderline_option
           (OrderLineID, OptionGroupID, OptionValueID, OptionGroupNameSnapshot, OptionValueNameSnapshot, ExtraPriceSnapshot)
         VALUES ${optPlaceholders}`,
        optValues
      );
    }

    inserted.push({ ...line, orderLineId });
  }

  return inserted;
};

/**
 * Helper: Gắn danh sách options từ orderline_option vào mảng lines.
 */
const attachOptionsToLines = async (lines, conn = pool) => {
  if (!lines || lines.length === 0) return lines;
  const ids = lines.map((l) => l.OrderLineID).filter(Boolean);
  if (ids.length === 0) return lines;

  const ph = ids.map(() => '?').join(', ');
  const [optRows] = await conn.execute(
    `SELECT OrderLineOptionID, OrderLineID, OptionGroupID, OptionValueID,
            OptionGroupNameSnapshot AS OptionGroupName,
            OptionValueNameSnapshot AS OptionValueName,
            ExtraPriceSnapshot AS ExtraPrice
     FROM orderline_option
     WHERE OrderLineID IN (${ph})
     ORDER BY OrderLineOptionID ASC`,
    ids
  );

  const optMap = new Map();
  for (const o of optRows) {
    if (!optMap.has(o.OrderLineID)) optMap.set(o.OrderLineID, []);
    optMap.get(o.OrderLineID).push({
      optionGroupId: o.OptionGroupID,
      optionValueId: o.OptionValueID,
      optionGroupName: o.OptionGroupName,
      optionValueName: o.OptionValueName,
      extraPrice: parseFloat(o.ExtraPrice || 0),
    });
  }

  return lines.map((l) => ({
    ...l,
    options: optMap.get(l.OrderLineID) || [],
  }));
};

/**
 * Lấy Order kèm OrderLines và Options.
 */
const findOrderWithLines = async (orderId) => {
  const [[orderRows], [lineRows]] = await Promise.all([
    pool.execute(
      `SELECT o.OrderID, o.OrderNumber, o.Status, o.CreatedAt,
              o.SessionID, o.ParticipantID, s.SessionToken
       FROM \`order\` o
       INNER JOIN session s ON o.SessionID = s.SessionID
       WHERE o.OrderID = ?`,
      [orderId]
    ),
    pool.execute(
      `SELECT ol.OrderLineID, ol.MenuItemID, mi.Name AS MenuItemName, ol.PromotionID,
              ol.Quantity, ol.BaseUnitPrice, ol.OptionsTotalPrice, ol.UnitPrice, ol.LineTotal,
              ol.Note, ol.Status, ol.DiscountApplied
       FROM orderline ol
       INNER JOIN menuitem mi ON ol.MenuItemID = mi.MenuItemID
       WHERE ol.OrderID = ?`,
      [orderId]
    ),
  ]);

  if (!orderRows[0]) return null;
  const linesWithOpts = await attachOptionsToLines(lineRows);
  return { ...orderRows[0], lines: linesWithOpts };
};

/**
 * Tìm 1 OrderLine bằng ID (1 nhà hàng, kèm Table/Area/Room).
 */
const findOrderLineById = async (orderLineId, conn = pool) => {
  const [rows] = await conn.execute(
    `SELECT ol.OrderLineID, ol.OrderID, ol.MenuItemID, mi.Name AS MenuItemName,
            ol.PromotionID, ol.Quantity, ol.BaseUnitPrice, ol.OptionsTotalPrice, ol.UnitPrice,
            ol.LineTotal, ol.Note, ol.Status, ol.DiscountApplied, ol.CancelReason,
            s.SessionID, s.SessionToken, s.Status AS SessionStatus, 1 AS RestaurantID,
            t.TableID, t.Name AS TableName, a.Name AS AreaName, r.Name AS RoomName
     FROM orderline ol
     INNER JOIN menuitem mi ON ol.MenuItemID = mi.MenuItemID
     INNER JOIN \`order\` o ON ol.OrderID = o.OrderID
     INNER JOIN session s ON o.SessionID = s.SessionID
     INNER JOIN \`table\` t ON s.TableID = t.TableID
     INNER JOIN area a ON t.AreaID = a.AreaID
     LEFT JOIN room r ON t.RoomID = r.RoomID
     WHERE ol.OrderLineID = ?`,
    [orderLineId]
  );
  return rows[0] || null;
};

/**
 * Cập nhật số lượng, trạng thái và nhân viên xử lý cho 1 OrderLine.
 */
const updateOrderLineQuantityAndStatus = async (orderLineId, quantity, status, handledByStaffId = null, conn = pool) => {
  const clearCancelReq = [4, 5, 6].includes(Number(status));
  const [result] = await conn.execute(
    `UPDATE orderline
     SET Quantity = ?, LineTotal = ROUND(? * UnitPrice, 2), Status = ?,
         HandledByStaffID = COALESCE(?, HandledByStaffID),
         CancelReason = CASE WHEN ? = 1 AND CancelReason LIKE '[YC_HUY]%' THEN NULL ELSE CancelReason END
     WHERE OrderLineID = ?`,
    [quantity, quantity, status, handledByStaffId, clearCancelReq ? 1 : 0, orderLineId]
  );
  return result.affectedRows;
};

const findActiveOrderByParticipantId = async (sessionId, participantId, conn = pool) => {
  const [rows] = await conn.execute(
    `SELECT OrderID, OrderNumber, Status
     FROM \`order\`
     WHERE SessionID = ? AND ParticipantID = ? AND Status IN (0, 1)
     LIMIT 1`,
    [sessionId, participantId]
  );
  return rows[0] || null;
};

const updateOrderStatus = async (orderId, status) => {
  const [result] = await pool.execute(
    `UPDATE \`order\` SET Status = ? WHERE OrderID = ?`,
    [status, orderId]
  );
  return result.affectedRows;
};

const updateAllOrdersStatusInSession = async (sessionId, status) => {
  const [result] = await pool.execute(
    `UPDATE \`order\` SET Status = ? WHERE SessionID = ?`,
    [status, sessionId]
  );
  return result.affectedRows;
};

const cancelOrderLine = async (orderLineId, { cancelledBy, cancelReason }, conn = pool) => {
  const [result] = await conn.execute(
    `UPDATE orderline
     SET Status = 3, CancelledAt = NOW(), CancelledBy = ?, CancelReason = ?
     WHERE OrderLineID = ?`,
    [cancelledBy, cancelReason || null, orderLineId]
  );
  return result.affectedRows;
};

const setOrderLineCancelRequest = async (orderLineId, cancelReason = null, conn = pool) => {
  const [result] = await conn.execute(
    `UPDATE orderline
     SET CancelReason = ?
     WHERE OrderLineID = ?`,
    [cancelReason, orderLineId]
  );
  return result.affectedRows;
};

const findOrderLinesBySessionId = async (sessionId) => {
  const [rows] = await pool.execute(
    `SELECT ol.OrderLineID, ol.MenuItemID, mi.Name AS MenuItemName,
            ol.Quantity, ol.BaseUnitPrice, ol.OptionsTotalPrice, ol.UnitPrice, ol.LineTotal,
            ol.Note, ol.Status, ol.CancelReason, ol.CancelledAt,
            (CASE WHEN ol.Status != 3 AND ol.CancelReason LIKE '[YC_HUY]%' THEN 1 ELSE 0 END) AS CancelRequested,
            o.OrderID, o.Status AS OrderStatus, mi.IsWeightBased, sp.GuestName
     FROM orderline ol
     INNER JOIN menuitem mi ON ol.MenuItemID = mi.MenuItemID
     INNER JOIN \`order\` o ON ol.OrderID = o.OrderID
     LEFT JOIN sessionparticipant sp ON o.ParticipantID = sp.ParticipantID
     WHERE o.SessionID = ?
     ORDER BY o.CreatedAt DESC, ol.OrderLineID ASC`,
    [sessionId]
  );
  return await attachOptionsToLines(rows);
};

/**
 * Lấy danh sách tất cả order và order lines của nhà hàng (cho Bếp, Phục vụ, Thu ngân).
 */
const findOrders = async (status = null) => {
  let query = `SELECT
       o.OrderID, o.OrderNumber, o.Status AS OrderStatus, o.SessionID, o.CreatedAt AS OrderCreatedAt,
       t.TableID, t.Name AS TableName, a.Name AS AreaName, r.Name AS RoomName,
       ol.OrderLineID, ol.MenuItemID, mi.Name AS MenuItemName, mi.IsWeightBased,
       ol.Quantity, ol.BaseUnitPrice, ol.OptionsTotalPrice, ol.UnitPrice, ol.LineTotal,
       ol.Status, ol.Note, ol.CancelReason,
       (CASE WHEN ol.Status != 3 AND ol.CancelReason LIKE '[YC_HUY]%' THEN 1 ELSE 0 END) AS CancelRequested,
       ol.CreatedAt AS LineCreatedAt, sp.GuestName
     FROM \`order\` o
     INNER JOIN session s ON o.SessionID = s.SessionID
     INNER JOIN \`table\` t ON s.TableID = t.TableID
     INNER JOIN area a ON t.AreaID = a.AreaID
     LEFT JOIN room r ON t.RoomID = r.RoomID
     INNER JOIN orderline ol ON o.OrderID = ol.OrderID
     INNER JOIN menuitem mi ON ol.MenuItemID = mi.MenuItemID
     LEFT JOIN sessionparticipant sp ON o.ParticipantID = sp.ParticipantID
     WHERE ol.Status != 3 AND (s.Status != 2 OR ol.Status IN (0, 1, 2, 4, 5))`;

  const params = [];
  if (status !== null && status !== undefined) {
    query += ` AND o.Status = ?`;
    params.push(parseInt(status, 10));
  }
  query += ` ORDER BY ol.CreatedAt ASC`;

  const [rows] = await pool.execute(query, params);
  const linesWithOpts = await attachOptionsToLines(rows);

  const ordersMap = {};
  linesWithOpts.forEach((row) => {
    if (!ordersMap[row.OrderID]) {
      ordersMap[row.OrderID] = {
        OrderID: row.OrderID,
        SessionID: row.SessionID,
        OrderNumber: row.OrderNumber,
        OrderStatus: row.OrderStatus,
        TableID: row.TableID,
        TableName: row.TableName,
        AreaName: row.AreaName,
        RoomName: row.RoomName,
        CreatedAt: row.OrderCreatedAt,
        lines: [],
      };
    }
    ordersMap[row.OrderID].lines.push({
      OrderLineID: row.OrderLineID,
      MenuItemID: row.MenuItemID,
      MenuItemName: row.MenuItemName,
      IsWeightBased: row.IsWeightBased,
      Quantity: row.Quantity,
      BaseUnitPrice: parseFloat(row.BaseUnitPrice || 0),
      OptionsTotalPrice: parseFloat(row.OptionsTotalPrice || 0),
      UnitPrice: parseFloat(row.UnitPrice || 0),
      LineTotal: parseFloat(row.LineTotal || 0),
      Status: row.Status,
      Note: row.Note,
      CancelReason: row.CancelReason,
      CancelRequested: row.CancelRequested === 1,
      GuestName: row.GuestName,
      CreatedAt: row.LineCreatedAt,
      options: row.options || [],
    });
  });

  return Object.values(ordersMap);
};

module.exports = {
  createOrder,
  createOrderLines,
  findOrderWithLines,
  findOrderLineById,
  updateOrderLineQuantityAndStatus,
  findActiveOrderByParticipantId,
  updateOrderStatus,
  updateAllOrdersStatusInSession,
  cancelOrderLine,
  setOrderLineCancelRequest,
  findOrderLinesBySessionId,
  findOrders,
};
