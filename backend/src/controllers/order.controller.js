import crypto from 'node:crypto';
import { loadAllDishes } from './catalog.controller.js';

const SHIPPING_FEES = {
  standard: 0,
  express: 3.0,
  pickup: 0,
};

function resolveDeliveryFee(orderType, shippingOptionId) {
  if (orderType === 'pickup' || shippingOptionId === 'pickup') {
    return SHIPPING_FEES.pickup;
  }
  if (shippingOptionId === 'express') {
    return SHIPPING_FEES.express;
  }
  return SHIPPING_FEES.standard;
}

export async function createOrder(req, res, next) {
  try {
    const db = req.app.locals.getDb();
    const body = req.body || {};
    const rawItems = Array.isArray(body.items) ? body.items : [];

    if (rawItems.length === 0 || rawItems.length > 50) {
      return res.status(400).json({
        success: false,
        message: 'សូមជ្រើសរើសមុខម្ហូបចន្លោះពី ១ ដល់ ៥០ មុខ',
      });
    }

    // Always validate item existence, price, and quantity against Firestore catalog
    const dishes = await loadAllDishes(db);
    const dishMap = new Map(dishes.map((d) => [d.id, d]));

    let computedSubtotal = 0;
    const normalizedItems = [];

    for (const item of rawItems) {
      const dishId = String(item?.dishId || item?.productId || '').trim();
      const catalogDish = dishMap.get(dishId);
      if (!catalogDish) {
        return res.status(400).json({
          success: false,
          message: `មុខម្ហូប "${dishId || 'unknown'}" មិនមានក្នុងប្រព័ន្ធទេ`,
        });
      }

      const qty = Number(item?.quantity);
      if (!Number.isInteger(qty) || qty < 1 || qty > 50) {
        return res.status(400).json({
          success: false,
          message: 'ចំនួនមុខម្ហូបត្រូវជាលេខគត់ចន្លោះពី ១ ដល់ ៥០',
        });
      }

      const unitPrice = Number(catalogDish.price);
      computedSubtotal += unitPrice * qty;

      normalizedItems.push({
        dishId,
        name_km: catalogDish.name_km || catalogDish.name || '',
        name_en: catalogDish.name_en || '',
        price: unitPrice,
        quantity: qty,
        image: (catalogDish.images && catalogDish.images[0]) || '',
      });
    }

    const orderType = body.orderType === 'pickup' ? 'pickup' : 'delivery';
    const shippingOptionId = String(body.shippingOptionId || '').trim().toLowerCase();
    const deliveryFee = resolveDeliveryFee(orderType, shippingOptionId);

    // Always compute promo discount on server from Firestore promos collection
    let discount = 0;
    let appliedPromoCode = null;
    if (body.promoCode) {
      const cleanCode = String(body.promoCode).trim().toUpperCase().slice(0, 32);
      const promoDoc = await db.collection('promos').doc(cleanCode).get();
      if (!promoDoc.exists) {
        return res.status(400).json({
          success: false,
          message: 'កូដបញ្ចុះតម្លៃមិនត្រឹមត្រូវទេ',
        });
      }
      const promo = promoDoc.data();
      if (promo.active === false) {
        return res.status(400).json({
          success: false,
          message: 'កូដបញ្ចុះតម្លៃនេះផុតកំណត់ហើយ',
        });
      }
      const minSubtotal = Number(promo.minSubtotal) || 0;
      if (computedSubtotal < minSubtotal) {
        return res.status(400).json({
          success: false,
          message: `ត្រូវការចំណាយយ៉ាងតិច $${minSubtotal.toFixed(2)}`,
        });
      }
      const rate = Math.max(0, Number(promo.rate) || 0);
      discount =
        promo.discount_type === 'fixed'
          ? Math.min(computedSubtotal, rate)
          : Number(((computedSubtotal * rate) / 100).toFixed(2));
      appliedPromoCode = cleanCode;
    }

    const total = Number(
      Math.max(0, computedSubtotal - discount + deliveryFee).toFixed(2),
    );
    const nowIso = new Date().toISOString();
    const orderId = `PY-ORD-${crypto.randomBytes(4).toString('hex').toUpperCase()}`;

    // Never trust client-supplied customer_id when unauthenticated
    const resolvedCustomerId = req.user?.id || 'guest';

    // Never trust client-supplied isPaid=true; verify against server khqr_transactions record
    const khqrMd5 = body.khqr_md5 ? String(body.khqr_md5).trim() : null;
    let isPaid = false;

    if (khqrMd5 && /^[a-f0-9]{32}$/i.test(khqrMd5)) {
      const txRef = db.collection('khqr_transactions').doc(khqrMd5);
      const txSnap = await txRef.get();
      if (txSnap.exists) {
        const tx = txSnap.data();
        const expectedKhr = Math.max(100, Math.round(total * 4100));
        const txAmount = Number(tx.amount) || 0;
        const amountMatches =
          tx.currency === 'USD'
            ? Math.abs(txAmount - total) <= 0.02
            : Math.abs(txAmount - expectedKhr) <= 100;

        if (tx.isPaid === true && !tx.usedForOrderId && amountMatches) {
          isPaid = true;
          await txRef.set(
            { usedForOrderId: orderId, usedAt: nowIso },
            { merge: true },
          );
        }
      }
    }

    const orderDoc = {
      orderId,
      customer_id: resolvedCustomerId,
      customerName: String(body.customerName || 'អតិថិជន').trim().slice(0, 80),
      phone: String(body.phone || '').trim().slice(0, 30),
      email: String(body.email || '').trim().slice(0, 120),
      orderType,
      shippingOptionId: shippingOptionId || (orderType === 'pickup' ? 'pickup' : 'standard'),
      deliveryDistrict: body.deliveryDistrict
        ? String(body.deliveryDistrict).trim().slice(0, 80)
        : null,
      address: String(body.address || '').trim().slice(0, 300),
      notes: String(body.notes || '').trim().slice(0, 300),
      paymentMethod: 'khqr',
      isPaid,
      payment_status: isPaid ? 'paid' : 'unpaid',
      status: isPaid ? 'preparing' : 'pending',
      items: normalizedItems,
      subtotal: Number(computedSubtotal.toFixed(2)),
      deliveryFee,
      discount,
      total,
      promoCode: appliedPromoCode,
      khqr_string: body.khqr_string ? String(body.khqr_string).slice(0, 1024) : null,
      khqr_md5: khqrMd5,
      paid_at: isPaid ? nowIso : null,
      createdAt: nowIso,
    };

    await db.collection('orders').doc(orderId).set(orderDoc);

    return res.status(201).json({
      data: { id: orderId, ...orderDoc },
    });
  } catch (err) {
    return next(err);
  }
}

