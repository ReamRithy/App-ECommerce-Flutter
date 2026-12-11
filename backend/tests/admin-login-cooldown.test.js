import assert from 'node:assert/strict';
import test from 'node:test';
import bcrypt from 'bcryptjs';
import { createApp } from '../src/app.js';
import { env } from '../src/config/env.js';
import { createMockFirestore } from './helpers/firestore.js';

env.nodeEnv = 'test';

async function fixture(email, extra = {}) {
  const db = createMockFirestore({ admin_users: {
    admin: { email, name: 'Test Admin', role: 'super_admin', status: 'active', tokenVersion: 1,
      passwordHash: await bcrypt.hash('CorrectPassword42!', 4), ...extra },
  } });
  const server = createApp({ dbProvider: () => db }).listen(0, '127.0.0.1');
  await new Promise((resolve) => server.once('listening', resolve));
  async function login(password = 'CorrectPassword42!', loginEmail = email) {
    const response = await fetch(`http://127.0.0.1:${server.address().port}/api/admin/auth/login`, {
      method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify({ email: loginEmail, password }),
    });
    return { status: response.status, retryAfter: response.headers.get('retry-after'), body: await response.json() };
  }
  return { db, login, close: () => new Promise((resolve) => server.close(resolve)) };
}

test('five wrong passwords lock an admin for exactly 30 seconds, then login succeeds', async (t) => {
  const f = await fixture('cooldown@example.invalid');
  let now = Date.now();
  t.mock.method(Date, 'now', () => now);
  try {
    for (let i = 0; i < 5; i++) assert.equal((await f.login('wrong')).status, 401);
    const record = (await f.db.collection('admin_users').doc('admin').get()).data();
    assert.equal(Date.parse(record.lockedUntil) - now, 30_000);
    let blocked = await f.login();
    assert.equal(blocked.status, 429);
    assert.equal(blocked.body.retryAfterSeconds, 30);
    assert.equal(blocked.retryAfter, '30');
    now += 29_000;
    blocked = await f.login();
    assert.equal(blocked.body.retryAfterSeconds, 1);
    now += 1_000;
    assert.equal((await f.login()).status, 200);
    const unlocked = (await f.db.collection('admin_users').doc('admin').get()).data();
    assert.equal(unlocked.lockedUntil, null);
    assert.equal(unlocked.failedLoginAttempts, 0);
  } finally { await f.close(); }
});

test('an existing 15-minute lock is shortened once and does not restart on retries', async (t) => {
  let now = Date.now();
  const f = await fixture('legacy-lock@example.invalid', { lockedUntil: new Date(now + 14 * 60_000).toISOString() });
  t.mock.method(Date, 'now', () => now);
  try {
    assert.equal((await f.login()).body.retryAfterSeconds, 30);
    const deadline = (await f.db.collection('admin_users').doc('admin').get()).data().lockedUntil;
    now += 20_000;
    assert.equal((await f.login()).body.retryAfterSeconds, 10);
    assert.equal((await f.db.collection('admin_users').doc('admin').get()).data().lockedUntil, deadline);
    now += 10_000;
    assert.equal((await f.login()).status, 200);
  } finally { await f.close(); }
});

test('admin request throttling also resets after 30 seconds', async (t) => {
  const f = await fixture('limiter@example.invalid');
  let now = Date.now();
  t.mock.method(Date, 'now', () => now);
  env.nodeEnv = 'development';
  try {
    for (let i = 0; i < 10; i++) assert.equal((await f.login('wrong', 'missing@example.invalid')).status, 401);
    const blocked = await f.login('wrong', 'missing@example.invalid');
    assert.equal(blocked.status, 429);
    assert.equal(blocked.body.retryAfterSeconds, 30);
    assert.equal(blocked.retryAfter, '30');
    now += 30_000;
    assert.equal((await f.login('wrong', 'missing@example.invalid')).status, 401);
  } finally { env.nodeEnv = 'test'; await f.close(); }
});
