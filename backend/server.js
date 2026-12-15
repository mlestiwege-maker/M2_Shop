// backend/server.js — M2 Shop API entry point.
// Exports `app` for tests; only listens when run directly (`node server.js`).
import 'dotenv/config';
import express from 'express';
import cors from 'cors';
import helmet from 'helmet';
import rateLimit from 'express-rate-limit';
import mongoose from 'mongoose';
import path from 'node:path';
import fs from 'node:fs';
import { fileURLToPath } from 'node:url';

import { connectDB, disconnectDB } from './config/database.js';
import { assertRequiredEnv } from './config/env.js';
import { uploadsDir } from './middleware/uploadMiddleware.js';

import authRoutes from './routes/authRoutes.js';
import productRoutes from './routes/products.js';
import reviewRoutes from './routes/reviews.js';
import userRoutes from './routes/userRoutes.js';
import categoryRoutes from './routes/categories.js';
import couponRoutes from './routes/coupons.js';
import paymentRoutes from './routes/payments.js';
import contactRoutes from './routes/contact.js';
import rfqRoutes from './routes/rfqs.js';
import supplierRoutes from './routes/suppliers.js';
import messageRoutes from './routes/messages.js';
import orderRoutes from './routes/orders.js';
import notificationRoutes from './routes/notifications.js';
import settingsRoutes from './routes/settings.js';
import adminRoutes from './routes/admin.js';
import storeRoutes from './routes/stores.js';
import sellerRoutes from './routes/seller.js';
import deliveryRoutes from './routes/deliveries.js';
import supportRoutes from './routes/support.js';

export const app = express();
app.disable('x-powered-by');

// Stripe webhook needs the raw body for signature verification — mount first.
app.use('/api/payments/webhook', express.raw({ type: 'application/json' }));

app.use(helmet());
app.use(cors({
  origin: (process.env.CORS_ORIGIN || 'http://localhost:3000,http://localhost:8080')
    .split(',').map((o) => o.trim()).filter(Boolean),
  credentials: true,
}));
app.use(rateLimit({
  windowMs: 15 * 60 * 1000,
  max: 600, // generous for normal browsing; credential endpoints are limited separately
  standardHeaders: true,
  legacyHeaders: false,
  message: { error: 'Too many requests. Please try again later.' },
}));

app.use(express.json({ limit: '1mb' }));
app.use(express.urlencoded({ limit: '1mb', extended: true }));

// Malformed JSON bodies get a clean 400 instead of a stack trace.
app.use((err, _req, res, next) => {
  if (err instanceof SyntaxError && err.status === 400 && 'body' in err) {
    return res.status(400).json({ error: 'Invalid JSON in request body' });
  }
  return next(err);
});

app.use('/uploads', express.static(uploadsDir));

app.get('/', (_req, res) => res.json({ name: 'M2 Shop API', version: '1.0.0' }));
app.get('/health', (_req, res) => res.json({
  status: 'ok',
  database: mongoose.connection.readyState === 1 ? 'connected' : 'disconnected',
  uptimeSeconds: Math.round(process.uptime()),
}));

app.use('/api/auth', authRoutes);
app.use('/api/products', productRoutes);
app.use('/api/products/:productId/reviews', reviewRoutes);
app.use('/api/user', userRoutes);
app.use('/api/categories', categoryRoutes);
app.use('/api/coupons', couponRoutes);
app.use('/api/payments', paymentRoutes);
app.use('/api/contact', contactRoutes);
app.use('/api/rfqs', rfqRoutes);
app.use('/api/suppliers', supplierRoutes);
app.use('/api/messages', messageRoutes);
app.use('/api/orders', orderRoutes);
app.use('/api/notifications', notificationRoutes);
app.use('/api/settings', settingsRoutes);
app.use('/api/admin', adminRoutes);
app.use('/api/stores', storeRoutes);
app.use('/api/seller', sellerRoutes);
app.use('/api/deliveries', deliveryRoutes);
app.use('/api/support', supportRoutes);

// Seller/Admin web dashboard (built by web-dashboard/, served at /dashboard)
const dashboardDist = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..', 'web-dashboard', 'dist');
const dashboardIndex = path.join(dashboardDist, 'index.html');
app.use('/dashboard', express.static(dashboardDist));
app.get('/dashboard/{*splat}', (_req, res) => {
  if (fs.existsSync(dashboardIndex)) return res.sendFile(dashboardIndex);
  return res.status(404).json({ error: 'Dashboard not built yet. Run: cd web-dashboard && npm install && npm run build' });
});

app.use((_req, res) => res.status(404).json({ error: 'Route not found' }));

// eslint-disable-next-line no-unused-vars
app.use((err, _req, res, _next) => {
  let status = err.status || 500;
  let message = err.message || 'Internal server error';
  if (err.code === 'LIMIT_FILE_SIZE') { status = 400; message = 'Uploaded file is too large (max 5 MB)'; }
  if (err.name === 'MulterError') { status = 400; message = err.message; }
  if (err.name === 'ValidationError') { status = 400; message = Object.values(err.errors)[0]?.message || message; }
  if (err.code === 11000) { status = 409; message = 'A record with that value already exists'; }
  if (status >= 500) {
    console.error('Global error:', err);
    if (process.env.NODE_ENV === 'production') message = 'Internal server error';
  }
  res.status(status).json({ error: message });
});

export async function startServer() {
  assertRequiredEnv();
  await connectDB();

  const PORT = Number(process.env.PORT || 5000);
  const HOST = process.env.HOST || '0.0.0.0';
  const server = app.listen(PORT, HOST, () => {
    console.log(`🚀 Server running at: http://${HOST}:${PORT}`);
    console.log(`📁 Serving images from: ${uploadsDir}`);
    console.log(`🔐 Environment: ${process.env.NODE_ENV || 'development'}`);
  });

  let shuttingDown = false;
  const shutdown = async (signal) => {
    if (shuttingDown) return;
    shuttingDown = true;
    console.log(`${signal} received: shutting down gracefully…`);
    const force = setTimeout(() => process.exit(1), 10000);
    force.unref();
    server.close(async () => {
      await disconnectDB();
      clearTimeout(force);
      process.exit(0);
    });
  };
  process.on('SIGTERM', () => shutdown('SIGTERM'));
  process.on('SIGINT', () => shutdown('SIGINT'));

  return server;
}

const isMain = process.argv[1] && fileURLToPath(import.meta.url) === process.argv[1];
if (isMain) {
  startServer().catch((err) => {
    console.error('❌ Failed to start server:', err.message);
    process.exit(1);
  });
}