export async function getMyOrders(req, res, next) {
  try {
    const db = req.app.locals.getDb();
    const userId = req.user?.id;
    if (!userId) {
      return res.status(401).json({ success: false, message: 'Unauthorized' });
    }

    const snap = await db
      .collection('orders')
      .where('customer_id', '==', userId)
      .get();

    // Sort in Node.js to avoid requiring manual Firestore composite indexes
    const orders = snap.docs
      .map((doc) => ({ id: doc.id, ...doc.data() }))
      .sort((a, b) =>
        String(b.createdAt || '').localeCompare(String(a.createdAt || '')),
      );

    return res.status(200).json({ data: orders });
  } catch (err) {
    return next(err);
  }
}

export async function getOrderById(req, res, next) {
  try {
    const db = req.app.locals.getDb();
    const id = String(req.params.id || '').trim().slice(0, 64);

    let foundDoc = null;
    const doc = await db.collection('orders').doc(id).get();
    if (doc.exists) {
      foundDoc = { id: doc.id, ...doc.data() };
    } else {
      const snap = await db
        .collection('orders')
        .where('orderId', '==', id)
        .limit(1)
        .get();

      if (!snap.empty) {
        const found = snap.docs[0];
        foundDoc = { id: found.id, ...found.data() };
      }
    }

    if (!foundDoc) {
      return res.status(404).json({
        success: false,
        message: 'រកមិនឃើញការកុម្ម៉ង់នេះទេ',
      });
    }

    // Enforce ownership (IDOR protection) for customer-owned orders
    if (
      foundDoc.customer_id &&
      foundDoc.customer_id !== 'guest' &&
      req.user?.id !== foundDoc.customer_id
    ) {
      return res.status(403).json({
        success: false,
        message: 'អ្នកមិនមានសិទ្ធិមើលវិក្កយបត្រនេះទេ',
      });
    }

    return res.status(200).json({ data: foundDoc });
  } catch (err) {
    return next(err);
  }
}
