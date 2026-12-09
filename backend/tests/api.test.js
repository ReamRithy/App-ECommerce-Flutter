import assert from 'node:assert/strict';
import test from 'node:test';
import { createApp } from '../src/app.js';
import { env } from '../src/config/env.js';
import { catalogCache } from '../src/utils/cache.js';

// Prevent unit/contract tests from sending real Gmail SMTP emails to mock addresses
env.nodeEnv = 'test';
env.smtpUser = '';
env.smtpPass = '';

function createMockFirestore(initialCollections = {}) {
  const store = new Map();
  for (const [name, docs] of Object.entries(initialCollections)) {
    const colMap = new Map();
    for (const [id, data] of Object.entries(docs)) {
      colMap.set(id, { ...data });
    }
    store.set(name, colMap);
  }

  function ensureCollection(name) {
    if (!store.has(name)) store.set(name, new Map());
    return store.get(name);
  }

  function makeDocSnapshot(id, data) {
    return {
      id,
      exists: data !== undefined,
      data: () => (data ? { ...data } : undefined),
      ref: null,
    };
  }

  function makeDocRef(colName, id) {
    return {
      id,
      async get() {
        const col = ensureCollection(colName);
        const snap = makeDocSnapshot(id, col.get(id));
        snap.ref = this;
        return snap;
      },
      async set(data, opts = {}) {
        const col = ensureCollection(colName);
        const prev = opts.merge ? col.get(id) || {} : {};
        col.set(id, { ...prev, ...data });
      },
      async update(data) {
        const col = ensureCollection(colName);
        const prev = col.get(id) || {};
        col.set(id, { ...prev, ...data });
      },
    };
  }

  function makeQuery(colName, filters = [], maxLimit = null) {
    return {
      where(field, op, value) {
        return makeQuery(colName, [...filters, { field, op, value }], maxLimit);
      },
      limit(n) {
        return makeQuery(colName, filters, n);
      },
      async get() {
        const col = ensureCollection(colName);
        let entries = [...col.entries()];
        for (const f of filters) {
          if (f.op === '==') {
            entries = entries.filter(([, doc]) => doc[f.field] === f.value);
          }
        }
        if (maxLimit !== null) {
          entries = entries.slice(0, maxLimit);
        }
        const docs = entries.map(([id, data]) => {
          const snap = makeDocSnapshot(id, data);
          snap.ref = makeDocRef(colName, id);
          return snap;
        });
        return { empty: docs.length === 0, docs };
      },
    };
  }

  let autoIdCounter = 1;
  return {
    collection(name) {
      return {
        ...makeQuery(name),
        doc(id) {
          return makeDocRef(name, id);
        },
        async add(data) {
          const id = `auto_${autoIdCounter++}`;
          const ref = makeDocRef(name, id);
          await ref.set(data);
          return ref;
        },
      };
    },
  };
}

