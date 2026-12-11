import crypto from 'node:crypto';
import bcrypt from 'bcryptjs';
import jwt from 'jsonwebtoken';
import { env } from '../config/env.js';
import { ADMIN_LOGIN_COOLDOWN_MS as LOCKOUT_MS } from '../config/admin-auth.js';
import {
  ADMIN_COOKIE_NAME,
  ADMIN_CSRF_COOKIE,
  adminSessionCache,
} from '../middleware/auth.middleware.js';
import { catalogCache } from '../utils/cache.js';
import { loadAllCategories, loadAllDishes } from './catalog.controller.js';
import { orderError } from '../utils/order-access.js';

const VALID_ORDER_STATUSES = [
  'pending',
  'preparing',
  'delivering',
  'completed',
  'cancelled',
];

const VALID_ROLES = ['super_admin', 'manager', 'staff'];
const VALID_USER_STATUSES = ['active', 'invited', 'suspended'];
const MAX_FAILED_LOGINS = 5;

function sanitizeAdminUser(id, data) {
  return {
    id,
    name: data.name || 'Admin',
    email: data.email || '',
    role: data.role || 'staff',
    phone: data.phone || '',
    avatar: data.avatar || '',
    lastActiveAt: data.lastActiveAt || new Date().toISOString(),
    status: data.status || 'active',
  };
}

function isStrongPassword(password) {
  if (typeof password !== 'string' || password.length < 10 || password.length > 128) {
    return false;
  }
  return /[A-Z]/.test(password) && /[a-z]/.test(password) && /\d/.test(password);
}

function isValidImageUrl(rawUrl) {
  const val = String(rawUrl || '').trim();
  if (!val || val.length > 500) return false;
  if (val.startsWith('/images/')) return !val.includes('..');
  try {
    const parsed = new URL(val);
    return parsed.protocol === 'https:';
  } catch {
    return false;
  }
}

function normalizeImageList(rawImages, fallbackSingle) {
  const candidates =
    Array.isArray(rawImages) && rawImages.length > 0
      ? rawImages
      : fallbackSingle
        ? [fallbackSingle]
        : [];
  const valid = candidates
    .map((u) => String(u || '').trim())
    .filter((u) => isValidImageUrl(u))
    .slice(0, 5);
  return valid;
}

function setAdminCookies(res, token, csrfToken, ttlMs) {
  const isProd = env.nodeEnv === 'production';
  const sameSite = isProd ? 'strict' : 'lax';

  res.cookie(ADMIN_COOKIE_NAME, token, {
    httpOnly: true,
    secure: isProd,
    sameSite,
    path: '/api/admin',
    maxAge: ttlMs,
  });

  res.cookie(ADMIN_CSRF_COOKIE, csrfToken, {
    httpOnly: false,
    secure: isProd,
    sameSite,
    path: '/',
    maxAge: ttlMs,
  });
}

function clearAdminCookies(res) {
  const isProd = env.nodeEnv === 'production';
  const sameSite = isProd ? 'strict' : 'lax';

  res.clearCookie(ADMIN_COOKIE_NAME, {
    httpOnly: true,
    secure: isProd,
    sameSite,
    path: '/api/admin',
  });

  res.clearCookie(ADMIN_CSRF_COOKIE, {
    httpOnly: false,
    secure: isProd,
    sameSite,
    path: '/',
  });
}

async function writeAuditLog(db, req, action, targetId, details = {}) {
  try {
    const id = `aud_${crypto.randomBytes(6).toString('hex')}`;
    await db.collection('admin_audit_logs').doc(id).set({
      id,
      actorId: req.user?.id || 'system',
      actorEmail: req.user?.email || 'system',
      actorRole: req.user?.role || 'system',
      action,
      targetId: String(targetId || ''),
      details,
      ip: req.ip || 'unknown',
      createdAt: new Date().toISOString(),
    });
  } catch (err) {
    console.error('Failed to write audit log:', err);
  }
}

// ============================================================================
// 1. REAL ADMIN AUTHENTICATION (HttpOnly Cookie + CSRF + Lockout + Revocation)
// ============================================================================

