'use strict';

const sessionService = require('../services/session.service');

/**
 * POST /api/sessions/qr-scan
 * Body: { qrCode, branchId }
 */
const qrScan = async (req, res, next) => {
  try {
    const { qrCode, branchId } = req.body;
    const data = await sessionService.processQRScan(qrCode, branchId);
    const statusCode = data.isNew ? 201 : 200;
    const message    = data.isNew
      ? 'Tạo phiên bàn mới thành công. Đang chờ nhân viên mở bàn.'
      : 'Bàn đã có phiên đang mở.';
    res.status(statusCode).json({ success: true, message, data });
  } catch (err) { next(err); }
};

/**
 * POST /api/sessions/join
 * Body: { sessionCode, guestName, branchId, guestCount, sessionId }
 */
const joinSession = async (req, res, next) => {
  try {
    const { sessionCode, guestName, branchId, guestCount, sessionId } = req.body;
    const data = await sessionService.joinSession(sessionCode, guestName, branchId, guestCount, sessionId);
    res.status(200).json({ success: true, message: 'Tham gia phiên thành công.', data });
  } catch (err) { next(err); }
};

/**
 * PUT /api/sessions/:sessionId/status
 * Body: { status: number }
 */
const updateSessionStatus = async (req, res, next) => {
  try {
    const { sessionId } = req.params;
    const { status } = req.body;
    const data = await sessionService.updateSessionStatus(sessionId, status, req.user);
    res.status(200).json({ success: true, message: data.message, data });
  } catch (err) { next(err); }
};

/**
 * POST /api/sessions/open
 * Body: { tableId, guestCount, note }
 */
const manualOpenSession = async (req, res, next) => {
  try {
    const { tableId, guestCount } = req.body;
    const data = await sessionService.manualOpenSession(tableId, guestCount, req.user);
    res.status(201).json({ success: true, message: 'Mở bàn thành công.', data });
  } catch (err) { next(err); }
};

/**
 * GET /api/sessions/:sessionId
 */
const getSessionById = async (req, res, next) => {
  try {
    const { sessionId } = req.params;
    const { participantId } = req.query;
    const session = await sessionService.getSessionById(sessionId, participantId);
    if (!session) {
      return res.status(404).json({ success: false, message: 'Phiên không tồn tại.' });
    }
    res.status(200).json({ success: true, data: session });
  } catch (err) { next(err); }
};

/**
 * POST /api/sessions/call-staff
 * Body: { sessionToken, reason? }
 */
const requestStaffSupport = async (req, res, next) => {
  try {
    const { sessionToken, reason } = req.body;
    const data = await sessionService.requestStaffSupport({ sessionToken, reason });
    res.status(200).json({ success: true, message: data.message, data });
  } catch (err) { next(err); }
};

/**
 * DELETE /api/sessions/:sessionId/call-staff
 */
const resolveStaffSupport = async (req, res, next) => {
  try {
    const { sessionId } = req.params;
    const data = await sessionService.resolveStaffSupport(sessionId, req.user);
    res.status(200).json({ success: true, message: data.message, data });
  } catch (err) { next(err); }
};

const transferTable = async (req, res, next) => {
  try {
    const data = await sessionService.transferTable(req.params.sessionId, req.body, req.user);
    res.status(200).json({ success: true, message: `Đã chuyển sang ${data.toTableName} thành công.`, data });
  } catch (err) { next(err); }
};

const mergeTables = async (req, res, next) => {
  try {
    const data = await sessionService.mergeTables(req.body, req.user);
    res.status(200).json({ success: true, message: 'Gộp bàn thành công.', data });
  } catch (err) { next(err); }
};

const splitTable = async (req, res, next) => {
  try {
    const data = await sessionService.splitTable(req.params.sessionId, req.body, req.user);
    res.status(200).json({ success: true, message: `Đã tách món sang ${data.toTableName} thành công.`, data });
  } catch (err) { next(err); }
};

module.exports = {
  qrScan,
  joinSession,
  updateSessionStatus,
  manualOpenSession,
  getSessionById,
  requestStaffSupport,
  resolveStaffSupport,
  transferTable,
  mergeTables,
  splitTable,
};
