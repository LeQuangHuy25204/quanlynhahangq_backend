'use strict';

const { pool } = require('../config/db');
const orderModel = require('../models/order.model');
const menuModel = require('../models/menu.model');
const sessionModel = require('../models/session.model');
const activityLogService = require('./activityLog.service');
const inventoryService = require('./inventory.service');
const { emitToStaff, emitToRole, emitToSession } = require('../utils/socket');
const { ORDER_STATUS, ORDER_LINE_STATUS, SESSION_STATUS, LOG_SEVERITY, ROLE_CODE } = require('../constants/status');

/**
 * Validate và tính snapshot các nhóm tùy chọn (Size, Mức cay, Topping...) từ dữ liệu DB.
 */
const resolveAndValidateOptions = (menuItem, rawOptionValueIds = []) => {
  const selectedIds = Array.isArray(rawOptionValueIds)
    ? [...new Set(rawOptionValueIds.map((id) => Number(id)).filter((id) => Number.isInteger(id) && id > 0))]
    : [];

  const optionGroups = Array.isArray(menuItem.optionGroups) ? menuItem.optionGroups : [];
  const selectedOptions = [];
  let optionsTotalPrice = 0;

  // Map OptionValueID -> { group, value }
  const valueLookup = new Map();
  for (const g of optionGroups) {
    for (const v of g.values || []) {
      valueLookup.set(Number(v.optionValueId), { group: g, value: v });
    }
  }

  // Đếm số lượng chọn theo từng group
  const countByGroup = new Map();
  for (const valId of selectedIds) {
    const found = valueLookup.get(valId);
    if (!found) {
      throw Object.assign(
        new Error(`Tùy chọn #${valId} không thuộc món "${menuItem.Name}".`),
        { statusCode: 400 }
      );
    }
    const gId = found.group.optionGroupId;
    countByGroup.set(gId, (countByGroup.get(gId) || 0) + 1);
    optionsTotalPrice += parseFloat(found.value.extraPrice || 0);
    selectedOptions.push({
      optionGroupId: gId,
      optionValueId: found.value.optionValueId,
      optionGroupName: found.group.name,
      optionValueName: found.value.name,
      extraPrice: parseFloat(found.value.extraPrice || 0),
    });
  }

  // Kiểm tra ràng buộc từng nhóm tùy chọn
  for (const g of optionGroups) {
    const count = countByGroup.get(g.optionGroupId) || 0;
    if (g.selectionType === 'SINGLE' && count > 1) {
      throw Object.assign(
        new Error(`Nhóm "${g.name}" của món "${menuItem.Name}" chỉ được chọn tối đa 1 tùy chọn.`),
        { statusCode: 400 }
      );
    }
    const minReq = g.isRequired ? Math.max(1, Number(g.minSelect || 0)) : Number(g.minSelect || 0);
    if (count < minReq) {
      throw Object.assign(
        new Error(`Món "${menuItem.Name}" yêu cầu chọn ít nhất ${minReq} tùy chọn trong nhóm "${g.name}".`),
        { statusCode: 400 }
      );
    }
    if (g.maxSelect && count > Number(g.maxSelect)) {
      throw Object.assign(
        new Error(`Nhóm "${g.name}" của món "${menuItem.Name}" chỉ được chọn tối đa ${g.maxSelect} tùy chọn.`),
        { statusCode: 400 }
      );
    }
  }

  return { selectedOptions, optionsTotalPrice, selectedIds };
};

/**
 * Đặt món — luồng nghiệp vụ cốt lõi (1 nhà hàng, có biến thể món & giữ chỗ nguyên liệu).
 */
