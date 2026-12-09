import crypto from 'node:crypto';
import bcrypt from 'bcryptjs';
import jwt from 'jsonwebtoken';
import { env } from '../config/env.js';
import { catalogCache } from '../utils/cache.js';
import { loadAllCategories, loadAllDishes } from './catalog.controller.js';

const VALID_ORDER_STATUSES = [
  'pending',
  'preparing',
  'delivering',
  'completed',
  'cancelled',
];

const VALID_ROLES = ['super_admin', 'manager', 'staff'];
const VALID_USER_STATUSES = ['active', 'invited', 'suspended'];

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

function signAdminToken(userDoc, rememberMe = true) {
  const ttlSec = rememberMe ? 7 * 24 * 60 * 60 : 8 * 60 * 60;
  const token = jwt.sign(
    {
      id: userDoc.id,
      email: userDoc.email,
      role: userDoc.role,
      isAdmin: true,
    },
    env.jwtSecret,
    { expiresIn: ttlSec },
  );
  return {
    token,
    expiresAt: Date.now() + ttlSec * 1000,
  };
}

// ============================================================================
// 1. REAL ADMIN AUTHENTICATION (Firestore `admin_users` + bcrypt + JWT)
// ============================================================================

export async function adminLogin(req, res, next) {
  try {
    const db = req.app.locals.getDb();
    const email = String(req.body?.email || '').trim().toLowerCase();
    const password = String(req.body?.password || '');
    const rememberMe = req.body?.rememberMe !== false;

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

    const ok = await bcrypt.compare(password, String(data.passwordHash || ''));
    if (!ok) {
      return res.status(401).json({
        success: false,
        message: 'អ៊ីមែល ឬពាក្យសម្ងាត់មិនត្រឹមត្រូវទេ (Invalid credentials)',
      });
    }

    const nowIso = new Date().toISOString();
    await db.collection('admin_users').doc(doc.id).set(
      {
        lastActiveAt: nowIso,
        status: data.status === 'invited' ? 'active' : data.status || 'active',
      },
      { merge: true },
    );

    const user = sanitizeAdminUser(doc.id, {
      ...data,
      lastActiveAt: nowIso,
      status: data.status === 'invited' ? 'active' : data.status || 'active',
    });
    const { token, expiresAt } = signAdminToken(user, rememberMe);

    return res.status(200).json({
      data: {
        token,
        expiresAt,
        user,
      },
    });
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

// ============================================================================
// 2. REAL DASHBOARD ANALYTICS (Computed directly from Firestore collections)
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

    const totalRevenue = Number(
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

    // Build real 7-day rolling revenue series ending today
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
          dayOrders.reduce((s, o) => s + (Number(o.total) || 0), 0).toFixed(2),
        ),
        orders: dayOrders.length,
      });
    }

    // Build real 4-week (30-day) rolling series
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
          weekOrders.reduce((s, o) => s + (Number(o.total) || 0), 0).toFixed(2),
        ),
        orders: weekOrders.length,
      });
    }

    // Real category dish counts computed from live dishes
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
    paymentMethod:
      data.paymentMethod === 'cash' ? 'cash' : 'bakong_khqr',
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
    const id = String(req.params.id || '').trim();
    const nextStatus = String(req.body?.status || '').trim().toLowerCase();

    if (!VALID_ORDER_STATUSES.includes(nextStatus)) {
      return res.status(400).json({
        success: false,
        message: `Invalid status. Allowed: ${VALID_ORDER_STATUSES.join(', ')}`,
      });
    }

    const ref = db.collection('orders').doc(id);
    const snap = await ref.get();
    if (!snap.exists) {
      return res.status(404).json({
        success: false,
        message: 'រកមិនឃើញការកុម្ម៉ង់នេះទេ',
      });
    }

    const updatedAt = new Date().toISOString();
    await ref.set({ status: nextStatus, updatedAt }, { merge: true });
    const updatedSnap = await ref.get();

    return res.status(200).json({ data: normalizeOrder(updatedSnap) });
  } catch (err) {
    return next(err);
  }
}

export async function updateAdminOrderPayment(req, res, next) {
  try {
    const db = req.app.locals.getDb();
    const id = String(req.params.id || '').trim();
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
    return res.status(200).json({ data: normalizeOrder(updatedSnap) });
  } catch (err) {
    return next(err);
  }
}

// ============================================================================
// 4. REAL DISHES & CATEGORIES CRUD (Writes to Firestore + invalidates cache)
// ============================================================================