export async function adminLogin(req, res, next) {
  try {
    const db = req.app.locals.getDb();
    const email = String(req.body?.email || '').trim().toLowerCase().slice(0, 120);
    const password = String(req.body?.password || '');
    const rememberMe = Boolean(req.body?.rememberMe);

    if (!email || !password) {
      return res.status(400).json({
        success: false,
        message: 'សូមបញ្ចូលអ៊ីមែល និងពាក្យសម្ងាត់ (Email and password required)',
      });
    }

    const snap = await db
      .collection('admin_users')
      .where('email', '==', email)
      .limit(1)
      .get();

    if (snap.empty) {
      return res.status(401).json({
        success: false,
        message: 'អ៊ីមែល ឬពាក្យសម្ងាត់មិនត្រឹមត្រូវទេ (Invalid credentials)',
      });
    }

    const doc = snap.docs[0];
    const data = doc.data();

    if (data.status === 'suspended') {
      return res.status(403).json({
        success: false,
        message: 'គណនីនេះត្រូវបានផ្អាកបណ្តោះអាសន្ន (Account suspended)',
      });
    }

    // Account lockout check
    let lockedUntilMs = data.lockedUntil ? Date.parse(data.lockedUntil) : 0;
    // Shorten locks persisted under the previous 15-minute policy as well.
    if (lockedUntilMs > Date.now() + LOCKOUT_MS) {
      lockedUntilMs = Date.now() + LOCKOUT_MS;
      await doc.ref.update({ lockedUntil: new Date(lockedUntilMs).toISOString() });
    }
    if (lockedUntilMs && Date.now() < lockedUntilMs) {
      const waitSeconds = Math.max(1, Math.ceil((lockedUntilMs - Date.now()) / 1000));
      res.setHeader('Retry-After', String(waitSeconds));
      return res.status(429).json({
        success: false,
        retryAfterSeconds: waitSeconds,
        message: `គណនីត្រូវបានផ្អាកបណ្តោះអាសន្នដោយសារវាយខុសច្រើនដង សូមរង់ចាំ ${waitSeconds} វិនាទី`,
      });
    }

    const ok = await bcrypt.compare(password, String(data.passwordHash || ''));
    if (!ok) {
      const nextAttempts = (Number(data.failedLoginAttempts) || 0) + 1;
      const shouldLock = nextAttempts >= MAX_FAILED_LOGINS;
      await db.collection('admin_users').doc(doc.id).set(
        {
          failedLoginAttempts: shouldLock ? 0 : nextAttempts,
          lockedUntil: shouldLock
            ? new Date(Date.now() + LOCKOUT_MS).toISOString()
            : null,
        },
        { merge: true },
      );

      return res.status(401).json({
        success: false,
        ...(shouldLock ? { retryAfterSeconds: LOCKOUT_MS / 1000 } : {}),
        message: shouldLock
          ? 'ព្យាយាមខុស ៥ ដងជាប់គ្នា! គណនីត្រូវបានចាក់សោ ៣០ វិនាទី។'
          : 'អ៊ីមែល ឬពាក្យសម្ងាត់មិនត្រឹមត្រូវទេ (Invalid credentials)',
      });
    }

    const nowIso = new Date().toISOString();
    const tokenVersion = Number(data.tokenVersion) || 1;
    const nextStatus =
      data.status === 'invited' ? 'active' : data.status || 'active';

    await db.collection('admin_users').doc(doc.id).set(
      {
        lastActiveAt: nowIso,
        status: nextStatus,
        failedLoginAttempts: 0,
        lockedUntil: null,
        tokenVersion,
      },
      { merge: true },
    );

    const user = sanitizeAdminUser(doc.id, {
      ...data,
      lastActiveAt: nowIso,
      status: nextStatus,
    });

    const ttlSec = rememberMe ? 24 * 60 * 60 : 8 * 60 * 60;
    const ttlMs = ttlSec * 1000;
    const token = jwt.sign(
      {
        id: user.id,
        email: user.email,
        role: user.role,
        isAdmin: true,
        tv: tokenVersion,
      },
      env.adminJwtSecret,
      { expiresIn: ttlSec },
    );
    const csrfToken = crypto.randomBytes(24).toString('hex');

    adminSessionCache.invalidate(`admin:${user.id}`);
    setAdminCookies(res, token, csrfToken, ttlMs);

    await writeAuditLog(
      db,
      { ...req, user: { id: user.id, email: user.email, role: user.role } },
      'auth.login',
      user.id,
      { rememberMe },
    );

    return res.status(200).json({
      data: {
        expiresAt: Date.now() + ttlMs,
        csrfToken,
        user,
      },
    });
  } catch (err) {
    return next(err);
  }
}

export async function adminLogout(req, res, next) {
  try {
    const db = req.app.locals.getDb();
    const userId = req.user?.id;
    if (userId) {
      const ref = db.collection('admin_users').doc(String(userId));
      const snap = await ref.get();
      if (snap.exists) {
        const nextVersion = (Number(snap.data().tokenVersion) || 1) + 1;
        await ref.set({ tokenVersion: nextVersion }, { merge: true });
      }
      adminSessionCache.invalidate(`admin:${userId}`);
      await writeAuditLog(db, req, 'auth.logout', userId);
    }
    clearAdminCookies(res);
    return res.status(200).json({ success: true });
  } catch (err) {
    return next(err);
  }
}