const placeOrder = async ({ sessionToken, participantId, items, actorOverride = null }) => {
  if (!sessionToken || !participantId || !items || items.length === 0) {
    const err = new Error('sessionToken, participantId và items là bắt buộc.');
    err.statusCode = 400;
    throw err;
  }

  const session = await sessionModel.findSessionByToken(sessionToken);
  if (!session) {
    const err = new Error('Phiên không tồn tại.');
    err.statusCode = 404;
    throw err;
  }

  const restaurantId = session.RestaurantID || parseInt(process.env.RESTAURANT_ID, 10) || 1;
  if (session.Status !== SESSION_STATUS.OPEN) {
    const err = new Error(
      session.Status === SESSION_STATUS.WAITING_OPEN
        ? 'Phiên chưa được nhân viên mở bàn. Vui lòng chờ.'
        : 'Phiên đã đóng, không thể đặt thêm món.'
    );
    err.statusCode = 409;
    throw err;
  }

  const existingLines = await orderModel.findOrderLinesBySessionId(session.SessionID);
  if (existingLines.some((line) => line.OrderStatus === ORDER_STATUS.WAITING_PAYMENT)) {
    const err = new Error('Bàn đã yêu cầu thanh toán, không thể gọi thêm món.');
    err.statusCode = 409;
    throw err;
  }

  const orderLinesData = [];
  const errors = [];

  for (const item of items) {
    const { menuItemId, quantity, note } = item;
    const rawOptIds = item.selectedOptionValueIds || item.optionValueIds || [];

    if (!menuItemId || quantity === undefined || parseFloat(quantity) <= 0) {
      errors.push(`Dữ liệu không hợp lệ cho menuItemId ${menuItemId}.`);
      continue;
    }

    const menuItem = await menuModel.findMenuItemById(menuItemId);
    if (!menuItem || !menuItem.IsActive) {
      errors.push(`Món #${menuItemId} không tồn tại hoặc đã ngừng kinh doanh.`);
      continue;
    }
    if (!menuItem.IsAvailable) {
      errors.push(`Món "${menuItem.Name}" hiện đã hết hàng hoặc tạm ngưng phục vụ.`);
      continue;
    }
    if (Number(menuItem.MissingIngredientCount || 0) > 0) {
      errors.push(`Món "${menuItem.Name}" hiện không đủ nguyên liệu để chế biến.`);
      continue;
    }
    if (menuItem.StockQuantity !== null && menuItem.StockQuantity !== undefined) {
      const availQty = parseFloat(menuItem.StockQuantity);
      if (parseFloat(quantity) > availQty) {
        errors.push(`Món "${menuItem.Name}" chỉ còn ${availQty} ${menuItem.Unit || 'phần'}, không đủ số lượng bạn đặt.`);
        continue;
      }
    }

    const { selectedOptions, optionsTotalPrice, selectedIds } = resolveAndValidateOptions(menuItem, rawOptIds);
    const baseUnitPrice = parseFloat(menuItem.BasePrice);
    const unitPrice = baseUnitPrice + optionsTotalPrice;
    const isWeightBased = menuItem.IsWeightBased === 1;
    const lineStatus = isWeightBased
      ? ORDER_LINE_STATUS.WAITING_WEIGH
      : ORDER_LINE_STATUS.WAITING_CONFIRM;

    orderLinesData.push({
      menuItemId,
      menuItemName: menuItem.Name,
      quantity: parseFloat(quantity),
      baseUnitPrice,
      optionsTotalPrice,
      unitPrice,
      selectedOptions,
      selectedOptionValueIds: selectedIds,
      note,
      status: lineStatus,
    });
  }

  if (orderLinesData.length === 0) {
    const err = new Error(`Không thể tạo đơn: ${errors.join('; ')}`);
    err.statusCode = 422;
    throw err;
  }

  const conn = await pool.getConnection();
  let orderIdToUse;
  let insertedLines = [];
  try {
    await conn.beginTransaction();

    // Kiểm tra và trừ StockQuantity nếu món có theo dõi số lượng phần trực tiếp
    for (const line of orderLinesData) {
      const [mRows] = await conn.execute(
        `SELECT StockQuantity, IsAvailable, Name FROM menuitem WHERE MenuItemID = ? FOR UPDATE`,
        [line.menuItemId]
      );
      const m = mRows[0];
      if (!m || !m.IsAvailable) {
        throw Object.assign(new Error(`Món "${line.menuItemName}" vừa tạm ngưng phục vụ.`), { statusCode: 409 });
      }
      if (m.StockQuantity !== null && m.StockQuantity !== undefined) {
        const cur = parseFloat(m.StockQuantity);
        if (cur < line.quantity) {
          throw Object.assign(new Error(`Món "${line.menuItemName}" chỉ còn ${cur} phần.`), { statusCode: 409 });
        }
        const nextStock = cur - line.quantity;
        await conn.execute(
          `UPDATE menuitem SET StockQuantity = ?, IsAvailable = CASE WHEN ? <= 0 THEN 0 ELSE IsAvailable END WHERE MenuItemID = ?`,
          [nextStock, nextStock, line.menuItemId]
        );
      }
    }

    const activeOrder = await orderModel.findActiveOrderByParticipantId(
      session.SessionID,
      parseInt(participantId, 10),
      conn
    );

    if (activeOrder) {
      orderIdToUse = activeOrder.OrderID;
    } else {
      const { orderId } = await orderModel.createOrder({
        sessionId: session.SessionID,
        participantId: parseInt(participantId, 10),
        status: ORDER_STATUS.PENDING,
        createdByStaffId: actorOverride?.staffId ?? null,
      }, conn);
      orderIdToUse = orderId;
    }

    insertedLines = await orderModel.createOrderLines(orderIdToUse, orderLinesData, conn);

    // Giữ chỗ nguyên liệu theo công thức định lượng (Recipe)
    const pendingInventoryEvents = [];
    for (const line of insertedLines) {
      const reserveRes = await inventoryService.reserveIngredientsForOrderLine(conn, {
        orderLineId: line.orderLineId,
        menuItemId: line.menuItemId,
        quantity: line.quantity,
        optionValueIds: line.selectedOptionValueIds,
        staffId: actorOverride?.staffId ?? null,
      });
      if (reserveRes?.pendingEvents?.length) {
        pendingInventoryEvents.push(...reserveRes.pendingEvents);
      }
    }

    await conn.commit();
    inventoryService.flushInventoryEvents(pendingInventoryEvents);
  } catch (err) {
    await conn.rollback();
    throw err;
  } finally {
    conn.release();
  }

  const finalOrder = await orderModel.findOrderWithLines(orderIdToUse);

  const itemsSummary = insertedLines.map((l) => ({
    orderLineId: l.orderLineId,
    menuItemId: l.menuItemId,
    name: l.menuItemName,
    quantity: Number(l.quantity),
    unitPrice: l.unitPrice,
    options: l.selectedOptions.map((o) => o.optionValueName),
    status: l.status,
  }));

  if (actorOverride) {
    await activityLogService.logStaffAction(actorOverride, {
      entityType: 'Order',
      entityId: orderIdToUse,
      action: 'ORDER_STAFF_ADD',
      severity: LOG_SEVERITY.INFO,
      description: `Nhân viên thêm ${insertedLines.length} món vào ${session.TableName || `Phiên #${session.SessionID}`} (Đơn #${orderIdToUse}).`,
      newValue: { sessionId: session.SessionID, orderId: orderIdToUse, items: itemsSummary },
    });
  } else {
    let guestLabel = null;
    try {
      const participants = await sessionModel.getSessionParticipants(session.SessionID);
      const found = participants.find((p) => Number(p.ParticipantID) === Number(participantId));
      if (found?.GuestName) guestLabel = `Khách: ${found.GuestName}`;
    } catch {
      // Fallback
    }
    await activityLogService.logGuestAction({
      restaurantId,
      actorName: guestLabel || `Khách tại ${session.TableName || `Phiên #${session.SessionID}`}`,
      entityType: 'Order',
      entityId: orderIdToUse,
      action: 'ORDER_CREATE',
      severity: LOG_SEVERITY.INFO,
      description: `Gửi đơn gọi ${insertedLines.length} món tại ${session.TableName || `Phiên #${session.SessionID}`} (Đơn #${orderIdToUse}).`,
      newValue: { sessionId: session.SessionID, orderId: orderIdToUse, items: itemsSummary },
    });
  }

  emitToStaff('order:created', {
    sessionId: session.SessionID,
    tableId: session.TableID,
    tableName: session.TableName,
    orderId: orderIdToUse,
    items: itemsSummary,
  });
  emitToSession(sessionToken, 'order:created', { orderId: orderIdToUse, sessionId: session.SessionID });

  return {
    order: finalOrder,
    warnings: errors.length > 0 ? errors : undefined,
  };
};

