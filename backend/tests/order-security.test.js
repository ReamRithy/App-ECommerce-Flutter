import assert from 'node:assert/strict';
import test from 'node:test';
import jwt from 'jsonwebtoken';
import bcrypt from 'bcryptjs';
import { createApp } from '../src/app.js';
import { env } from '../src/config/env.js';
import { catalogCache } from '../src/utils/cache.js';
import { adminSessionCache } from '../src/middleware/auth.middleware.js';
import { seedAdminUsers } from '../src/utils/admin-seed.js';
import { createMockFirestore } from './helpers/firestore.js';

env.nodeEnv = 'test';
env.smtpUser = '';
env.smtpPass = '';
env.bakongToken = '';
const guestToken = 'a'.repeat(64);

async function fixture(extra = {}) {
  catalogCache.invalidate();
  adminSessionCache.invalidate();
  const db = createMockFirestore({
    dishes: { dish: { price: 5, name_en: 'Meal', category_id: 'food' } },
    categories: { food: { name_en: 'Food', name_km: 'Food' } },
    admin_users: { admin: { role: 'super_admin', status: 'active', tokenVersion: 1 } },
    ...extra,
  });
  const server = createApp({ dbProvider: () => db }).listen(0, '127.0.0.1');
  await new Promise((resolve) => server.once('listening', resolve));
  const admin = jwt.sign({ id: 'admin', isAdmin: true, tv: 1 }, env.adminJwtSecret);
  async function request(path, method = 'GET', body, headers = {}) {
    const response = await fetch(`http://127.0.0.1:${server.address().port}/api${path}`, {
      method, headers: { ...(body ? { 'Content-Type': 'application/json' } : {}), ...headers },
      ...(body ? { body: JSON.stringify(body) } : {}),
    });
    return { status: response.status, body: await response.json() };
  }
  const order = (key, body = {}, headers = {}) => request('/orders', 'POST', {
    items: [{ dishId: 'dish', quantity: 1 }], guestAccessToken: guestToken, ...body,
  }, { 'Idempotency-Key': key, ...headers });
  async function payment(key, amount = 20500, headers = {}) {
    const response = await request('/payments/bakong/generate', 'POST', {
      amount, currency: 'KHR', billNumber: key.slice(0, 25), guestAccessToken: guestToken,
    }, { 'Idempotency-Key': key, ...headers });
    assert.equal(response.status, 200);
    const md5 = response.body.data.md5;
    await db.collection('khqr_transactions').doc(md5).set({ isPaid: true }, { merge: true });
    return md5;
  }
  return { db, request, order, payment, adminHeaders: { Authorization: `Bearer ${admin}` }, close: () => new Promise((resolve) => server.close(resolve)) };
}

test('concurrent checkout retries create one order and spend payment once without inventory writes', async () => {
  const f = await fixture();
  try {
    const key = 'same-checkout-key-0001';
    const md5 = await f.payment(key);
    assert.equal((await f.request('/payments/bakong/check-md5', 'POST', { md5 })).status, 403);
    const verified = await f.request('/payments/bakong/check-md5', 'POST', { md5 }, { 'X-Order-Access-Token': guestToken });
    assert.equal(verified.status, 200);
    assert.equal(verified.body.isPaid, true);
    const results = await Promise.all([f.order(key, { khqr_md5: md5 }), f.order(key, { khqr_md5: md5 })]);
    assert.deepEqual(results.map((r) => r.status).sort(), [200, 201]);
    assert.equal(results[0].body.data.orderId, results[1].body.data.orderId);
    assert.ok(results.every((r) => r.body.data.isPaid));
    assert.equal((await f.db.collection('orders').get()).docs.length, 1);
    assert.equal((await f.db.collection('dishes').doc('dish').get()).data().stock, undefined);
    const other = await f.order('other-checkout-key-0002', { khqr_md5: md5 });
    assert.equal(other.status, 403);
    const changed = await f.order(key, { khqr_md5: md5, phone: 'different' });
    assert.equal(changed.status, 409);
    assert.equal(changed.body.code, 'IDEMPOTENCY_CONFLICT');
    assert.equal((await f.db.collection('orders').get()).docs.length, 1);
    assert.equal(results[0].body.data.guestAccessTokenHash, undefined);
    assert.equal(results[0].body.data.requestFingerprint, undefined);
  } finally { await f.close(); }
});

test('payment mismatch or missing dish cannot consume payment or create an order', async () => {
  const f = await fixture();
  try {
    const key = 'wrong-amount-key-0001';
    const md5 = await f.payment(key, 4100);
    assert.equal((await f.order(key, { khqr_md5: md5 })).body.code, 'PAYMENT_AMOUNT_MISMATCH');
    assert.equal((await f.db.collection('khqr_transactions').doc(md5).get()).data().usedForOrderId, null);
    assert.equal((await f.db.collection('dishes').doc('dish').get()).data().stock, undefined);
    assert.equal((await f.order('unverified-key-0001', { khqr_md5: 'b'.repeat(32) })).body.code, 'PAYMENT_NOT_VERIFIED');
    const paidKey = 'missing-dish-key-0001';
    const paidMd5 = await f.payment(paidKey);
    await f.db.collection('dishes').doc('dish').delete();
    assert.equal((await f.order(paidKey, { khqr_md5: paidMd5 })).status, 400);
    assert.equal((await f.db.collection('khqr_transactions').doc(paidMd5).get()).data().usedForOrderId, null);
    assert.equal((await f.db.collection('orders').get()).docs.length, 0);
  } finally { await f.close(); }
});

