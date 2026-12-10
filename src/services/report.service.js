'use strict';

const reportModel = require('../models/report.model');

const validateDateRange = (startDate, endDate) => {
  if (!startDate && !endDate) return;
  if ((startDate && !endDate) || (!startDate && endDate)) {
    const err = new Error('Vui lòng truyền cả startDate và endDate (định dạng YYYY-MM-DD).');
    err.statusCode = 400;
    throw err;
  }
  if (new Date(startDate) > new Date(endDate)) {
    const err = new Error('startDate không được lớn hơn endDate.');
    err.statusCode = 400;
    throw err;
  }
};

const getRevenueReport = async ({ startDate, endDate }, actorUser) => {
  validateDateRange(startDate, endDate);
  const restaurantId = actorUser.restaurantId || 1;
  const isSingleDay = Boolean(startDate && endDate && startDate === endDate);

  const [daily, topItems, summary, hourly, invoices, areas] = await Promise.all([
    reportModel.getRevenueDaily(restaurantId, startDate, endDate),
    reportModel.getTopSellingItems(restaurantId, startDate, endDate, 50),
    reportModel.getDashboardSummary(restaurantId, startDate, endDate),
    isSingleDay ? reportModel.getRevenueByHourly(restaurantId, startDate) : Promise.resolve([]),
    reportModel.getInvoicesByPeriod(restaurantId, startDate, endDate),
    reportModel.getRevenueByArea(restaurantId, startDate, endDate),
  ]);

  return {
    restaurantId,
    startDate,
    endDate,
    totalRevenue: summary.totalRevenue,
    subTotal: summary.subTotal,
    vatAmount: summary.vatAmount,
    serviceFeeAmount: summary.serviceFeeAmount,
    discountAmount: summary.discountAmount,
    totalInvoices: summary.totalInvoices,
    totalGuests: summary.totalGuests,
    avgOrderValue: summary.avgOrderValue,
    lowStockCount: summary.lowStockCount,
    pendingPurchaseRequests: summary.pendingPurchaseRequests,
    pendingAttendances: summary.pendingAttendances,
    paymentBreakdown: summary.paymentBreakdown,
    areas,
    daily,
    hourly,
    topItems,
    invoices,
  };
};

const getDashboardSummary = async ({ startDate, endDate }, actorUser) => {
  validateDateRange(startDate, endDate);
  return await reportModel.getDashboardSummary(actorUser.restaurantId || 1, startDate, endDate);
};

module.exports = { getRevenueReport, getDashboardSummary };