export async function getAdminMe(req, res, next) {
  try {
    const db = req.app.locals.getDb();
    const userId = req.user?.id;
    const doc = await db.collection('admin_users').doc(String(userId)).get();
    if (!doc.exists) {
      return res.status(404).json({
        success: false,
        message: 'Admin user not found',
      });
    }
    const data = doc.data();
    if (data.status === 'suspended') {
      return res.status(403).json({
        success: false,
        message: 'Account suspended',
      });
    }
    return res.status(200).json({ data: sanitizeAdminUser(doc.id, data) });
  } catch (err) {
    return next(err);
  }
}

/**
 * Non-throwing session probe for SPA boot so unauthenticated visits to /login
 * do not emit 401 console errors in browser DevTools.
 */
export async function getAdminSession(req, res, next) {
  try {
    const db = req.app.locals.getDb();
    const cookies = (await import('../middleware/auth.middleware.js')).parseCookies(
      req.headers.cookie || '',
    );
    const token = cookies[ADMIN_COOKIE_NAME] || '';
    if (!token) {
      return res.status(200).json({ data: { authenticated: false, user: null } });
    }

    let decoded;
    try {
      decoded = jwt.verify(token, env.adminJwtSecret);
    } catch {
      return res.status(200).json({ data: { authenticated: false, user: null } });
    }

    if (!decoded?.id || decoded?.isAdmin !== true) {
      return res.status(200).json({ data: { authenticated: false, user: null } });
    }

    const doc = await db.collection('admin_users').doc(String(decoded.id)).get();
    if (!doc.exists) {
      return res.status(200).json({ data: { authenticated: false, user: null } });
    }
    const data = doc.data();
    const currentVersion = Number(data.tokenVersion) || 1;
    if (data.status === 'suspended' || Number(decoded.tv) !== currentVersion) {
      return res.status(200).json({ data: { authenticated: false, user: null } });
    }

    return res.status(200).json({
      data: { authenticated: true, user: sanitizeAdminUser(doc.id, data) },
    });
  } catch (err) {
    return next(err);
  }
}

// ============================================================================
// 2. REAL DASHBOARD ANALYTICS
// ============================================================================

export async function getAdminAnalytics(req, res, next) {
  try {
    const db = req.app.locals.getDb();
    const [ordersSnap, dishes, categories] = await Promise.all([
      db.collection('orders').get(),
      loadAllDishes(db),
      loadAllCategories(db),
    ]);

    const orders = ordersSnap.docs.map((d) => ({ id: d.id, ...d.data() }));
    const nonCancelled = orders.filter((o) => o.status !== 'cancelled');
    const paidOrders = nonCancelled.filter((o) => o.isPaid === true);

    const totalRevenue = Number(
      paidOrders.reduce((sum, o) => sum + (Number(o.total) || 0), 0).toFixed(2),
    );
    const totalOrderValue = Number(
      nonCancelled.reduce((sum, o) => sum + (Number(o.total) || 0), 0).toFixed(2),
    );
    const totalOrders = orders.length;
    const activeOrdersCount = orders.filter((o) =>
      ['pending', 'preparing', 'delivering'].includes(o.status),
    ).length;

    const khqrCount = orders.filter(
      (o) =>
        o.paymentMethod === 'khqr' ||
        o.paymentMethod === 'bakong_khqr' ||
        Boolean(o.khqr_md5),
    ).length;
    const khqrShare =
      totalOrders > 0 ? Math.round((khqrCount / totalOrders) * 100) : 0;

    const now = new Date();
    const dayFormatter = new Intl.DateTimeFormat('en-US', { weekday: 'short' });
    const series7d = [];
    for (let offset = 6; offset >= 0; offset -= 1) {
      const target = new Date(now);
      target.setHours(0, 0, 0, 0);
      target.setDate(target.getDate() - offset);
      const nextDay = new Date(target);
      nextDay.setDate(nextDay.getDate() + 1);

      const dayOrders = nonCancelled.filter((o) => {
        const ts = Date.parse(o.createdAt || '');
        return !Number.isNaN(ts) && ts >= target.getTime() && ts < nextDay.getTime();
      });

      series7d.push({
        label: dayFormatter.format(target),
        revenue: Number(
          dayOrders.filter((o) => o.isPaid === true).reduce((s, o) => s + (Number(o.total) || 0), 0).toFixed(2),
        ),
        orders: dayOrders.length,
      });
    }

    const series30d = [];
    for (let w = 3; w >= 0; w -= 1) {
      const end = new Date(now);
      end.setHours(23, 59, 59, 999);
      end.setDate(end.getDate() - w * 7);
      const start = new Date(end);
      start.setDate(start.getDate() - 7);

      const weekOrders = nonCancelled.filter((o) => {
        const ts = Date.parse(o.createdAt || '');
        return !Number.isNaN(ts) && ts > start.getTime() && ts <= end.getTime();
      });

      series30d.push({
        label: `W${4 - w}`,
        revenue: Number(
          weekOrders.filter((o) => o.isPaid === true).reduce((s, o) => s + (Number(o.total) || 0), 0).toFixed(2),
        ),
        orders: weekOrders.length,
      });
    }

    const catCountMap = new Map();
    for (const d of dishes) {
      catCountMap.set(d.category_id, (catCountMap.get(d.category_id) || 0) + 1);
    }
    const categoryMix = categories.map((c) => ({
      id: c.id,
      name_km: c.name_km,
      name_en: c.name_en,
      products_count: catCountMap.get(c.id) ?? c.products_count ?? 0,
    }));

    return res.status(200).json({
      data: {
        totalRevenue,
        totalOrderValue,
        totalOrders,
        activeOrdersCount,
        dishesCount: dishes.length,
        categoriesCount: categories.length,
        khqrShare,
        series7d,
        series30d,
        categoryMix,
      },
    });
  } catch (err) {
    return next(err);
  }
}