test('guest details require their secret; customer details require their own customer session', async () => {
  const f = await fixture();
  try {
    const created = await f.order('guest-access-key-0001');
    assert.equal(created.status, 201);
    const path = `/orders/${created.body.data.orderId}`;
    assert.equal((await f.request(path)).status, 403);
    assert.equal((await f.request(path, 'GET', undefined, { 'X-Order-Access-Token': 'wrong' })).status, 403);
    assert.equal((await f.request(path, 'GET', undefined, { 'X-Order-Access-Token': guestToken })).status, 200);
    await f.db.collection('orders').doc('legacy').set({ customer_id: 'guest', phone: 'private' });
    assert.equal((await f.request('/orders/legacy')).status, 403);
    const customer = jwt.sign({ id: 'customer', role: 'customer' }, env.jwtSecret);
    const customerOrder = await f.order('customer-key-0001', {}, { Authorization: `Bearer ${customer}` });
    const customerPath = `/orders/${customerOrder.body.data.orderId}`;
    assert.equal((await f.request(customerPath, 'GET', undefined, { 'X-Order-Access-Token': guestToken })).status, 403);
    assert.equal((await f.request(customerPath, 'GET', undefined, { Authorization: `Bearer ${customer}` })).status, 200);
    assert.equal((await f.request('/orders', 'POST', { items: [{ dishId: 'dish', quantity: 1 }] }, { 'Idempotency-Key': 'missing-secret-0001' })).status, 403);
    assert.equal((await f.order('short')).status, 400);
  } finally { await f.close(); }
});

test('legacy zero stock does not limit orders and repeated cancellation does not modify dishes', async () => {
  const original = { price: 5, stock: 0 };
  const f = await fixture({ dishes: { dish: original } });
  try {
    const results = await Promise.all([f.order('unlimited-checkout-01'), f.order('unlimited-checkout-02')]);
    assert.ok(results.every((r) => r.status === 201));
    assert.deepEqual((await f.db.collection('dishes').doc('dish').get()).data(), original);
    const id = results[0].body.data.orderId;
    const saved = (await f.db.collection('orders').doc(id).get()).data();
    assert.equal(saved.stockReserved, undefined);
    // Cancelling orders placed before stock removal must not mutate the menu either.
    await f.db.collection('orders').doc(id).update({ stockReserved: true });
    const cancel = () => f.request(`/admin/orders/${id}/status`, 'PATCH', { status: 'cancelled' }, f.adminHeaders);
    const cancelled = await Promise.all([cancel(), cancel()]);
    assert.ok(cancelled.every((r) => r.status === 200));
    assert.deepEqual((await f.db.collection('dishes').doc('dish').get()).data(), original);
    assert.equal((await f.request(`/admin/orders/${id}/status`, 'PATCH', { status: 'pending' }, f.adminHeaders)).status, 409);
    const multiple = await f.order('duplicate-dish-key-01', { items: [{ dishId: 'dish', quantity: 20 }, { dishId: 'dish', quantity: 20 }] });
    assert.equal(multiple.status, 201);
    assert.equal(multiple.body.data.items[0].quantity, 40);
    const tooMany = await f.order('quantity-limit-key-01', { items: [{ dishId: 'dish', quantity: 30 }, { dishId: 'dish', quantity: 30 }] });
    assert.equal(tooMany.status, 400);
  } finally { await f.close(); }
});

test('revenue counts received payments only, excluding cancellations in totals and trend', async () => {
  const now = new Date().toISOString();
  const f = await fixture({ orders: {
    paid: { total: 12, isPaid: true, status: 'completed', createdAt: now },
    unpaid: { total: 100, isPaid: false, status: 'pending', createdAt: now },
    cancelled: { total: 50, isPaid: true, status: 'cancelled', createdAt: now },
  } });
  try {
    const result = await f.request('/admin/analytics', 'GET', undefined, f.adminHeaders);
    assert.equal(result.status, 200);
    assert.equal(result.body.data.totalRevenue, 12);
    assert.equal(result.body.data.totalOrderValue, 112);
    assert.equal(result.body.data.totalOrders, 3);
    assert.equal(result.body.data.series7d.reduce((sum, day) => sum + day.revenue, 0), 12);
    assert.equal(result.body.data.series30d.reduce((sum, week) => sum + week.revenue, 0), 12);
  } finally { await f.close(); }
});

test('seeding never overwrites existing admin credentials or access', async () => {
  const original = { email: 'admin@example.invalid', passwordHash: 'existing-hash', role: 'manager', status: 'suspended', tokenVersion: 9 };
  const db = createMockFirestore({ admin_users: { existing: original } });
  await seedAdminUsers(db, [{ id: 'existing', email: original.email, role: 'super_admin' }], {});
  assert.deepEqual((await db.collection('admin_users').doc('existing').get()).data(), original);
  await assert.rejects(seedAdminUsers(db, [{ id: 'new', email: 'new@example.invalid', role: 'staff' }], { SEED_STAFF_PASSWORD: 'Password123!' }));
  assert.equal((await db.collection('admin_users').doc('new').get()).exists, false);
  const password = 'Unique-Initial-Password-42!';
  await seedAdminUsers(db, [{ id: 'new', email: 'new@example.invalid', role: 'staff' }], { SEED_STAFF_PASSWORD: password });
  const record = (await db.collection('admin_users').doc('new').get()).data();
  assert.notEqual(record.passwordHash, password);
  assert.ok(await bcrypt.compare(password, record.passwordHash));
});
