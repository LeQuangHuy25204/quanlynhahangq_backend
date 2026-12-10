'use strict';

const { pool } = require('../config/db');

/**
 * Doanh thu theo ngày của nhà hàng.
 */
const getRevenueDaily = async (restaurantId = 1, startDate, endDate) => {
  let sql = `SELECT
       DATE_FORMAT(i.InvoiceDate, '%Y-%m-%d') AS Date,
       COUNT(DISTINCT i.InvoiceID)  AS TotalInvoices,
       SUM(i.SubTotal)              AS SubTotal,
       SUM(i.VATAmount)             AS VATAmount,
       SUM(i.ServiceFeeAmount)      AS ServiceFeeAmount,
       SUM(i.DiscountAmount)        AS DiscountAmount,
       SUM(i.TotalAmount)           AS TotalRevenue
     FROM invoice i
     INNER JOIN payment p ON i.InvoiceID = p.InvoiceID
     WHERE i.RestaurantID = ?
       AND p.Status = 1`;
  const params = [restaurantId];
  if (startDate && endDate) {
    sql += ' AND DATE(i.InvoiceDate) BETWEEN ? AND ?';
    params.push(startDate, endDate);
  }
  sql += " GROUP BY DATE_FORMAT(i.InvoiceDate, '%Y-%m-%d') ORDER BY Date ASC";
  const [rows] = await pool.execute(sql, params);
  return rows;
};

/**
 * Doanh thu theo từng khung giờ trong ngày.
 */
const getRevenueByHourly = async (restaurantId = 1, date) => {
  const [rows] = await pool.execute(
    `SELECT
       HOUR(i.InvoiceDate) AS Hour,
       COUNT(DISTINCT i.InvoiceID) AS TotalInvoices,
       SUM(i.TotalAmount)          AS TotalRevenue
     FROM invoice i
     INNER JOIN payment p ON i.InvoiceID = p.InvoiceID
     WHERE i.RestaurantID = ?
       AND p.Status = 1
       AND DATE(i.InvoiceDate) = ?
     GROUP BY HOUR(i.InvoiceDate) ORDER BY Hour ASC`,
    [restaurantId, date]
  );
  return rows;
};

/**
 * Top món bán chạy nhất của nhà hàng trong khoảng thời gian.
 */
const getTopSellingItems = async (restaurantId = 1, startDate, endDate, limit = 10) => {
  let sql = `SELECT
       mi.MenuItemID,
       mi.Name           AS MenuItemName,
       mi.Unit,
       SUM(ol.Quantity)  AS TotalQuantity,
       SUM(ol.LineTotal) AS TotalRevenue
     FROM orderline ol
     INNER JOIN menuitem mi ON ol.MenuItemID = mi.MenuItemID
     INNER JOIN \`order\` o  ON ol.OrderID   = o.OrderID
     INNER JOIN invoice i   ON i.SessionID   = o.SessionID
     INNER JOIN payment p   ON p.InvoiceID   = i.InvoiceID
     WHERE i.RestaurantID = ?
       AND p.Status       = 1
       AND ol.Status     != 3`;
  const params = [restaurantId];
  if (startDate && endDate) {
    sql += ' AND DATE(i.InvoiceDate) BETWEEN ? AND ?';
    params.push(startDate, endDate);
  }
  const safeLimit = Math.max(1, parseInt(limit, 10) || 10);
  sql += ` GROUP BY mi.MenuItemID, mi.Name, mi.Unit
     ORDER BY TotalQuantity DESC, TotalRevenue DESC, mi.MenuItemID ASC
     LIMIT ${safeLimit}`;
  const [rows] = await pool.execute(sql, params);
  return rows;
};

/**
 * Doanh thu theo khu vực (Area).
 */
const getRevenueByArea = async (restaurantId = 1, startDate, endDate) => {
  let sql = `SELECT
       COALESCE(a.AreaID, 0) AS AreaID,
       COALESCE(a.Name, 'Chưa phân khu') AS AreaName,
       COUNT(DISTINCT i.InvoiceID) AS TotalInvoices,
       COALESCE(SUM(i.TotalAmount), 0) AS TotalRevenue
     FROM invoice i
     INNER JOIN payment p ON i.InvoiceID = p.InvoiceID
     LEFT JOIN session s  ON i.SessionID = s.SessionID
     LEFT JOIN \`table\` t ON s.TableID  = t.TableID
     LEFT JOIN area a     ON t.AreaID    = a.AreaID
     WHERE i.RestaurantID = ? AND p.Status = 1`;
  const params = [restaurantId];
  if (startDate && endDate) {
    sql += ' AND DATE(i.InvoiceDate) BETWEEN ? AND ?';
    params.push(startDate, endDate);
  }
  sql += ' GROUP BY a.AreaID, a.Name ORDER BY TotalRevenue DESC';
  const [rows] = await pool.execute(sql, params);
  return rows;
};