export async function createAdminDish(req, res, next) {
  try {
    const db = req.app.locals.getDb();
    const body = req.body || {};
    const nameKm = String(body.name_km || '').trim();
    const nameEn = String(body.name_en || '').trim();
    const price = Number(body.price);

    if (!nameKm || !nameEn || Number.isNaN(price) || price <= 0) {
      return res.status(400).json({
        success: false,
        message: 'Khmer name, English name, and valid price > 0 are required',
      });
    }

    const id = `py_dish_${crypto.randomBytes(5).toString('hex')}`;
    const dishDoc = {
      id,
      name: nameKm,
      name_km: nameKm,
      name_en: nameEn,
      description: String(body.desc_km || '').trim(),
      desc_km: String(body.desc_km || '').trim(),
      desc_en: String(body.desc_en || '').trim(),
      price: Number(price.toFixed(2)),
      stock: Math.max(0, Math.round(Number(body.stock) || 0)),
      images: Array.isArray(body.images) && body.images.length > 0
        ? body.images
        : [String(body.image || '').trim()].filter(Boolean),
      category_id: String(body.category_id || 'specials').trim(),
      featured: Boolean(body.featured),
      rating: Number(body.rating) || 5.0,
      review_count: Number(body.review_count) || 0,
      createdAt: new Date().toISOString(),
    };

    await db.collection('dishes').doc(id).set(dishDoc);
    catalogCache.invalidate('dishes');

    return res.status(201).json({ data: dishDoc });
  } catch (err) {
    return next(err);
  }
}

export async function updateAdminDish(req, res, next) {
  try {
    const db = req.app.locals.getDb();
    const id = String(req.params.id || '').trim();
    const ref = db.collection('dishes').doc(id);
    const snap = await ref.get();
    if (!snap.exists) {
      return res.status(404).json({ success: false, message: 'Dish not found' });
    }

    const body = req.body || {};
    const updates = {
      ...(body.name_km !== undefined
        ? { name_km: String(body.name_km).trim(), name: String(body.name_km).trim() }
        : {}),
      ...(body.name_en !== undefined ? { name_en: String(body.name_en).trim() } : {}),
      ...(body.desc_km !== undefined
        ? { desc_km: String(body.desc_km).trim(), description: String(body.desc_km).trim() }
        : {}),
      ...(body.desc_en !== undefined ? { desc_en: String(body.desc_en).trim() } : {}),
      ...(body.price !== undefined ? { price: Number(Number(body.price).toFixed(2)) } : {}),
      ...(body.stock !== undefined
        ? { stock: Math.max(0, Math.round(Number(body.stock) || 0)) }
        : {}),
      ...(body.category_id !== undefined
        ? { category_id: String(body.category_id).trim() }
        : {}),
      ...(body.featured !== undefined ? { featured: Boolean(body.featured) } : {}),
      ...(Array.isArray(body.images) ? { images: body.images } : {}),
      updatedAt: new Date().toISOString(),
    };

    await ref.set(updates, { merge: true });
    catalogCache.invalidate('dishes');
    const updated = await ref.get();
    return res.status(200).json({ data: { id: updated.id, ...updated.data() } });
  } catch (err) {
    return next(err);
  }
}

export async function deleteAdminDish(req, res, next) {
  try {
    const db = req.app.locals.getDb();
    const id = String(req.params.id || '').trim();
    const ref = db.collection('dishes').doc(id);
    const snap = await ref.get();
    if (!snap.exists) {
      return res.status(404).json({ success: false, message: 'Dish not found' });
    }
    await ref.delete();
    catalogCache.invalidate('dishes');
    return res.status(200).json({ success: true, id });
  } catch (err) {
    return next(err);
  }
}

export async function createAdminCategory(req, res, next) {
  try {
    const db = req.app.locals.getDb();
    const nameKm = String(req.body?.name_km || '').trim();
    const nameEn = String(req.body?.name_en || '').trim();
    if (!nameKm || !nameEn) {
      return res.status(400).json({
        success: false,
        message: 'Khmer and English category names are required',
      });
    }

    const id =
      String(req.body?.id || '').trim() ||
      nameEn.toLowerCase().replace(/[^a-z0-9]+/g, '-').replace(/^-|-$/g, '');

    const existing = await loadAllCategories(db);
    const catDoc = {
      id,
      name_km: nameKm,
      name_en: nameEn,
      icon: String(req.body?.icon || 'utensils').trim(),
      products_count: 0,
      sortOrder: Number(req.body?.sortOrder) || existing.length + 1,
    };

    await db.collection('categories').doc(id).set(catDoc, { merge: true });
    catalogCache.invalidate('categories');

    return res.status(201).json({ data: catDoc });
  } catch (err) {
    return next(err);
  }
}

