import assert from 'node:assert/strict';
import { mkdtemp, readdir, rm } from 'node:fs/promises';
import os from 'node:os';
import path from 'node:path';
import test from 'node:test';
import jwt from 'jsonwebtoken';
import { createApp } from '../src/app.js';
import { env } from '../src/config/env.js';
import { MAX_DISH_IMAGE_BYTES } from '../src/controllers/dish-image.controller.js';
import { ADMIN_COOKIE_NAME, ADMIN_CSRF_COOKIE, adminSessionCache } from '../src/middleware/auth.middleware.js';
import { catalogCache } from '../src/utils/cache.js';
import { createMockFirestore } from './helpers/firestore.js';

env.nodeEnv = 'test';

test('admin uploads persist as public images, validate input and work with stock-free dish CRUD', async () => {
  catalogCache.invalidate();
  adminSessionCache.invalidate();
  const imageDirectory = await mkdtemp(path.join(os.tmpdir(), 'dish-images-'));
  const db = createMockFirestore({
    categories: { food: { name_en: 'Food', name_km: 'Food' } },
    admin_users: { uploader: { role: 'staff', status: 'active', tokenVersion: 1 } },
  });
  const server = createApp({ dbProvider: () => db, imageDirectory }).listen(0, '127.0.0.1');
  await new Promise((resolve) => server.once('listening', resolve));
  const base = `http://127.0.0.1:${server.address().port}`;
  const token = jwt.sign({ id: 'uploader', isAdmin: true, tv: 1 }, env.adminJwtSecret);
  const session = {
    Cookie: `${ADMIN_COOKIE_NAME}=${token}; ${ADMIN_CSRF_COOKIE}=test-csrf`,
    'X-CSRF-Token': 'test-csrf',
  };
  const image = Buffer.from('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=', 'base64');
  const upload = (body, headers = session, type = 'image/png') => fetch(`${base}/api/admin/dish-images`, {
    method: 'POST', headers: { ...headers, 'Content-Type': type }, body,
  });
  try {
    assert.equal((await upload(image, {})).status, 401);
    assert.equal((await upload(image, { Cookie: session.Cookie })).status, 403);
    assert.equal((await upload(Buffer.from('<script>invalid image</script>'))).status, 400);
    assert.equal((await upload(Buffer.alloc(0))).status, 400);
    assert.equal((await upload(Buffer.from('<svg></svg>'), session, 'image/svg+xml')).status, 400);
    assert.equal((await upload(Buffer.alloc(MAX_DISH_IMAGE_BYTES + 1))).status, 413);
    const uploaded = await upload(image);
    assert.equal(uploaded.status, 201);
    const { data: { url } } = await uploaded.json();
    assert.match(url, /^\/images\/uploads\/[a-f0-9]{64}\.png$/);
    const publicImage = await fetch(`${base}${url}`);
    assert.equal(publicImage.status, 200);
    assert.equal(publicImage.headers.get('content-type'), 'image/png');
    assert.deepEqual(Buffer.from(await publicImage.arrayBuffer()), image);
    assert.equal((await upload(image)).status, 201);
    assert.equal((await readdir(path.join(imageDirectory, 'uploads'))).length, 1);

    const created = await fetch(`${base}/api/admin/dishes`, {
      method: 'POST', headers: { ...session, 'Content-Type': 'application/json' },
      body: JSON.stringify({ name_km: 'ម្ហូប', name_en: 'Meal', price: 5, category_id: 'food', images: [url], featured: true }),
    });
    assert.equal(created.status, 201);
    const { data: dish } = await created.json();
    assert.equal(dish.stock, undefined);
    assert.deepEqual(dish.images, [url]);
    const updated = await fetch(`${base}/api/admin/dishes/${dish.id}`, {
      method: 'PUT', headers: { ...session, 'Content-Type': 'application/json' },
      body: JSON.stringify({ name_en: 'Updated meal', images: [url] }),
    });
    assert.equal(updated.status, 200);
    const menu = await (await fetch(`${base}/api/dishes`)).json();
    assert.equal(menu.data[0].name_en, 'Updated meal');
    assert.deepEqual(menu.data[0].images, [url]);
  } finally {
    await new Promise((resolve) => server.close(resolve));
    await rm(imageDirectory, { recursive: true, force: true });
  }
});