// ============================================================================
// 3. REAL ORDERS MANAGEMENT
// ============================================================================

function normalizeOrder(doc) {
  const data = doc.data ? doc.data() : doc;
  const id = doc.id || data.orderId;
  return {
    id,
    orderId: data.orderId || id,
    customerName: data.customerName || 'អតិថិជន',
    customerPhone: data.phone || data.customerPhone || '',
    orderType: data.orderType === 'pickup' ? 'pickup' : 'delivery',
    address: data.address || '',
    items: Array.isArray(data.items) ? data.items : [],
    subtotal: Number(data.subtotal) || 0,
    discount: Number(data.discount) || 0,
    deliveryFee: Number(data.deliveryFee) || 0,
    total: Number(data.total) || 0,
    promoCode: data.promoCode || null,
    paymentMethod: data.paymentMethod === 'cash' ? 'cash' : 'bakong_khqr',
    isPaid: Boolean(data.isPaid),
    status: VALID_ORDER_STATUSES.includes(data.status) ? data.status : 'pending',
    createdAt: data.createdAt || new Date().toISOString(),
  };
}

export async function listAdminOrders(req, res, next) {
  try {
    const db = req.app.locals.getDb();
    const snap = await db.collection('orders').get();
    const orders = snap.docs
      .map((doc) => normalizeOrder(doc))
      .sort((a, b) =>
        String(b.createdAt || '').localeCompare(String(a.createdAt || '')),
      );
    return res.status(200).json({ data: orders });
  } catch (err) {
    return next(err);
  }
}

export async function updateAdminOrderStatus(req, res, next) {
  try {
    const db = req.app.locals.getDb();
    const id = String(req.params.id || '').trim().slice(0, 64);
    const nextStatus = String(req.body?.status || '').trim().toLowerCase();

    if (!VALID_ORDER_STATUSES.includes(nextStatus)) {
      return res.status(400).json({
        success: false,
        message: `Invalid status. Allowed: ${VALID_ORDER_STATUSES.join(', ')}`,
      });
    }

    const ref = db.collection('orders').doc(id);
    const prevStatus = await db.runTransaction(async (transaction) => {
      const snap = await transaction.get(ref);
      if (!snap.exists) throw orderError(404, 'Order not found');
      const order = snap.data();
      if (order.status === 'cancelled' && nextStatus !== 'cancelled') throw orderError(409, 'A cancelled order cannot be reopened');
      if (order.status === 'completed' && nextStatus !== 'completed') throw orderError(409, 'A completed order cannot be reopened or restocked');
      const restoreStock = nextStatus === 'cancelled' && order.stockReserved === true;
      const items = restoreStock ? order.items || [] : [];
      const dishRefs = items.map((item) => db.collection('dishes').doc(item.dishId));
      const dishes = await Promise.all(dishRefs.map((dishRef) => transaction.get(dishRef)));
      if (restoreStock) {
        dishRefs.forEach((dishRef, index) => {
          if (dishes[index].exists) transaction.update(dishRef, { stock: (Number(dishes[index].data().stock) || 0) + items[index].quantity });
        });
      }
      transaction.update(ref, { status: nextStatus, updatedAt: new Date().toISOString(), ...(restoreStock ? { stockReserved: false } : {}) });
      return order.status;
    });
    catalogCache.invalidate('dishes');
    const updatedSnap = await ref.get();

    await writeAuditLog(db, req, 'order.status', id, {
      from: prevStatus,
      to: nextStatus,
    });

    return res.status(200).json({ data: normalizeOrder(updatedSnap) });
  } catch (err) {
    return next(err);
  }
}

