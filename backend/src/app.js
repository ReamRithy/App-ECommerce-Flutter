import path from 'node:path';
import cors from 'cors';
import express from 'express';
import helmet from 'helmet';
import { env } from './config/env.js';
import { getDb } from './config/firebase.js';
import authRoutes from './routes/auth.routes.js';
import adminRoutes from './routes/admin.routes.js';
import catalogRoutes from './routes/catalog.routes.js';
import orderRoutes from './routes/order.routes.js';
import paymentRoutes from './routes/payment.routes.js';
import promoRoutes from './routes/promo.routes.js';

const LOCAL_DEV_ORIGIN_RE = /^https?:\/\/(localhost|127\.0\.0\.1)(:\d+)?$/i;

export function createApp({ dbProvider = getDb, imageDirectory = path.resolve(process.cwd(), 'public/images') } = {}) {
  const app = express();

  app.locals.getDb = dbProvider;
  app.locals.imageDirectory = imageDirectory;

  if (env.nodeEnv === 'production') {
    app.set('trust proxy', 1);
  }

  app.use(
    helmet({
      crossOriginResourcePolicy: { policy: 'cross-origin' },
      referrerPolicy: { policy: 'no-referrer' },
    }),
  );

  app.use(
    cors({
      origin(origin, callback) {
        // Mobile apps / curl / same-origin requests may omit Origin header
        if (!origin) return callback(null, true);
        if (env.allowedOrigins.includes(origin)) return callback(null, true);
        if (env.nodeEnv !== 'production' && LOCAL_DEV_ORIGIN_RE.test(origin)) {
          return callback(null, true);
        }
        return callback(new Error('Origin not allowed by CORS'));
      },
      credentials: true,
      methods: ['GET', 'POST', 'PUT', 'PATCH', 'DELETE', 'OPTIONS'],
      allowedHeaders: ['Content-Type', 'Authorization', 'X-CSRF-Token', 'X-Order-Access-Token', 'Idempotency-Key'],
    }),
  );

  app.use(express.json({ limit: '512kb' }));

  app.use(
    '/images',
    express.static(imageDirectory),
  );

  app.get('/api/health', (_req, res) => {
    res.status(200).json({ ok: true, db: 'firestore' });
  });

  app.use('/api/auth/customer', authRoutes);
  app.use('/api/admin', adminRoutes);
  app.use('/api', catalogRoutes);
  app.use('/api/promos', promoRoutes);
  app.use('/api/payments/bakong', paymentRoutes);
  app.use('/api/orders', orderRoutes);

  app.use((_req, res) => {
    res.status(404).json({ success: false, message: 'Endpoint not found' });
  });

  app.use((err, _req, res, _next) => {
    if (err.message === 'Origin not allowed by CORS') {
      return res.status(403).json({ success: false, message: 'Forbidden origin' });
    }
    const status = err.status || 500;
    if (status >= 500) console.error(err);
    const isProdServerErr = env.nodeEnv === 'production' && status >= 500;
    return res.status(status).json({
      success: false,
      message: isProdServerErr
        ? 'Internal server error'
        : err.message || 'Internal server error',
      ...(err.code && status < 500 ? { code: err.code } : {}),
    });
  });

  return app;
}
