import { catalogCache } from '../utils/cache.js';
import { canAccessOrder, checkoutIdentity, checkoutOrderId, hashSecret, orderError, publicOrder } from '../utils/order-access.js';

export async function createOrder(req, res, next) {
  try {
    const db = req.app.locals.getDb();
    const body = req.body || {};
    const identity = checkoutIdentity(req);
    const orderId = checkoutOrderId(req, identity);
    const rawItems = Array.isArray(body.items) ? body.items : [];
    if (!rawItems.length || rawItems.length > 50) throw orderError(400, 'Choose between 1 and 50 order items');
    const quantities = new Map();
    for (const item of rawItems) {
      const id = String(item?.dishId || item?.productId || '').trim();
      const qty = Number(item?.quantity);
      if (!id || id.includes('/') || id.length > 128 || !Number.isInteger(qty) || qty < 1 || qty > 50) {
        throw orderError(400, 'Invalid dish or quantity (1–50 required)');
      }
      quantities.set(id, (quantities.get(id) || 0) + qty);
      if (quantities.get(id) > 50) throw orderError(400, 'Maximum quantity per dish is 50');
    }
    const items = [...quantities].sort(([a], [b]) => a.localeCompare(b));
    const orderType = body.orderType === 'pickup' ? 'pickup' : 'delivery';
    const shippingOptionId = orderType === 'pickup' ? 'pickup' : body.shippingOptionId === 'express' ? 'express' : 'standard';
    const promoCode = body.promoCode ? String(body.promoCode).trim().toUpperCase().slice(0, 32) : null;
    if (promoCode?.includes('/')) throw orderError(400, 'Invalid promo code');
    const md5 = body.khqr_md5 ? String(body.khqr_md5).trim().toLowerCase() : null;
    if (md5 && !/^[a-f0-9]{32}$/.test(md5)) throw orderError(400, 'Invalid payment reference');
    const contact = {
      customerName: String(body.customerName || 'Customer').trim().slice(0, 80),
      phone: String(body.phone || '').trim().slice(0, 30),
      email: String(body.email || '').trim().slice(0, 120),
      deliveryDistrict: body.deliveryDistrict ? String(body.deliveryDistrict).trim().slice(0, 80) : null,
      address: String(body.address || '').trim().slice(0, 300),
      notes: String(body.notes || '').trim().slice(0, 300),
    };
    const requestFingerprint = hashSecret(JSON.stringify({ items, orderType, shippingOptionId, promoCode, md5, ...contact }));
    const ref = db.collection('orders').doc(orderId);
    const result = await db.runTransaction(async (transaction) => {
      const existing = await transaction.get(ref);
      if (existing.exists) {
        const saved = existing.data();
        if (saved.requestFingerprint !== requestFingerprint) throw orderError(409, 'This checkout key was already used for a different order', 'IDEMPOTENCY_CONFLICT');
        return { created: false, order: { id: orderId, ...saved } };
      }
      // Read current prices and stock, never the catalog cache. All Firestore
      // reads precede writes; payment, inventory and order commit together.
      const dishRefs = items.map(([id]) => db.collection('dishes').doc(id));
      const dishSnaps = await Promise.all(dishRefs.map((dishRef) => transaction.get(dishRef)));
      const promoSnap = promoCode ? await transaction.get(db.collection('promos').doc(promoCode)) : null;
      const paymentRef = md5 ? db.collection('khqr_transactions').doc(md5) : null;
      const paymentSnap = paymentRef ? await transaction.get(paymentRef) : null;
      let subtotalCents = 0;
      const normalizedItems = items.map(([dishId, quantity], index) => {
        const snap = dishSnaps[index];
        if (!snap.exists) throw orderError(400, `Dish ${dishId} does not exist`);
        const dish = snap.data();
        const stock = Number(dish.stock);
        const priceCents = Math.round(Number(dish.price) * 100);
        if (!Number.isFinite(priceCents) || priceCents < 1) throw orderError(400, 'Invalid catalog price');
        if (!Number.isInteger(stock) || stock < quantity) throw orderError(409, `Insufficient stock for ${dish.name_en || dishId}`, 'OUT_OF_STOCK');
        subtotalCents += priceCents * quantity;
        return { dishId, name_km: dish.name_km || dish.name || '', name_en: dish.name_en || '', price: priceCents / 100, quantity, image: dish.images?.[0] || '' };
      });
      let discountCents = 0;
      if (promoCode) {
        const promo = promoSnap.exists ? promoSnap.data() : null;
        if (!promo || promo.active === false) throw orderError(400, 'Invalid or inactive promo code');
        if (subtotalCents < Math.round((Number(promo.minSubtotal) || 0) * 100)) throw orderError(400, 'Promo minimum subtotal not met');
        const rate = Math.max(0, Number(promo.rate) || 0);
        discountCents = Math.min(subtotalCents, promo.discount_type === 'fixed' ? Math.round(rate * 100) : Math.round(subtotalCents * Math.min(rate, 100) / 100));
      }
      const deliveryCents = shippingOptionId === 'express' ? 300 : 0;
      const totalCents = subtotalCents - discountCents + deliveryCents;
      let isPaid = false;
      if (md5) {
        const payment = paymentSnap.exists ? paymentSnap.data() : null;
        if (!payment || payment.isPaid !== true) throw orderError(409, 'Payment is not yet verified. Please retry confirmation.', 'PAYMENT_NOT_VERIFIED');
        if (payment.checkoutOrderId !== orderId) throw orderError(403, 'Payment belongs to a different checkout', 'PAYMENT_CHECKOUT_MISMATCH');
        if (payment.usedForOrderId) throw orderError(409, 'Payment has already been used', 'PAYMENT_ALREADY_USED');
        const amountMatches = payment.currency === 'USD'
          ? Math.round(Number(payment.amount) * 100) === totalCents
          : payment.currency === 'KHR' && Number(payment.amount) === Math.max(100, Math.round(totalCents * 41));
        if (!amountMatches) throw orderError(409, 'Payment amount does not match this order', 'PAYMENT_AMOUNT_MISMATCH');
        isPaid = true;
      }
      const now = new Date().toISOString();
      const order = {
        orderId, customer_id: identity.customerId, guestAccessTokenHash: identity.guestTokenHash,
        requestFingerprint, ...contact, orderType, shippingOptionId, paymentMethod: 'khqr',
        isPaid, payment_status: isPaid ? 'paid' : 'unpaid', status: isPaid ? 'preparing' : 'pending',
        items: normalizedItems, subtotal: subtotalCents / 100, deliveryFee: deliveryCents / 100,
        discount: discountCents / 100, total: totalCents / 100, promoCode,
        khqr_string: body.khqr_string ? String(body.khqr_string).slice(0, 1024) : null,
        khqr_md5: md5, paid_at: isPaid ? now : null, createdAt: now, stockReserved: true,
      };
      dishRefs.forEach((dishRef, index) => transaction.update(dishRef, { stock: Number(dishSnaps[index].data().stock) - items[index][1] }));
      if (paymentRef) transaction.update(paymentRef, { usedForOrderId: orderId, usedAt: now });
      transaction.set(ref, order);
      return { created: true, order: { id: orderId, ...order } };
    });
    catalogCache.invalidate('dishes');
    return res.status(result.created ? 201 : 200).json({ data: publicOrder(result.order) });
  } catch (error) { return next(error); }
}

export async function getMyOrders(req, res, next) {
  try {
    const snap = await req.app.locals.getDb().collection('orders').where('customer_id', '==', req.user.id).get();
    const orders = snap.docs.map((doc) => publicOrder({ id: doc.id, ...doc.data() }))
      .sort((a, b) => String(b.createdAt || '').localeCompare(String(a.createdAt || '')));
    return res.status(200).json({ data: orders });
  } catch (error) { return next(error); }
}

export async function getOrderById(req, res, next) {
  try {
    const db = req.app.locals.getDb();
    const id = String(req.params.id || '').trim().slice(0, 64);
    let snap = await db.collection('orders').doc(id).get();
    if (!snap.exists) {
      const query = await db.collection('orders').where('orderId', '==', id).limit(1).get();
      snap = query.docs[0];
    }
    if (!snap?.exists) throw orderError(404, 'Order not found');
    const order = { id: snap.id, ...snap.data() };
    if (!canAccessOrder(order, req)) throw orderError(403, 'You do not have permission to view this order');
    return res.status(200).json({ data: publicOrder(order) });
  } catch (error) { return next(error); }
}