export async function updateAdminOrderPayment(req, res, next) {
  try {
    const db = req.app.locals.getDb();
    const id = String(req.params.id || '').trim().slice(0, 64);
    const isPaid = Boolean(req.body?.isPaid);

    const ref = db.collection('orders').doc(id);
    const snap = await ref.get();
    if (!snap.exists) {
      return res.status(404).json({
        success: false,
        message: 'រកមិនឃើញការកុម្ម៉ង់នេះទេ',
      });
    }

    const nowIso = new Date().toISOString();
    await ref.set(
      {
        isPaid,
        payment_status: isPaid ? 'paid' : 'unpaid',
        paid_at: isPaid ? nowIso : null,
        updatedAt: nowIso,
      },
      { merge: true },
    );
    const updatedSnap = await ref.get();

    await writeAuditLog(db, req, 'order.payment', id, { isPaid });

    return res.status(200).json({ data: normalizeOrder(updatedSnap) });
  } catch (err) {
    return next(err);
  }
}

// ============================================================================
// 4. REAL DISHES & CATEGORIES CRUD (Strict validation + URL check + cache)
// ============================================================================

export async function createAdminDish(req, res, next) {
  try {
    const db = req.app.locals.getDb();
    const body = req.body || {};
    const nameKm = String(body.name_km || '').trim().slice(0, 120);
    const nameEn = String(body.name_en || '').trim().slice(0, 120);
    const price = Number(body.price);
    const stock = Math.round(Number(body.stock) || 0);
    const categoryId = String(body.category_id || '').trim().slice(0, 64);

    if (!nameKm || !nameEn || !Number.isFinite(price) || price <= 0 || price > 10000) {
      return res.status(400).json({
        success: false,
        message: 'Khmer name, English name, and valid price ($0.01–$10,000) are required',
      });
    }
    if (stock < 0 || stock > 100000) {
      return res.status(400).json({
        success: false,
        message: 'Stock must be between 0 and 100,000',
      });
    }

    const categories = await loadAllCategories(db);
    if (!categories.some((c) => c.id === categoryId)) {
      return res.status(400).json({
        success: false,
        message: 'Invalid category_id',
      });
    }

    const images = normalizeImageList(body.images, body.image);
    if (images.length === 0) {
      return res.status(400).json({
        success: false,
        message: 'At least one valid https:// or /images/ URL is required',
      });
    }

    const id = `py_dish_${crypto.randomBytes(5).toString('hex')}`;
    const dishDoc = {
      id,
      name: nameKm,
      name_km: nameKm,
      name_en: nameEn,
      description: String(body.desc_km || '').trim().slice(0, 500),
      desc_km: String(body.desc_km || '').trim().slice(0, 500),
      desc_en: String(body.desc_en || '').trim().slice(0, 500),
      price: Number(price.toFixed(2)),
      stock,
      images,
      category_id: categoryId,
      featured: Boolean(body.featured),
      rating: 5.0,
      review_count: 0,
      createdAt: new Date().toISOString(),
    };

    await db.collection('dishes').doc(id).set(dishDoc);
    catalogCache.invalidate('dishes');
    await writeAuditLog(db, req, 'dish.create', id, { nameEn, price: dishDoc.price });

    return res.status(201).json({ data: dishDoc });
  } catch (err) {
    return next(err);
  }
}

export async function updateAdminDish(req, res, next) {
  try {
    const db = req.app.locals.getDb();
    const id = String(req.params.id || '').trim().slice(0, 64);
    const ref = db.collection('dishes').doc(id);
    const snap = await ref.get();
    if (!snap.exists) {
      return res.status(404).json({ success: false, message: 'Dish not found' });
    }

    const body = req.body || {};
    const updates = { updatedAt: new Date().toISOString() };

    if (body.name_km !== undefined) {
      const nameKm = String(body.name_km).trim().slice(0, 120);
      if (!nameKm) {
        return res.status(400).json({ success: false, message: 'Khmer name cannot be empty' });
      }
      updates.name_km = nameKm;
      updates.name = nameKm;
    }

    if (body.name_en !== undefined) {
      const nameEn = String(body.name_en).trim().slice(0, 120);
      if (!nameEn) {
        return res.status(400).json({ success: false, message: 'English name cannot be empty' });
      }
      updates.name_en = nameEn;
    }

    if (body.desc_km !== undefined) {
      const d = String(body.desc_km).trim().slice(0, 500);
      updates.desc_km = d;
      updates.description = d;
    }

    if (body.desc_en !== undefined) {
      updates.desc_en = String(body.desc_en).trim().slice(0, 500);
    }

    if (body.price !== undefined) {
      const price = Number(body.price);
      if (!Number.isFinite(price) || price <= 0 || price > 10000) {
        return res.status(400).json({
          success: false,
          message: 'Price must be a valid number between $0.01 and $10,000',
        });
      }
      updates.price = Number(price.toFixed(2));
    }

    if (body.stock !== undefined) {
      const stock = Math.round(Number(body.stock));
      if (!Number.isFinite(stock) || stock < 0 || stock > 100000) {
        return res.status(400).json({
          success: false,
          message: 'Stock must be between 0 and 100,000',
        });
      }
      updates.stock = stock;
    }

    if (body.category_id !== undefined) {
      const catId = String(body.category_id).trim().slice(0, 64);
      const categories = await loadAllCategories(db);
      if (!categories.some((c) => c.id === catId)) {
        return res.status(400).json({ success: false, message: 'Invalid category_id' });
      }
      updates.category_id = catId;
    }

    if (body.featured !== undefined) {
      updates.featured = Boolean(body.featured);
    }

    if (body.images !== undefined) {
      const images = normalizeImageList(body.images);
      if (images.length === 0) {
        return res.status(400).json({
          success: false,
          message: 'Images must contain valid https:// or /images/ URLs',
        });
      }
      updates.images = images;
    }

    await ref.set(updates, { merge: true });
    catalogCache.invalidate('dishes');
    await writeAuditLog(db, req, 'dish.update', id, { fields: Object.keys(updates) });

    const updated = await ref.get();
    return res.status(200).json({ data: { id: updated.id, ...updated.data() } });
  } catch (err) {
    return next(err);
  }
}