/**
 * Phục vụ cân món và cập nhật trọng lượng.
 */
const updateOrderLineWeight = async (orderLineId, weight, actorUser) => {
  if (weight == null || parseFloat(weight) <= 0) {
    throw Object.assign(new Error('Khối lượng phải là số lớn hơn 0.'), { statusCode: 400 });
  }

  const orderLine = await orderModel.findOrderLineById(orderLineId);
  if (!orderLine) {
    throw Object.assign(new Error('Không tìm thấy món ăn trong đơn (OrderLine).'), { statusCode: 404 });
  }
  if (orderLine.Status !== ORDER_LINE_STATUS.WAITING_WEIGH) {
    throw Object.assign(new Error('Món ăn không ở trạng thái CHỜ CÂN.'), { statusCode: 409 });
  }

  const newStatus = ORDER_LINE_STATUS.CONFIRMED;
  const newWeight = parseFloat(weight);
  const oldQty = parseFloat(orderLine.Quantity || 0);
  const delta = oldQty - newWeight;

  const conn = await pool.getConnection();
  let adjustRes = null;
  try {
    await conn.beginTransaction();
    await orderModel.updateOrderLineQuantityAndStatus(orderLineId, newWeight, newStatus, actorUser.staffId, conn);
    if (delta !== 0) {
      await conn.execute(
        `UPDATE menuitem SET StockQuantity = CASE WHEN StockQuantity IS NOT NULL THEN GREATEST(0, StockQuantity + ?) ELSE NULL END WHERE MenuItemID = ?`,
        [delta, orderLine.MenuItemID]
      );
      adjustRes = await inventoryService.adjustReservedIngredientsForOrderLine(conn, {
        orderLineId: Number(orderLineId),
        oldQuantity: oldQty,
        newQuantity: newWeight,
        staffId: actorUser.staffId,
      });
    }
    await conn.commit();
    inventoryService.flushInventoryEvents(adjustRes?.pendingEvents);
  } catch (err) {
    await conn.rollback();
    throw err;
  } finally {
    conn.release();
  }

  await activityLogService.logStaffAction(actorUser, {
    entityType: 'OrderLine',
    entityId: Number(orderLineId),
    action: 'ORDER_LINE_WEIGH',
    severity: LOG_SEVERITY.WARNING,
    description: `Cân món "${orderLine.MenuItemName}" (#${orderLineId}): ${oldQty} -> ${newWeight} kg.`,
    oldValue: { menuItemName: orderLine.MenuItemName, quantity: oldQty, status: orderLine.Status },
    newValue: { menuItemName: orderLine.MenuItemName, quantity: newWeight, status: newStatus },
  });

  emitToStaff('orderline:updated', { orderLineId: Number(orderLineId), status: newStatus, quantity: newWeight, sessionId: orderLine.SessionID });
  if (orderLine.SessionToken) {
    emitToSession(orderLine.SessionToken, 'orderline:updated', { orderLineId: Number(orderLineId), status: newStatus, quantity: newWeight });
  }

  return { orderLineId: Number(orderLineId), quantity: newWeight, status: newStatus };
};

/**
 * Nhân viên bếp / phục vụ cập nhật trạng thái món ăn.
 * Khi món chuyển sang COOKING hoặc READY hoặc SERVED -> thực xuất kho (CONSUME) đúng 1 lần.
 */