test('Phum Yeung Firebase Node.js API end-to-end contract', async () => {
  catalogCache.invalidate();
  const mockDb = createMockFirestore({
    categories: {
      specials: {
        name_km: 'មុខម្ហូបពិសេស',
        name_en: 'Chef Specials',
        icon: 'sparkles',
        products_count: 1,
        sortOrder: 1,
      },
    },
    dishes: {
      dish_1: {
        name: 'កង្កែបចំបើងពិសេស',
        name_km: 'កង្កែបចំបើងពិសេស',
        name_en: 'Special Fried Straw Frog Legs',
        description: 'ម្ហូបឆ្ងាញ់',
        price: 4.5,
        stock: 10,
        images: ['/images/foods/frog.jpg'],
        category_id: 'specials',
        featured: true,
        rating: 5.0,
        review_count: 35,
      },
    },
    promos: {
      PHUM10: {
        code: 'PHUM10',
        discount_type: 'percentage',
        rate: 10,
        minSubtotal: 0,
        active: true,
      },
    },
  });

  const app = createApp({ dbProvider: () => mockDb });
  const server = app.listen(0);
  const { port } = server.address();
  const baseUrl = `http://127.0.0.1:${port}/api`;

  try {
    // 1. Health
    const healthRes = await fetch(`${baseUrl}/health`);
    assert.equal(healthRes.status, 200);
    assert.deepEqual(await healthRes.json(), { ok: true, db: 'firestore' });

    // 2. Catalog
    const catRes = await fetch(`${baseUrl}/categories`);
    assert.equal(catRes.status, 200);
    const catJson = await catRes.json();
    assert.equal(catJson.data.length, 1);
    assert.equal(catJson.data[0].id, 'specials');

    const dishRes = await fetch(`${baseUrl}/dishes?category_id=specials&search=frog`);
    assert.equal(dishRes.status, 200);
    const dishJson = await dishRes.json();
    assert.equal(dishJson.data.length, 1);
    assert.equal(dishJson.data[0].price, 4.5);

    // 3. Register -> Verify OTP -> Login -> Profile Update
    const regRes = await fetch(`${baseUrl}/auth/customer/register`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({
        name: 'Sok Dara',
        email: 'dara@example.com',
        password: 'password123',
      }),
    });
    assert.equal(regRes.status, 201);
    const regJson = await regRes.json();
    assert.equal(regJson.success, true);
    assert.equal(regJson.devCode.length, 6);

    const verifyRes = await fetch(`${baseUrl}/auth/customer/verify`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({
        email: 'dara@example.com',
        code: regJson.devCode,
      }),
    });
    assert.equal(verifyRes.status, 200);
    const verifyJson = await verifyRes.json();
    assert.ok(verifyJson.data.token);

    const token = verifyJson.data.token;
    const customerId = verifyJson.data.id;

    const profRes = await fetch(`${baseUrl}/auth/customer/profile`, {
      method: 'PUT',
      headers: {
        'Content-Type': 'application/json',
        Authorization: `Bearer ${token}`,
      },
      body: JSON.stringify({
        phone: '012 345 678',
        address: 'Phnom Penh',
      }),
    });
    assert.equal(profRes.status, 200);
    assert.equal((await profRes.json()).data.phone, '012 345 678');

    // 3b. Upload Avatar (base64 data URI) & verify phone/address preserved
    const sampleAvatar = 'data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=';
    const avatarRes = await fetch(`${baseUrl}/auth/customer/profile`, {
      method: 'PUT',
      headers: {
        'Content-Type': 'application/json',
        Authorization: `Bearer ${token}`,
      },
      body: JSON.stringify({ avatar: sampleAvatar }),
    });
    assert.equal(avatarRes.status, 200);
    const avatarJson = await avatarRes.json();
    assert.equal(avatarJson.data.avatar, sampleAvatar);
    assert.equal(avatarJson.data.phone, '012 345 678');

    const meRes = await fetch(`${baseUrl}/auth/customer/me`, {
      headers: { Authorization: `Bearer ${token}` },
    });
    assert.equal(meRes.status, 200);
    const meJson = await meRes.json();
    assert.equal(meJson.data.id, customerId);
    assert.equal(meJson.data.phone, '012 345 678');

    // 3c. Reject fake/non-image base64 payload disguised as PNG
    const badAvatarRes = await fetch(`${baseUrl}/auth/customer/profile`, {
      method: 'PUT',
      headers: {
        'Content-Type': 'application/json',
        Authorization: `Bearer ${token}`,
      },
      body: JSON.stringify({
        avatar: 'data:image/png;base64,PHNjcmlwdD5hbGVydCgxKTwvc2NyaXB0Pg==',
      }),
    });
    assert.equal(badAvatarRes.status, 400);

    // 4. Promo Validation
    const promoRes = await fetch(`${baseUrl}/promos/validate`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ code: 'phum10', subtotal: 9.0 }),
    });
    assert.equal(promoRes.status, 200);
    assert.equal((await promoRes.json()).data.rate, 10);

    // 5. Bakong KHQR Generate
    const khqrRes = await fetch(`${baseUrl}/payments/bakong/generate`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({
        amount: 18450,
        currency: 'KHR',
        billNumber: 'PY-ORD-123456',
      }),
    });
    assert.equal(khqrRes.status, 200);
    const khqrJson = await khqrRes.json();
    assert.ok(khqrJson.data.qr.startsWith('000201'));
    assert.equal(khqrJson.data.md5.length, 32);
    assert.ok(khqrJson.data.qrImage.startsWith('data:image/png;base64,'));

    // 6. Security checks on Create Order -> IDOR Protection -> Verified KHQR Order
    // 6a. Reject unknown dishId
    const badDishOrderRes = await fetch(`${baseUrl}/orders`, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        Authorization: `Bearer ${token}`,
      },
      body: JSON.stringify({
        items: [{ dishId: 'fake_dish', quantity: 1 }],
      }),
    });
    assert.equal(badDishOrderRes.status, 400);

    // 6b. Server ignores client-spoofed isPaid=true, price=0.01, discount=999
    const spoofedOrderRes = await fetch(`${baseUrl}/orders`, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        Authorization: `Bearer ${token}`,
      },
      body: JSON.stringify({
        customerName: 'Sok Dara',
        phone: '012 345 678',
        address: 'Phnom Penh',
        orderType: 'delivery',
        shippingOptionId: 'standard',
        paymentMethod: 'khqr',
        isPaid: true,
        items: [{ dishId: 'dish_1', quantity: 2, price: 0.01 }],
        deliveryFee: 0,
        discount: 999,
        promoCode: 'PHUM10',
      }),
    });
    assert.equal(spoofedOrderRes.status, 201);
    const orderJson = await spoofedOrderRes.json();
    assert.equal(orderJson.data.subtotal, 9);
    assert.equal(orderJson.data.discount, 0.9);
    assert.equal(orderJson.data.total, 8.1);
    assert.equal(orderJson.data.isPaid, false);
    assert.equal(orderJson.data.status, 'pending');

    // 6c. Verified server khqr_transactions marks order paid & blocks MD5 replay
    const paidKhqrRes = await fetch(`${baseUrl}/payments/bakong/generate`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({
        amount: 33210,
        currency: 'KHR',
        billNumber: 'PY-ORD-PAID',
      }),
    });
    const paidKhqr = (await paidKhqrRes.json()).data;
    await mockDb.collection('khqr_transactions').doc(paidKhqr.md5).set({ isPaid: true }, { merge: true });

    const paidOrderRes = await fetch(`${baseUrl}/orders`, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        Authorization: `Bearer ${token}`,
      },
      body: JSON.stringify({
        customerName: 'Sok Dara',
        phone: '012 345 678',
        address: 'Phnom Penh',
        orderType: 'delivery',
        promoCode: 'PHUM10',
        khqr_md5: paidKhqr.md5,
        items: [{ dishId: 'dish_1', quantity: 2 }],
      }),
    });
    assert.equal(paidOrderRes.status, 201);
    const paidOrderJson = await paidOrderRes.json();
    assert.equal(paidOrderJson.data.isPaid, true);
    assert.equal(paidOrderJson.data.status, 'preparing');

    // Replay same MD5 must NOT mark a second order as paid
    const replayOrderRes = await fetch(`${baseUrl}/orders`, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        Authorization: `Bearer ${token}`,
      },
      body: JSON.stringify({
        customerName: 'Sok Dara',
        phone: '012 345 678',
        address: 'Phnom Penh',
        khqr_md5: paidKhqr.md5,
        items: [{ dishId: 'dish_1', quantity: 2 }],
      }),
    });
    assert.equal(replayOrderRes.status, 201);
    assert.equal((await replayOrderRes.json()).data.isPaid, false);

    const myOrdersRes = await fetch(`${baseUrl}/orders/my-orders`, {
      headers: { Authorization: `Bearer ${token}` },
    });
    assert.equal(myOrdersRes.status, 200);
    assert.equal((await myOrdersRes.json()).data.length, 3);

    // 6d. IDOR protection: unauthenticated order detail blocked (403), owner allowed (200)
    const idorRes = await fetch(`${baseUrl}/orders/${orderJson.data.orderId}`);
    assert.equal(idorRes.status, 403);

    const detailRes = await fetch(`${baseUrl}/orders/${orderJson.data.orderId}`, {
      headers: { Authorization: `Bearer ${token}` },
    });
    assert.equal(detailRes.status, 200);
    assert.equal((await detailRes.json()).data.orderId, orderJson.data.orderId);

    // 7. Login (verified), dish by ID, resend OTP, and Bakong check-md5 fallback
    const loginRes = await fetch(`${baseUrl}/auth/customer/login`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({
        email: 'dara@example.com',
        password: 'password123',
      }),
    });
    assert.equal(loginRes.status, 200);
    assert.ok((await loginRes.json()).data.token);

    const singleDishRes = await fetch(`${baseUrl}/dishes/dish_1`);
    assert.equal(singleDishRes.status, 200);
    assert.equal((await singleDishRes.json()).data.id, 'dish_1');

    const checkMd5Res = await fetch(`${baseUrl}/payments/bakong/check-md5`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ md5: khqrJson.data.md5 }),
    });
    assert.equal(checkMd5Res.status, 200);
    assert.equal((await checkMd5Res.json()).isPaid, false);

    // 8. Unauthenticated protected route returns 401
    const unauthRes = await fetch(`${baseUrl}/orders/my-orders`);
    assert.equal(unauthRes.status, 401);

    // 9. OTP 5-attempt brute-force lockout invalidates OTP code
    const reg2Res = await fetch(`${baseUrl}/auth/customer/register`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({
        name: 'Test Lockout',
        email: 'lockout@example.com',
        password: 'password123',
      }),
    });
    const realOtp2 = (await reg2Res.json()).devCode;
    for (let i = 0; i < 5; i++) {
      const wrongOtpRes = await fetch(`${baseUrl}/auth/customer/verify`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ email: 'lockout@example.com', code: '000000' }),
      });
      assert.equal(wrongOtpRes.status, 400);
    }
    // Even the real OTP must now fail because attempts reached 5 and invalidated OTP
    const afterLockoutRes = await fetch(`${baseUrl}/auth/customer/verify`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ email: 'lockout@example.com', code: realOtp2 }),
    });
    assert.equal(afterLockoutRes.status, 400);
  } finally {
    server.close();
  }
});
