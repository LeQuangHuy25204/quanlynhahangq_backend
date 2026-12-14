'use strict';

const path    = require('path');
const fs      = require('fs');
const express = require('express');
const cors    = require('cors');
const helmet  = require('helmet');
const morgan  = require('morgan');

// ── Routes ────────────────────────────────────────────────────
const authRoutes    = require('./routes/auth.routes');
const menuRoutes    = require('./routes/menu.routes');
const sessionRoutes = require('./routes/session.routes');
const orderRoutes   = require('./routes/order.routes');
const staffRoutes    = require('./routes/staff.routes');
const paymentRoutes  = require('./routes/payment.routes');
const tableRoutes    = require('./routes/table.routes');
const promotionRoutes = require('./routes/promotion.routes');
const reportRoutes      = require('./routes/report.routes');
const restaurantRoutes  = require('./routes/restaurant.routes');
const optionRoutes      = require('./routes/option.routes');
const attendanceRoutes  = require('./routes/attendance.routes');
const inventoryRoutes   = require('./routes/inventory.routes');
const assetRoutes       = require('./routes/asset.routes');
const activityLogRoutes  = require('./routes/activityLog.routes');
const notificationRoutes = require('./routes/notification.routes');
const payrollRoutes      = require('./routes/payroll.routes');
const { requestContextMiddleware } = require('./utils/requestContext');
const app = express();

// ── Global Middlewares ────────────────────────────────────────
app.set('trust proxy', 1);
app.use(requestContextMiddleware);
app.use(helmet({
  contentSecurityPolicy: false,
  crossOriginResourcePolicy: false,
}));
const allowedOrigins = (process.env.ALLOWED_ORIGINS || '')
  .split(',')
  .map((o) => o.trim())
  .filter(Boolean);

app.use(cors({
  origin: (origin, callback) => {
    if (!origin || allowedOrigins.length === 0 || allowedOrigins.includes(origin)) {
      return callback(null, true);
    }
    return callback(Object.assign(new Error('CORS origin not allowed'), { statusCode: 403 }));
  },
  credentials: true,
}));
app.use(express.json({ limit: '5mb' }));
app.use(express.urlencoded({ extended: true, limit: '5mb' }));
if (process.env.NODE_ENV !== 'test') {
  app.use(morgan('dev'));
}

// ── Health Check ─────────────────────────────────────────────
app.get('/health', (_req, res) => {
  res.status(200).json({ status: 'OK', timestamp: new Date().toISOString() });
});

// ── API Routes ────────────────────────────────────────────────
app.use('/api/auth',     authRoutes);
app.use('/api/menu',     menuRoutes);
app.use('/api/sessions', sessionRoutes);
app.use('/api/orders',   orderRoutes);
app.use('/api/staff',    staffRoutes);
app.use('/api/payments', paymentRoutes);
app.use('/api/tables',   tableRoutes);
app.use('/api/promotions', promotionRoutes);
app.use('/api/reports',       reportRoutes);
app.use('/api/restaurant',    restaurantRoutes);
app.use('/api/options',       optionRoutes);
app.use('/api/attendance',    attendanceRoutes);
app.use('/api/inventory',     inventoryRoutes);
app.use('/api/assets',        assetRoutes);
app.use('/api/activity-logs', activityLogRoutes);
app.use('/api/notifications', notificationRoutes);
app.use('/api/payroll',       payrollRoutes);

// ── Serve Frontend Static SPA (Production / Cloud) ────────────
const publicDir = path.join(__dirname, '../public');
const indexHtml = path.join(publicDir, 'index.html');
if (fs.existsSync(publicDir)) {
  app.use(express.static(publicDir, {
    index: false,
    setHeaders: (res, filePath) => {
      if (filePath.endsWith('.html')) {
        res.setHeader('Cache-Control', 'no-store, no-cache, must-revalidate');
      }
    },
  }));
  app.get(/^(?!\/api|\/health|\/socket\.io).*/, (_req, res, next) => {
    if (fs.existsSync(indexHtml)) {
      res.setHeader('Cache-Control', 'no-store, no-cache, must-revalidate');
      return res.sendFile(indexHtml);
    }
    return next();
  });
}

// ── 404 Handler ───────────────────────────────────────────────
app.use((req, res) => {
  res.status(404).json({
    success: false,
    message: `Route không tồn tại: [${req.method}] ${req.originalUrl}`,
  });
});

// ── Centralized Error Handler ─────────────────────────────────
// eslint-disable-next-line no-unused-vars
app.use((err, _req, res, _next) => {
  const statusCode = err.statusCode || 500;
  console.error('[ERROR]', err.stack || err.message);
  const isProdInternalError = process.env.NODE_ENV === 'production' && statusCode >= 500 && !err.statusCode;
  res.status(statusCode).json({
    success: false,
    message: isProdInternalError ? 'Lỗi hệ thống nội bộ, vui lòng thử lại sau.' : (err.message || 'Lỗi server nội bộ.'),
    ...(process.env.NODE_ENV === 'development' && { stack: err.stack }),
  });
});

module.exports = app;