const updateOrderLineStatus = async (orderLineId, status, actorUser) => {
  const parsedStatus = parseInt(status, 10);
  if (isNaN(parsedStatus) || !Object.values(ORDER_LINE_STATUS).includes(parsedStatus)) {
    throw Object.assign(new Error('Trạng thái món không hợp lệ.'), { statusCode: 400 });
  }

  const orderLine = await orderModel.findOrderLineById(orderLineId);
  if (!orderLine) {
    throw Object.assign(new Error('Không tìm thấy dòng món ăn.'), { statusCode: 404 });
  }

  if (orderLine.Status === parsedStatus) {
    return { orderLineId: Number(orderLineId), status: parsedStatus, message: 'Trạng thái món không đổi.' };
  }

  const conn = await pool.getConnection();
  try {
    await conn.beginTransaction();

    let consumeRes = null;
    if ([ORDER_LINE_STATUS.COOKING, ORDER_LINE_STATUS.READY, ORDER_LINE_STATUS.SERVED].includes(parsedStatus)) {
      consumeRes = await inventoryService.consumeReservedIngredientsForOrderLine(conn, {
        orderLineId: Number(orderLineId),
        staffId: actorUser.staffId,
      });
    }

    await orderModel.updateOrderLineQuantityAndStatus(orderLineId, orderLine.Quantity, parsedStatus, actorUser.staffId, conn);

    if (parsedStatus === ORDER_LINE_STATUS.READY) {
      await conn.execute(
        `INSERT INTO notification (TargetRole, Type, Title, Message, ReferenceType, ReferenceID)
         VALUES ('Waiter', 'DISH_READY', 'Món đã chế biến xong', ?, 'OrderLine', ?)`,
        [`Món "${orderLine.MenuItemName}" (${orderLine.TableName}) đã hoàn thành, sẵn sàng phục vụ.`, orderLineId]
      );
    }

    await conn.commit();
    inventoryService.flushInventoryEvents(consumeRes?.pendingEvents);
  } catch (err) {
    await conn.rollback();
    throw err;
  } finally {
    conn.release();
  }

  await activityLogService.logStaffAction(actorUser, {
    entityType: 'OrderLine',
    entityId: Number(orderLineId),
    action: 'ORDER_LINE_STATUS_UPDATE',
    severity: LOG_SEVERITY.INFO,
    description: `Cập nhật trạng thái món "${orderLine.MenuItemName}" (#${orderLineId}): ${orderLine.Status} -> ${parsedStatus}.`,
    oldValue: { menuItemName: orderLine.MenuItemName, status: orderLine.Status },
    newValue: { menuItemName: orderLine.MenuItemName, status: parsedStatus },
  });

  emitToStaff('orderline:updated', {
    orderLineId: Number(orderLineId),
    status: parsedStatus,
    sessionId: orderLine.SessionID,
    tableName: orderLine.TableName,
    menuItemName: orderLine.MenuItemName,
  });
  if (parsedStatus === ORDER_LINE_STATUS.READY) {
    emitToRole('Waiter', 'orderline:ready', {
      orderLineId: Number(orderLineId),
      tableName: orderLine.TableName,
      menuItemName: orderLine.MenuItemName,
    });
  }
  if (orderLine.SessionToken) {
    emitToSession(orderLine.SessionToken, 'orderline:updated', { orderLineId: Number(orderLineId), status: parsedStatus });
  }

  return { orderLineId: Number(orderLineId), status: parsedStatus, message: 'Cập nhật trạng thái món thành công.' };
};

const prepareSessionForPayment = async (sessionId, actorUser = null) => {
  const session = await sessionModel.findSessionById(sessionId);
  if (!session || session.Status !== SESSION_STATUS.OPEN) {
    throw Object.assign(new Error('Chỉ được yêu cầu thanh toán khi bàn đang phục vụ.'), { statusCode: 409 });
  }

  const lines = await orderModel.findOrderLinesBySessionId(sessionId);
  const activeLines = lines.filter((l) => l.Status !== ORDER_LINE_STATUS.CANCELLED);
  if (activeLines.length === 0) {
    throw Object.assign(new Error('Bàn chưa có món nào được gọi, không thể yêu cầu thanh toán.'), { statusCode: 409 });
  }

  if (lines.some((l) => l.Status === ORDER_LINE_STATUS.COOKING)) {
    throw Object.assign(new Error('Còn món đang chế biến, chưa thể yêu cầu thanh toán.'), { statusCode: 409 });
  }

  if (lines.some((l) => l.Status === ORDER_LINE_STATUS.READY)) {
    throw Object.assign(new Error('Còn món đang chờ phục vụ (bếp đã nấu xong, chưa mang ra bàn), vui lòng phục vụ món trước khi yêu cầu thanh toán.'), { statusCode: 409 });
  }

  const billableLines = lines.filter((l) =>
    l.Status !== ORDER_LINE_STATUS.CANCELLED &&
    l.Status !== ORDER_LINE_STATUS.WAITING_CONFIRM &&
    l.Status !== ORDER_LINE_STATUS.WAITING_WEIGH
  );
  if (billableLines.length === 0) {
    throw Object.assign(new Error('Bàn chưa có món nào được xác nhận hoặc phục vụ để thanh toán.'), { statusCode: 409 });
  }

  const unconfirmed = lines.filter((l) =>
    l.Status === ORDER_LINE_STATUS.WAITING_CONFIRM || l.Status === ORDER_LINE_STATUS.WAITING_WEIGH
  );

  for (const line of unconfirmed) {
    const autoReason = 'Món chưa xác nhận khi yêu cầu thanh toán';
    const conn = await pool.getConnection();
    try {
      await conn.beginTransaction();
      await orderModel.cancelOrderLine(line.OrderLineID, {
        cancelledBy: actorUser?.staffId ?? null,
        cancelReason: autoReason,
      }, conn);
      await conn.execute(
        `UPDATE menuitem SET StockQuantity = CASE WHEN StockQuantity IS NOT NULL THEN StockQuantity + ? ELSE NULL END WHERE MenuItemID = ?`,
        [parseFloat(line.Quantity || 0), line.MenuItemID]
      );
      const releaseRes = await inventoryService.releaseReservedIngredientsForOrderLine(conn, {
        orderLineId: line.OrderLineID,
        staffId: actorUser?.staffId ?? null,
        reason: autoReason,
      });
      await conn.commit();
      inventoryService.flushInventoryEvents(releaseRes?.pendingEvents);
    } catch (err) {
      await conn.rollback();
      throw err;
    } finally {
      conn.release();
    }

    const cancelLogPayload = {
      restaurantId: session.RestaurantID || 1,
      entityType: 'OrderLine',
      entityId: line.OrderLineID,
      action: 'ORDER_LINE_CANCEL',
      severity: LOG_SEVERITY.WARNING,
      description: `Tự hủy món chưa xác nhận "${line.MenuItemName || `#${line.OrderLineID}`}" khi yêu cầu thanh toán.`,
      oldValue: { status: line.Status, quantity: parseFloat(line.Quantity || 0) },
      newValue: { status: ORDER_LINE_STATUS.CANCELLED, cancelReason: autoReason },
    };
    if (actorUser) {
      await activityLogService.logStaffAction(actorUser, cancelLogPayload);
    } else {
      await activityLogService.logGuestAction({
        actorName: `Khách tại ${session.TableName || `Phiên #${sessionId}`}`,
        ...cancelLogPayload,
      });
    }
  }

  return { cancelledCount: unconfirmed.length };
};

