'use strict';

const reportService = require('../services/report.service');

const getRevenueReport = async (req, res, next) => {
  try {
    const { startDate, endDate } = req.query;
    const data = await reportService.getRevenueReport({ startDate, endDate }, req.user);
    res.status(200).json({ success: true, data });
  } catch (err) { next(err); }
};

const getDashboardSummary = async (req, res, next) => {
  try {
    const { startDate, endDate } = req.query;
    const data = await reportService.getDashboardSummary({ startDate, endDate }, req.user);
    res.status(200).json({ success: true, data });
  } catch (err) { next(err); }
};

const getProfitLossReport = async (req, res, next) => {
  try {
    const data = await reportService.getProfitLossReport(req.query.month, req.user);
    res.status(200).json({ success: true, data });
  } catch (err) { next(err); }
};

module.exports = { getRevenueReport, getDashboardSummary, getProfitLossReport };