export async function deleteAdminDish(req, res, next) {
  try {
    const db = req.app.locals.getDb();
    const id = String(req.params.id || '').trim().slice(0, 64);
    const ref = db.collection('dishes').doc(id);
    const snap = await ref.get();
    if (!snap.exists) {
      return res.status(404).json({ success: false, message: 'Dish not found' });
    }
    await ref.delete();
    catalogCache.invalidate('dishes');
    await writeAuditLog(db, req, 'dish.delete', id, { name_en: snap.data().name_en });
    return res.status(200).json({ success: true, id });
  } catch (err) {
    return next(err);
  }
}

export async function createAdminCategory(req, res, next) {
  try {
    const db = req.app.locals.getDb();
    const nameKm = String(req.body?.name_km || '').trim().slice(0, 80);
    const nameEn = String(req.body?.name_en || '').trim().slice(0, 80);
    if (!nameKm || !nameEn) {
      return res.status(400).json({
        success: false,
        message: 'Khmer and English category names are required',
      });
    }

    const id = (
      String(req.body?.id || '').trim() ||
      nameEn.toLowerCase().replace(/[^a-z0-9]+/g, '-').replace(/^-|-$/g, '')
    ).slice(0, 48);

    if (!id) {
      return res.status(400).json({ success: false, message: 'Invalid category id' });
    }

    const existing = await loadAllCategories(db);
    const catDoc = {
      id,
      name_km: nameKm,
      name_en: nameEn,
      icon: String(req.body?.icon || 'utensils').trim().slice(0, 32),
      products_count: 0,
      sortOrder: Number(req.body?.sortOrder) || existing.length + 1,
    };

    await db.collection('categories').doc(id).set(catDoc, { merge: true });
    catalogCache.invalidate('categories');
    await writeAuditLog(db, req, 'category.create', id, { nameEn });

    return res.status(201).json({ data: catDoc });
  } catch (err) {
    return next(err);
  }
}

export async function deleteAdminCategory(req, res, next) {
  try {
    const db = req.app.locals.getDb();
    const id = String(req.params.id || '').trim().slice(0, 64);
    const ref = db.collection('categories').doc(id);
    const snap = await ref.get();
    if (!snap.exists) {
      return res.status(404).json({ success: false, message: 'Category not found' });
    }
    await ref.delete();
    catalogCache.invalidate('categories');
    await writeAuditLog(db, req, 'category.delete', id);
    return res.status(200).json({ success: true, id });
  } catch (err) {
    return next(err);
  }
}

// ============================================================================
// 5. REAL PROMOS CRUD
// ============================================================================

export async function listAdminPromos(req, res, next) {
  try {
    const db = req.app.locals.getDb();
    const [promoSnap, ordersSnap] = await Promise.all([
      db.collection('promos').get(),
      db.collection('orders').get(),
    ]);

    const usageMap = new Map();
    for (const o of ordersSnap.docs) {
      const code = o.data()?.promoCode;
      if (code) usageMap.set(code, (usageMap.get(code) || 0) + 1);
    }

    const promos = promoSnap.docs.map((doc) => {
      const d = doc.data();
      const code = d.code || doc.id;
      return {
        code,
        discount_type: d.discount_type === 'fixed' ? 'fixed' : 'percent',
        rate: Number(d.rate) || 0,
        minSubtotal: Number(d.minSubtotal) || 0,
        active: d.active !== false,
        usageCount: usageMap.get(code) || 0,
        description:
          d.description ||
          (d.discount_type === 'fixed'
            ? `$${Number(d.rate || 0).toFixed(2)} off`
            : `${Number(d.rate || 0)}% discount`),
      };
    });

    return res.status(200).json({ data: promos });
  } catch (err) {
    return next(err);
  }
}