let preferredPromoEnsured = false;
const ensurePreferredPromoColumn = async () => {
  if (preferredPromoEnsured) return;
  const [cols] = await pool.execute(
    `SELECT COLUMN_NAME FROM INFORMATION_SCHEMA.COLUMNS
     WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = 'session' AND COLUMN_NAME = 'PreferredPromotionID'`
  );
  if (cols.length === 0) {
    await pool.execute(`ALTER TABLE \`session\` ADD COLUMN PreferredPromotionID bigint(20) DEFAULT NULL`);
  }
  preferredPromoEnsured = true;
};

const requestPayment = async (orderId, sessionToken, promotionId = undefined) => {
  const order = await orderModel.findOrderWithLines(orderId);
  if (!order) {
    throw Object.assign(new Error('Không tìm thấy Order.'), { statusCode: 404 });
  }
  if (order.SessionToken !== sessionToken) {
    throw Object.assign(new Error('Phiên bàn không hợp lệ.'), { statusCode: 403 });
  }
  if (promotionId !== undefined) {
    await ensurePreferredPromoColumn();
    const parsedPromo = promotionId === 0 || promotionId === '0' || promotionId === null ? null : parseInt(promotionId, 10);
    await pool.execute(
      `UPDATE \`session\` SET PreferredPromotionID = ? WHERE SessionID = ?`,
      [Number.isInteger(parsedPromo) && parsedPromo > 0 ? parsedPromo : null, order.SessionID]
    );
  }
  if (order.Status === ORDER_STATUS.WAITING_PAYMENT) {
    return { orderId, message: 'Đã gửi yêu cầu thanh toán trước đó.' };
  }
  if (order.Status === ORDER_STATUS.CANCELLED) {
    throw Object.assign(new Error('Đơn hàng này đã bị hủy.'), { statusCode: 409 });
  }

  await prepareSessionForPayment(order.SessionID);
  await orderModel.updateAllOrdersStatusInSession(order.SessionID, ORDER_STATUS.WAITING_PAYMENT);

  const sessionInfo = await sessionModel.findSessionById(order.SessionID);
  await activityLogService.logGuestAction({
    restaurantId: sessionInfo?.RestaurantID || 1,
    actorName: `Khách tại ${sessionInfo?.TableName || `Phiên #${order.SessionID}`}`,
    entityType: 'Order',
    entityId: Number(orderId),
    action: 'PAYMENT_REQUEST',
    severity: LOG_SEVERITY.INFO,
    description: `Khách yêu cầu thanh toán tại ${sessionInfo?.TableName || `Phiên #${order.SessionID}`} (Đơn #${orderId}).`,
    oldValue: { orderStatus: order.Status },
    newValue: { orderStatus: ORDER_STATUS.WAITING_PAYMENT, sessionId: order.SessionID },
  });

  emitToRole('Cashier', 'payment:requested', { sessionId: order.SessionID, orderId: Number(orderId), tableName: sessionInfo?.TableName });
  emitToStaff('order:payment_requested', { sessionId: order.SessionID, orderId: Number(orderId) });

  return { orderId, status: ORDER_STATUS.WAITING_PAYMENT, message: 'Đã gửi yêu cầu thanh toán tới Thu ngân.' };
};