export async function deleteAdminCategory(req, res, next) {
  try {
    const db = req.app.locals.getDb();
    const id = String(req.params.id || '').trim();
    const ref = db.collection('categories').doc(id);
    const snap = await ref.get();
    if (!snap.exists) {
      return res.status(404).json({ success: false, message: 'Category not found' });
    }
    await ref.delete();
    catalogCache.invalidate('categories');
    return res.status(200).json({ success: true, id });
  } catch (err) {
    return next(err);
  }
}

// ============================================================================
// 5. REAL PROMOS CRUD (Firestore `promos` + real order usage counts)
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
    const code = String(req.body?.code || '').trim().toUpperCase().slice(0, 32);
    if (!code) {
      return res.status(400).json({ success: false, message: 'Promo code is required' });
    }

    const discountType = req.body?.discount_type === 'fixed' ? 'fixed' : 'percentage';
    const promoDoc = {
      code,
      discount_type: discountType,
      rate: Math.max(0, Number(req.body?.rate) || 10),
      minSubtotal: Math.max(0, Number(req.body?.minSubtotal) || 0),
      active: req.body?.active !== false,
      description: String(req.body?.description || '').trim(),
      createdAt: new Date().toISOString(),
    };

    await db.collection('promos').doc(code).set(promoDoc, { merge: true });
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
    const code = String(req.params.code || '').trim().toUpperCase();
    const ref = db.collection('promos').doc(code);
    const snap = await ref.get();
    if (!snap.exists) {
      return res.status(404).json({ success: false, message: 'Promo not found' });
    }

    const nextActive =
      req.body?.active !== undefined ? Boolean(req.body.active) : snap.data().active === false;
    await ref.set({ active: nextActive }, { merge: true });

    return res.status(200).json({ data: { code, active: nextActive } });
  } catch (err) {
    return next(err);
  }
}

// ============================================================================
// 6. REAL TEAM & RBAC USERS MANAGEMENT (Firestore `admin_users`)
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
    const name = String(req.body?.name || '').trim();
    const email = String(req.body?.email || '').trim().toLowerCase();
    const role = String(req.body?.role || 'staff').trim();
    const password = String(req.body?.password || 'Password123!').trim();

    if (!name || !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email) || !VALID_ROLES.includes(role)) {
      return res.status(400).json({
        success: false,
        message: 'Valid name, email, and role are required',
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
      phone: String(req.body?.phone || '').trim(),
      status: 'active',
      lastActiveAt: nowIso,
      createdAt: nowIso,
    };

    await db.collection('admin_users').doc(id).set(doc);
    return res.status(201).json({ data: sanitizeAdminUser(id, doc) });
  } catch (err) {
    return next(err);
  }
}

export async function updateAdminUserRole(req, res, next) {
  try {
    const db = req.app.locals.getDb();
    const id = String(req.params.id || '').trim();
    const role = String(req.body?.role || '').trim();
    const status = req.body?.status ? String(req.body.status).trim() : undefined;

    if (req.body?.role && !VALID_ROLES.includes(role)) {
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

    const updates = {
      ...(req.body?.role ? { role } : {}),
      ...(status ? { status } : {}),
    };
    await ref.set(updates, { merge: true });
    const updated = await ref.get();

    return res.status(200).json({ data: sanitizeAdminUser(updated.id, updated.data()) });
  } catch (err) {
    return next(err);
  }
}

// ============================================================================
// 7. REAL SYSTEM SETTINGS (Firestore `settings/store`)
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
    const data = doc.exists ? { ...DEFAULT_STORE_SETTINGS, ...doc.data() } : DEFAULT_STORE_SETTINGS;
    return res.status(200).json({ data });
  } catch (err) {
    return next(err);
  }
}

export async function updateAdminSettings(req, res, next) {
  try {
    const db = req.app.locals.getDb();
    const body = req.body || {};
    const updates = {
      storeName: String(body.storeName || DEFAULT_STORE_SETTINGS.storeName).trim().slice(0, 120),
      exchangeRateKhr: Math.max(1000, Number(body.exchangeRateKhr) || 4100),
      khqrAccount: String(body.khqrAccount || DEFAULT_STORE_SETTINGS.khqrAccount).trim().slice(0, 80),
      merchantName: String(body.merchantName || DEFAULT_STORE_SETTINGS.merchantName).trim().slice(0, 80),
      updatedAt: new Date().toISOString(),
    };
    await db.collection('settings').doc('store').set(updates, { merge: true });
    return res.status(200).json({ data: updates });
  } catch (err) {
    return next(err);
  }
}