export async function createAdminPromo(req, res, next) {
  try {
    const db = req.app.locals.getDb();
    const code = String(req.body?.code || '')
      .trim()
      .toUpperCase()
      .replace(/[^A-Z0-9_-]/g, '')
      .slice(0, 32);
    if (!code) {
      return res.status(400).json({ success: false, message: 'Valid promo code is required' });
    }

    const discountType = req.body?.discount_type === 'fixed' ? 'fixed' : 'percentage';
    const rate = Number(req.body?.rate);
    const minSubtotal = Math.max(0, Number(req.body?.minSubtotal) || 0);

    if (!Number.isFinite(rate) || rate <= 0 || (discountType === 'percentage' && rate > 100)) {
      return res.status(400).json({
        success: false,
        message: 'Promo rate must be > 0 (and <= 100% for percentage discounts)',
      });
    }

    const promoDoc = {
      code,
      discount_type: discountType,
      rate: Number(rate.toFixed(2)),
      minSubtotal: Number(minSubtotal.toFixed(2)),
      active: req.body?.active !== false,
      description: String(req.body?.description || '').trim().slice(0, 200),
      createdAt: new Date().toISOString(),
    };

    await db.collection('promos').doc(code).set(promoDoc, { merge: true });
    await writeAuditLog(db, req, 'promo.create', code, { rate: promoDoc.rate });

    return res.status(201).json({
      data: {
        ...promoDoc,
        discount_type: discountType === 'fixed' ? 'fixed' : 'percent',
        usageCount: 0,
      },
    });
  } catch (err) {
    return next(err);
  }
}

export async function toggleAdminPromo(req, res, next) {
  try {
    const db = req.app.locals.getDb();
    const code = String(req.params.code || '').trim().toUpperCase().slice(0, 32);
    const ref = db.collection('promos').doc(code);
    const snap = await ref.get();
    if (!snap.exists) {
      return res.status(404).json({ success: false, message: 'Promo not found' });
    }

    const nextActive =
      req.body?.active !== undefined ? Boolean(req.body.active) : snap.data().active === false;
    await ref.set({ active: nextActive }, { merge: true });
    await writeAuditLog(db, req, 'promo.toggle', code, { active: nextActive });

    return res.status(200).json({ data: { code, active: nextActive } });
  } catch (err) {
    return next(err);
  }
}

// ============================================================================
// 6. REAL TEAM & RBAC USERS MANAGEMENT (Privilege Escalation Fixed)
// ============================================================================

export async function listAdminUsers(req, res, next) {
  try {
    const db = req.app.locals.getDb();
    const snap = await db.collection('admin_users').get();
    const users = snap.docs
      .map((d) => sanitizeAdminUser(d.id, d.data()))
      .sort((a, b) => a.name.localeCompare(b.name));
    return res.status(200).json({ data: users });
  } catch (err) {
    return next(err);
  }
}

export async function createAdminUser(req, res, next) {
  try {
    const db = req.app.locals.getDb();
    const name = String(req.body?.name || '').trim().slice(0, 80);
    const email = String(req.body?.email || '').trim().toLowerCase().slice(0, 120);
    const role = String(req.body?.role || 'staff').trim();
    const password = String(req.body?.password || '');

    if (!name || !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email) || !VALID_ROLES.includes(role)) {
      return res.status(400).json({
        success: false,
        message: 'Valid name, email, and role are required',
      });
    }

    // Prevent Privilege Escalation: only super_admin may create manager/super_admin accounts
    if (req.user?.role !== 'super_admin' && role !== 'staff') {
      return res.status(403).json({
        success: false,
        message: 'Forbidden: only Super Admin can create Manager or Super Admin accounts',
      });
    }

    if (!isStrongPassword(password)) {
      return res.status(400).json({
        success: false,
        message:
          'Password must be 10–128 chars and include uppercase, lowercase, and a number',
      });
    }

    const existing = await db
      .collection('admin_users')
      .where('email', '==', email)
      .limit(1)
      .get();
    if (!existing.empty) {
      return res.status(409).json({
        success: false,
        message: 'An admin user with this email already exists',
      });
    }

    const id = `usr_${crypto.randomBytes(4).toString('hex')}`;
    const passwordHash = await bcrypt.hash(password, 10);
    const nowIso = new Date().toISOString();

    const doc = {
      name,
      email,
      role,
      passwordHash,
      phone: String(req.body?.phone || '').trim().slice(0, 30),
      status: 'active',
      tokenVersion: 1,
      failedLoginAttempts: 0,
      lockedUntil: null,
      lastActiveAt: nowIso,
      createdAt: nowIso,
    };

    await db.collection('admin_users').doc(id).set(doc);
    await writeAuditLog(db, req, 'user.create', id, { email, role });

    return res.status(201).json({ data: sanitizeAdminUser(id, doc) });
  } catch (err) {
    return next(err);
  }
}