const staffRequestPayment = async (orderId, actorUser) => {
  const order = await orderModel.findOrderWithLines(orderId);
  if (!order) {
    throw Object.assign(new Error('Không tìm thấy Order.'), { statusCode: 404 });
  }
  if (order.Status === ORDER_STATUS.WAITING_PAYMENT) {
    return { orderId, message: 'Đã gửi yêu cầu thanh toán trước đó.' };
  }
  if (order.Status === ORDER_STATUS.CANCELLED) {
    throw Object.assign(new Error('Đơn hàng này đã bị hủy.'), { statusCode: 409 });
  }

  const { cancelledCount } = await prepareSessionForPayment(order.SessionID, actorUser);
  await orderModel.updateAllOrdersStatusInSession(order.SessionID, ORDER_STATUS.WAITING_PAYMENT);

  const sessionInfo = await sessionModel.findSessionById(order.SessionID);
  await activityLogService.logStaffAction(actorUser, {
    entityType: 'Order',
    entityId: Number(orderId),
    action: 'PAYMENT_REQUEST',
    severity: LOG_SEVERITY.INFO,
    description: `Báo thu ngân thanh toán cho ${sessionInfo?.TableName || `Phiên #${order.SessionID}`} (Đơn #${orderId})${cancelledCount ? `, tự hủy ${cancelledCount} món chưa xác nhận` : ''}.`,
    oldValue: { orderStatus: order.Status },
    newValue: { orderStatus: ORDER_STATUS.WAITING_PAYMENT, sessionId: order.SessionID, cancelledUnconfirmed: cancelledCount },
  });

  emitToRole('Cashier', 'payment:requested', { sessionId: order.SessionID, orderId: Number(orderId), tableName: sessionInfo?.TableName });
  emitToStaff('order:payment_requested', { sessionId: order.SessionID, orderId: Number(orderId) });

  const suffix = cancelledCount ? ` (đã hủy ${cancelledCount} món chưa xác nhận)` : '';
  return { orderId, status: ORDER_STATUS.WAITING_PAYMENT, cancelledCount, message: `Đã báo thu ngân bàn cần thanh toán${suffix}.` };
};

const cancelOrderLine = async (orderLineId, cancelReason, actorUser) => {
  const orderLine = await orderModel.findOrderLineById(orderLineId);
  if (!orderLine) {
    throw Object.assign(new Error('Không tìm thấy dòng món ăn.'), { statusCode: 404 });
  }
  if (orderLine.Status === ORDER_LINE_STATUS.CANCELLED) {
    throw Object.assign(new Error('Món này đã bị hủy trước đó.'), { statusCode: 409 });
  }

  const isManager = actorUser.roleCode === ROLE_CODE.RESTAURANT_ADMIN;
  const isCookingOrLater = [
    ORDER_LINE_STATUS.COOKING,
    ORDER_LINE_STATUS.READY,
    ORDER_LINE_STATUS.SERVED,
  ].includes(orderLine.Status);

  if (isCookingOrLater && !isManager) {
    throw Object.assign(
      new Error('Nhân viên chỉ được hủy các món trước khi Đang chế biến. Với món đang chế biến trở về sau, cần Quản lý nhà hàng phê duyệt.'),
      { statusCode: 403 }
    );
  }

  const cleanReason = cancelReason
    ? String(cancelReason).replace(/^\[YC_HUY\]\s*/i, '').trim()
    : (orderLine.CancelReason ? String(orderLine.CancelReason).replace(/^\[YC_HUY\]\s*/i, '').trim() : '');

  if (!cleanReason) {
    throw Object.assign(new Error('Vui lòng nhập lý do hủy món.'), { statusCode: 400 });
  }

  const conn = await pool.getConnection();
  try {
    await conn.beginTransaction();
    await orderModel.cancelOrderLine(orderLineId, {
      cancelledBy: actorUser.staffId,
      cancelReason: cleanReason,
    }, conn);

    await conn.execute(
      `UPDATE menuitem SET StockQuantity = CASE WHEN StockQuantity IS NOT NULL THEN StockQuantity + ? ELSE NULL END WHERE MenuItemID = ?`,
      [parseFloat(orderLine.Quantity || 0), orderLine.MenuItemID]
    );

    let releaseRes = null;
    if (!isCookingOrLater) {
      releaseRes = await inventoryService.releaseReservedIngredientsForOrderLine(conn, {
        orderLineId: Number(orderLineId),
        staffId: actorUser.staffId,
        reason: cleanReason,
      });
    }
    await conn.commit();
    inventoryService.flushInventoryEvents(releaseRes?.pendingEvents);
  } catch (err) {
    await conn.rollback();
    throw err;
  } finally {
    conn.release();
  }

  await activityLogService.logStaffAction(actorUser, {
    entityType: 'OrderLine',
    entityId: Number(orderLineId),
    action: 'ORDER_LINE_CANCEL',
    severity: isCookingOrLater ? LOG_SEVERITY.CRITICAL : LOG_SEVERITY.WARNING,
    description: `Hủy món "${orderLine.MenuItemName}" (#${orderLineId}, SL ${parseFloat(orderLine.Quantity)})${isCookingOrLater ? ' [Sau chế biến]' : ''}. Lý do: ${cleanReason}`,
    oldValue: {
      menuItemName: orderLine.MenuItemName,
      status: orderLine.Status,
      quantity: parseFloat(orderLine.Quantity),
      unitPrice: parseFloat(orderLine.UnitPrice),
    },
    newValue: {
      status: ORDER_LINE_STATUS.CANCELLED,
      cancelReason: cleanReason,
    },
  });

  emitToStaff('orderline:updated', { orderLineId: Number(orderLineId), status: ORDER_LINE_STATUS.CANCELLED, sessionId: orderLine.SessionID });
  if (orderLine.SessionToken) {
    emitToSession(orderLine.SessionToken, 'orderline:updated', { orderLineId: Number(orderLineId), status: ORDER_LINE_STATUS.CANCELLED });
  }

  return { orderLineId: Number(orderLineId), status: ORDER_LINE_STATUS.CANCELLED, message: 'Đã hủy món thành công.' };
};