const getDashboardSummary = async (restaurantId = 1, startDate, endDate) => {
  let sql = `SELECT
       COALESCE(COUNT(DISTINCT i.InvoiceID), 0) AS totalInvoices,
       COALESCE(SUM(i.SubTotal), 0)             AS subTotal,
       COALESCE(SUM(i.VATAmount), 0)            AS vatAmount,
       COALESCE(SUM(i.ServiceFeeAmount), 0)     AS serviceFeeAmount,
       COALESCE(SUM(i.DiscountAmount), 0)       AS discountAmount,
       COALESCE(SUM(i.TotalAmount), 0)          AS totalRevenue,
       COALESCE(SUM(s.GuestCount), 0)           AS totalGuests
     FROM invoice i
     INNER JOIN payment p ON i.InvoiceID = p.InvoiceID
     LEFT JOIN session s  ON i.SessionID = s.SessionID
     WHERE i.RestaurantID = ? AND p.Status = 1`;
  const params = [restaurantId];
  if (startDate && endDate) {
    sql += ' AND DATE(i.InvoiceDate) BETWEEN ? AND ?';
    params.push(startDate, endDate);
  }
  const [rows] = await pool.execute(sql, params);
  const totalInvoices = Number(rows[0]?.totalInvoices || 0);
  const subTotal = parseFloat(rows[0]?.subTotal || 0);
  const vatAmount = parseFloat(rows[0]?.vatAmount || 0);
  const serviceFeeAmount = parseFloat(rows[0]?.serviceFeeAmount || 0);
  const discountAmount = parseFloat(rows[0]?.discountAmount || 0);
  const totalRevenue = parseFloat(rows[0]?.totalRevenue || 0);
  const totalGuests = Number(rows[0]?.totalGuests || 0);
  const avgOrderValue = totalInvoices > 0 ? Math.round(totalRevenue / totalInvoices) : 0;

  let pmSql = `SELECT
       p.PaymentMethod,
       COUNT(DISTINCT i.InvoiceID) AS count,
       COALESCE(SUM(i.TotalAmount), 0) AS revenue
     FROM invoice i
     INNER JOIN payment p ON i.InvoiceID = p.InvoiceID
     WHERE i.RestaurantID = ? AND p.Status = 1`;
  const pmParams = [restaurantId];
  if (startDate && endDate) {
    pmSql += ' AND DATE(i.InvoiceDate) BETWEEN ? AND ?';
    pmParams.push(startDate, endDate);
  }
  pmSql += ' GROUP BY p.PaymentMethod';
  const [pmRows] = await pool.execute(pmSql, pmParams);

  // Thống kê vận hành nhanh (nguyên liệu sắp hết, yêu cầu nhập kho chờ duyệt, chấm công chờ duyệt)
  const [[opStats]] = await pool.execute(
    `SELECT
       (SELECT COUNT(*) FROM ingredient WHERE IsActive = 1 AND (ActualStock - ReservedStock) <= MinStock) AS lowStockCount,
       (SELECT COUNT(*) FROM purchase_request WHERE Status = 'PENDING') AS pendingPurchaseRequests,
       (SELECT COUNT(*) FROM attendance WHERE Status IN ('PENDING', 'NEEDS_ADJUSTMENT')) AS pendingAttendances`
  );

  return {
    totalInvoices,
    subTotal,
    vatAmount,
    serviceFeeAmount,
    discountAmount,
    totalRevenue,
    totalGuests,
    avgOrderValue,
    lowStockCount: Number(opStats?.lowStockCount || 0),
    pendingPurchaseRequests: Number(opStats?.pendingPurchaseRequests || 0),
    pendingAttendances: Number(opStats?.pendingAttendances || 0),
    paymentBreakdown: pmRows.map((r) => ({
      method: r.PaymentMethod,
      count: Number(r.count || 0),
      revenue: parseFloat(r.revenue || 0),
    })),
  };
};

/**
 * Danh sách hóa đơn đã thanh toán trong khoảng thời gian.
 */
const getInvoicesByPeriod = async (restaurantId = 1, startDate, endDate) => {
  let sql = `SELECT
       i.InvoiceID,
       i.InvoiceNumber,
       i.InvoiceDate,
       DATE_FORMAT(i.InvoiceDate, '%Y-%m-%d') AS InvoiceDateStr,
       i.SessionID,
       i.SubTotal,
       i.VATAmount,
       i.ServiceFeeAmount,
       i.DiscountAmount,
       i.TotalAmount,
       p.PaymentID,
       p.PaymentMethod,
       p.Status AS PaymentStatus,
       p.PaidAt,
       p.TransactionNo,
       t.TableID,
       t.Name AS TableName,
       a.Name AS AreaName,
       rm.Name AS RoomName,
       COALESCE(s.GuestCount, 0) AS GuestCount,
       s.StartTime AS SessionStartTime,
       s.EndTime AS SessionEndTime,
       pr.Name AS PromotionName,
       (SELECT COUNT(*) FROM invoiceline il WHERE il.InvoiceID = i.InvoiceID) AS ItemCount
     FROM invoice i
     INNER JOIN payment p   ON i.InvoiceID   = p.InvoiceID
     LEFT JOIN session s    ON i.SessionID   = s.SessionID
     LEFT JOIN \`table\` t  ON s.TableID     = t.TableID
     LEFT JOIN area a       ON t.AreaID      = a.AreaID
     LEFT JOIN room rm      ON t.RoomID      = rm.RoomID
     LEFT JOIN promotion pr ON i.PromotionID = pr.PromotionID
     WHERE i.RestaurantID = ?
       AND p.Status = 1`;
  const params = [restaurantId];
  if (startDate && endDate) {
    sql += ' AND DATE(i.InvoiceDate) BETWEEN ? AND ?';
    params.push(startDate, endDate);
  }
  sql += ' ORDER BY i.InvoiceDate DESC, i.InvoiceID DESC';
  const [rows] = await pool.execute(sql, params);
  return rows;
};

module.exports = {
  getRevenueDaily,
  getRevenueByHourly,
  getTopSellingItems,
  getRevenueByArea,
  getDashboardSummary,
  getInvoicesByPeriod,
};