export async function updateAdminUserRole(req, res, next) {
  try {
    const db = req.app.locals.getDb();
    const id = String(req.params.id || '').trim().slice(0, 64);
    const role = req.body?.role ? String(req.body.role).trim() : undefined;
    const status = req.body?.status ? String(req.body.status).trim() : undefined;

    if (id === req.user?.id) {
      return res.status(400).json({
        success: false,
        message: 'You cannot modify your own role or account status',
      });
    }
    if (role && !VALID_ROLES.includes(role)) {
      return res.status(400).json({ success: false, message: 'Invalid role' });
    }
    if (status && !VALID_USER_STATUSES.includes(status)) {
      return res.status(400).json({ success: false, message: 'Invalid status' });
    }

    const ref = db.collection('admin_users').doc(id);
    const snap = await ref.get();
    if (!snap.exists) {
      return res.status(404).json({ success: false, message: 'User not found' });
    }

    const existing = snap.data();
    // Guard against removing or suspending the last active super_admin
    if (
      existing.role === 'super_admin' &&
      ((role && role !== 'super_admin') || status === 'suspended')
    ) {
      const allAdmins = await db
        .collection('admin_users')
        .where('role', '==', 'super_admin')
        .get();
      const activeSupers = allAdmins.docs.filter(
        (d) => d.data().status !== 'suspended',
      );
      if (activeSupers.length <= 1) {
        return res.status(400).json({
          success: false,
          message: 'Cannot downgrade or suspend the last active Super Admin',
        });
      }
    }

    const nextVersion = (Number(existing.tokenVersion) || 1) + 1;
    const updates = {
      ...(role ? { role } : {}),
      ...(status ? { status } : {}),
      tokenVersion: nextVersion,
    };
    await ref.set(updates, { merge: true });
    adminSessionCache.invalidate(`admin:${id}`);

    await writeAuditLog(db, req, 'user.role_update', id, {
      fromRole: existing.role,
      toRole: role || existing.role,
      status: status || existing.status,
    });

    const updated = await ref.get();
    return res.status(200).json({ data: sanitizeAdminUser(updated.id, updated.data()) });
  } catch (err) {
    return next(err);
  }
}

// ============================================================================
// 7. REAL SYSTEM SETTINGS & AUDIT LOGS (Super Admin only)
// ============================================================================

const DEFAULT_STORE_SETTINGS = {
  storeName: 'ភោជនីយដ្ឋាន ភូមិយើង (Phum Yeung)',
  exchangeRateKhr: 4100,
  khqrAccount: env.bakongAccountId,
  merchantName: env.bakongMerchantName,
};

export async function getAdminSettings(req, res, next) {
  try {
    const db = req.app.locals.getDb();
    const doc = await db.collection('settings').doc('store').get();
    const data = doc.exists
      ? { ...DEFAULT_STORE_SETTINGS, ...doc.data() }
      : DEFAULT_STORE_SETTINGS;
    return res.status(200).json({ data });
  } catch (err) {
    return next(err);
  }
}

export async function updateAdminSettings(req, res, next) {
  try {
    const db = req.app.locals.getDb();
    const body = req.body || {};
    const rate = Number(body.exchangeRateKhr);
    const updates = {
      storeName: String(body.storeName || DEFAULT_STORE_SETTINGS.storeName)
        .trim()
        .slice(0, 120),
      exchangeRateKhr:
        Number.isFinite(rate) && rate >= 1000 && rate <= 20000 ? rate : 4100,
      khqrAccount: String(body.khqrAccount || DEFAULT_STORE_SETTINGS.khqrAccount)
        .trim()
        .slice(0, 80),
      merchantName: String(body.merchantName || DEFAULT_STORE_SETTINGS.merchantName)
        .trim()
        .slice(0, 80),
      updatedAt: new Date().toISOString(),
    };
    await db.collection('settings').doc('store').set(updates, { merge: true });
    await writeAuditLog(db, req, 'settings.update', 'store', updates);

    return res.status(200).json({ data: updates });
  } catch (err) {
    return next(err);
  }
}

export async function listAuditLogs(req, res, next) {
  try {
    const db = req.app.locals.getDb();
    const snap = await db.collection('admin_audit_logs').get();
    const logs = snap.docs
      .map((d) => ({ id: d.id, ...d.data() }))
      .sort((a, b) =>
        String(b.createdAt || '').localeCompare(String(a.createdAt || '')),
      )
      .slice(0, 50);
    return res.status(200).json({ data: logs });
  } catch (err) {
    return next(err);
  }
}
