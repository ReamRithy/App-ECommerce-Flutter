import { loadAllDishes } from './catalog.controller.js';

export async function createOrder(req, res, next) {
  try {
    const db = req.app.locals.getDb();
    const body = req.body || {};
    const rawItems = Array.isArray(body.items) ? body.items : [];

    if (rawItems.length === 0) {
      return res.status(400).json({
        success: false,
        message: 'សូមជ្រើសរើសមុខម្ហូបយ៉ាងតិច ១ មុខ',
      });
    }

    // Validate item prices against Firestore catalog cache when available
    const dishes = await loadAllDishes(db);
    const dishMap = new Map(dishes.map((d) => [d.id, d]));

    let computedSubtotal = 0;
    const normalizedItems = rawItems.map((item) => {
      const dishId = String(item.dishId || item.productId || '');
      const catalogDish = dishMap.get(dishId);
      const qty = Math.max(1, Number(item.quantity) || 1);
      const unitPrice = catalogDish
        ? Number(catalogDish.price)
        : Math.max(0, Number(item.price) || 0);
      computedSubtotal += unitPrice * qty;

      return {
        dishId,
        name_km: catalogDish?.name_km || item.name_km || item.name || '',
        name_en: catalogDish?.name_en || item.name_en || '',
        price: unitPrice,
        quantity: qty,
        image:
          (catalogDish?.images && catalogDish.images[0]) || item.image || '',
      };
    });

    const deliveryFee = Math.max(0, Number(body.deliveryFee) || 0);
    const discount = Math.max(0, Number(body.discount) || 0);
    const total = Number(
      Math.max(0, computedSubtotal - discount + deliveryFee).toFixed(2),
    );
    const isPaid = body.isPaid === true;
    const nowIso = new Date().toISOString();
    const orderId = `PY-ORD-${Date.now().toString().slice(-6)}`;
    const resolvedCustomerId =
      req.user?.id ||
      (body.customer_id ? String(body.customer_id).trim() : '') ||
      'guest';

    const orderDoc = {
      orderId,
      customer_id: resolvedCustomerId,
      customerName: String(body.customerName || 'អតិថិជន').trim(),
      phone: String(body.phone || '').trim(),
      email: String(body.email || '').trim(),
      orderType: body.orderType === 'pickup' ? 'pickup' : 'delivery',
      deliveryDistrict: body.deliveryDistrict || null,
      address: String(body.address || '').trim(),
      notes: String(body.notes || '').trim(),
      paymentMethod: String(body.paymentMethod || 'khqr'),
      isPaid,
      payment_status: isPaid ? 'paid' : 'unpaid',
      status: isPaid ? 'preparing' : 'pending',
      items: normalizedItems,
      subtotal: Number(computedSubtotal.toFixed(2)),
      deliveryFee,
      discount,
      total,
      promoCode: body.promoCode || null,
      khqr_string: body.khqr_string || null,
      khqr_md5: body.khqr_md5 || null,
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
    const id = String(req.params.id || '').trim();

    const doc = await db.collection('orders').doc(id).get();
    if (doc.exists) {
      return res.status(200).json({ data: { id: doc.id, ...doc.data() } });
    }

    const snap = await db
      .collection('orders')
      .where('orderId', '==', id)
      .limit(1)
      .get();

    if (snap.empty) {
      return res.status(404).json({
        success: false,
        message: 'រកមិនឃើញការកុម្ម៉ង់នេះទេ',
      });
    }

    const found = snap.docs[0];
    return res.status(200).json({ data: { id: found.id, ...found.data() } });
  } catch (err) {
    return next(err);
  }
}