const customerRequestCancelLine = async (orderLineId, { sessionToken, cancelReason }) => {
  if (!sessionToken) {
    throw Object.assign(new Error('Thiếu sessionToken xác thực phiên bàn.'), { statusCode: 401 });
  }

  const orderLine = await orderModel.findOrderLineById(orderLineId);
  if (!orderLine) {
    throw Object.assign(new Error('Không tìm thấy món ăn.'), { statusCode: 404 });
  }
  if (orderLine.SessionToken !== sessionToken) {
    throw Object.assign(new Error('Bạn không có quyền thao tác trên phiên bàn này.'), { statusCode: 403 });
  }
  if (orderLine.SessionStatus !== SESSION_STATUS.OPEN) {
    throw Object.assign(new Error('Phiên bàn đã đóng, không thể hủy món.'), { statusCode: 409 });
  }
  if (orderLine.Status === ORDER_LINE_STATUS.CANCELLED) {
    throw Object.assign(new Error('Món này đã được hủy.'), { statusCode: 409 });
  }
  if (orderLine.Status === ORDER_LINE_STATUS.COOKING) {
    throw Object.assign(new Error(`Món "${orderLine.MenuItemName}" hiện đang được bếp chế biến nên không thể hủy!`), { statusCode: 409 });
  }
  if (orderLine.Status === ORDER_LINE_STATUS.READY) {
    throw Object.assign(new Error(`Món "${orderLine.MenuItemName}" đã chế biến xong và đang chờ mang ra bàn nên không thể hủy!`), { statusCode: 409 });
  }
  if (orderLine.Status === ORDER_LINE_STATUS.SERVED) {
    throw Object.assign(new Error(`Món "${orderLine.MenuItemName}" đã được phục vụ ra bàn nên không thể hủy!`), { statusCode: 409 });
  }

  const reasonText = String(cancelReason || 'Khách tự hủy món').replace(/^\[YC_HUY\]\s*/i, '').trim();

  if (
    orderLine.Status === ORDER_LINE_STATUS.WAITING_CONFIRM ||
    orderLine.Status === ORDER_LINE_STATUS.WAITING_WEIGH
  ) {
    const conn = await pool.getConnection();
    try {
      await conn.beginTransaction();
      await orderModel.cancelOrderLine(orderLineId, {
        cancelledBy: null,
        cancelReason: reasonText || 'Khách tự hủy món khi chờ xác nhận',
      }, conn);
      await conn.execute(
        `UPDATE menuitem SET StockQuantity = CASE WHEN StockQuantity IS NOT NULL THEN StockQuantity + ? ELSE NULL END WHERE MenuItemID = ?`,
        [parseFloat(orderLine.Quantity || 0), orderLine.MenuItemID]
      );
      const releaseRes = await inventoryService.releaseReservedIngredientsForOrderLine(conn, {
        orderLineId: Number(orderLineId),
        reason: reasonText || 'Khách tự hủy món',
      });
      await conn.commit();
      inventoryService.flushInventoryEvents(releaseRes?.pendingEvents);
    } catch (err) {
      await conn.rollback();
      throw err;
    } finally {
      conn.release();
    }

    await activityLogService.logGuestAction({
      actorName: 'Khách tại bàn',
      entityType: 'OrderLine',
      entityId: Number(orderLineId),
      action: 'ORDER_LINE_CANCEL',
      severity: LOG_SEVERITY.WARNING,
      description: `Khách tự hủy món "${orderLine.MenuItemName}" (#${orderLineId}) khi đang chờ xác nhận.`,
      oldValue: { menuItemName: orderLine.MenuItemName, status: orderLine.Status, quantity: parseFloat(orderLine.Quantity) },
      newValue: { status: ORDER_LINE_STATUS.CANCELLED, cancelReason: reasonText || 'Khách tự hủy món khi chờ xác nhận' },
    });

    emitToStaff('orderline:updated', { orderLineId: Number(orderLineId), status: ORDER_LINE_STATUS.CANCELLED, sessionId: orderLine.SessionID });

    return {
      orderLineId: Number(orderLineId),
      cancelledDirectly: true,
      status: ORDER_LINE_STATUS.CANCELLED,
      message: `Đã hủy món "${orderLine.MenuItemName}" thành công!`,
    };
  }

  const taggedReason = `[YC_HUY] ${reasonText}`.slice(0, 500);
  await orderModel.setOrderLineCancelRequest(orderLineId, taggedReason);

  await activityLogService.logGuestAction({
    actorName: 'Khách tại bàn',
    entityType: 'OrderLine',
    entityId: Number(orderLineId),
    action: 'ORDER_LINE_CANCEL_REQUEST',
    severity: LOG_SEVERITY.INFO,
    description: `Khách gửi yêu cầu hủy món "${orderLine.MenuItemName}" (#${orderLineId}): ${reasonText}`,
    newValue: { menuItemName: orderLine.MenuItemName, status: orderLine.Status, cancelReason: taggedReason },
  });

  emitToStaff('orderline:cancel_requested', { orderLineId: Number(orderLineId), sessionId: orderLine.SessionID });

  return {
    orderLineId: Number(orderLineId),
    cancelRequested: true,
    cancelReason: taggedReason,
    message: `Đã gửi yêu cầu hủy món "${orderLine.MenuItemName}" tới nhân viên phục vụ.`,
  };
};

const staffRequestManagerCancelLine = async (orderLineId, cancelReason, actorUser) => {
  const orderLine = await orderModel.findOrderLineById(orderLineId);
  if (!orderLine) {
    throw Object.assign(new Error('Không tìm thấy dòng món ăn.'), { statusCode: 404 });
  }
  if (orderLine.Status === ORDER_LINE_STATUS.CANCELLED) {
    throw Object.assign(new Error('Món này đã được hủy.'), { statusCode: 409 });
  }

  const reasonText = String(cancelReason || '').replace(/^\[YC_HUY\]\s*/i, '').trim();
  if (!reasonText) {
    throw Object.assign(new Error('Vui lòng điền lý do xin hủy món để trình Quản lý duyệt.'), { statusCode: 400 });
  }

  const staffLabel = actorUser.fullName || actorUser.username || 'NV';
  const taggedReason = `[YC_HUY] (${staffLabel} xin Quản lý duyệt hủy) ${reasonText}`.slice(0, 500);
  await orderModel.setOrderLineCancelRequest(orderLineId, taggedReason);

  await activityLogService.logStaffAction(actorUser, {
    entityType: 'OrderLine',
    entityId: Number(orderLineId),
    action: 'ORDER_LINE_CANCEL_REQUEST',
    severity: LOG_SEVERITY.WARNING,
    description: `Xin Quản lý duyệt hủy món "${orderLine.MenuItemName}" (#${orderLineId}): ${reasonText}`,
    newValue: { menuItemName: orderLine.MenuItemName, status: orderLine.Status, cancelReason: taggedReason },
  });

  emitToRole('RestaurantAdmin', 'orderline:cancel_requested', { orderLineId: Number(orderLineId), reason: taggedReason });

  return {
    orderLineId: Number(orderLineId),
    cancelRequested: true,
    cancelReason: taggedReason,
    message: 'Đã gửi yêu cầu hủy món kèm lý do lên Quản lý nhà hàng duyệt.',
  };
};

const rejectCancelRequestLine = async (orderLineId, actorUser) => {
  const orderLine = await orderModel.findOrderLineById(orderLineId);
  if (!orderLine) {
    throw Object.assign(new Error('Không tìm thấy dòng món ăn.'), { statusCode: 404 });
  }

  await orderModel.setOrderLineCancelRequest(orderLineId, null);

  await activityLogService.logStaffAction(actorUser, {
    entityType: 'OrderLine',
    entityId: Number(orderLineId),
    action: 'ORDER_LINE_CANCEL_REJECT',
    severity: LOG_SEVERITY.WARNING,
    description: `Từ chối yêu cầu hủy, giữ nguyên món "${orderLine.MenuItemName}" (#${orderLineId}).`,
    oldValue: { cancelReason: orderLine.CancelReason },
    newValue: { cancelReason: null },
  });

  emitToStaff('orderline:updated', { orderLineId: Number(orderLineId), sessionId: orderLine.SessionID });

  return {
    orderLineId: Number(orderLineId),
    cancelRequested: false,
    message: 'Đã từ chối yêu cầu hủy món và giữ nguyên món.',
  };
};

const getOrderLinesBySession = async (sessionId) => {
  return await orderModel.findOrderLinesBySessionId(sessionId);
};

const staffAddItems = async (sessionId, items, actorUser) => {
  const session = await sessionModel.findSessionById(sessionId);
  if (!session) {
    throw Object.assign(new Error('Không tìm thấy phiên bàn.'), { statusCode: 404 });
  }

  const staffName = `NV: ${actorUser.fullName || actorUser.username || actorUser.staffId}`;
  let participant = await sessionModel.findParticipantByName(session.SessionID, staffName);
  const participantId = participant
    ? Object.values(participant)[0]
    : await sessionModel.addParticipant({ sessionId: session.SessionID, guestName: staffName });

  return await placeOrder({
    sessionToken: session.SessionToken,
    participantId,
    items,
    actorOverride: actorUser,
  });
};

const getOrders = async (status = null) => {
  return await orderModel.findOrders(status);
};

const trackOrderByToken = async (sessionToken) => {
  const session = await sessionModel.findSessionByToken(sessionToken);
  if (!session) {
    throw Object.assign(new Error('Phiên không hợp lệ'), { statusCode: 404 });
  }
  const lines = await orderModel.findOrderLinesBySessionId(session.SessionID);
  const orderId = lines.length > 0 ? lines[0].OrderID : null;
  const status = lines.length > 0 ? lines[0].OrderStatus : 0;

  return {
    OrderID: orderId,
    OrderNumber: sessionToken.slice(0, 8).toUpperCase(),
    Status: status,
    SessionStatus: session.Status,
    lines,
  };
};

module.exports = {
  placeOrder,
  staffAddItems,
  updateOrderLineWeight,
  updateOrderLineStatus,
  prepareSessionForPayment,
  requestPayment,
  staffRequestPayment,
  cancelOrderLine,
  customerRequestCancelLine,
  staffRequestManagerCancelLine,
  rejectCancelRequestLine,
  getOrderLinesBySession,
  getOrders,
  trackOrderByToken,
};
