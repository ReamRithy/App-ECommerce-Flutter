# Phum Yeung Backend (100% Free Tier: Node.js + Firebase Cloud Firestore Spark Plan)

This backend powers the existing **Phum Yeung Restaurant** Flutter app using **Node.js (Express)** and **Firebase Cloud Firestore** on the **100% FREE Spark Plan** (no credit card required, no Firebase Blaze Plan needed).

## Why this setup is 100% Free
- **Cloud Firestore (Firebase Spark Plan):** Free forever (1 GiB storage, 50,000 reads/day, 20,000 writes/day).
- **In-Memory 5-Min Cache:** `categories` and `dishes` are cached in RAM (`src/utils/cache.js`) so repeated browsing uses almost zero Firestore reads.
- **No Blaze Plan Required:** We avoid Firebase Cloud Functions and Firebase Storage. Dish images are served from `public/images/` or free HTTPS image URLs, and NBC Bakong calls run from this Node.js server.
- **Free Hosting:** Deploy on [Render.com](https://render.com) Free Web Service or [Koyeb](https://www.koyeb.com) Free Tier.

## Step 1: Create a Free Firebase Project (No Credit Card)
1. Go to [Firebase Console](https://console.firebase.google.com/) and create a project (Spark Plan = Free).
2. Open **Build -> Firestore Database -> Create database** -> choose **Production mode** and a nearby region (e.g. `asia-southeast1`).
3. Open **Project Settings (gear icon) -> Service Accounts -> Generate new private key**.
4. Save the downloaded JSON file as `backend/serviceAccountKey.json` (already ignored by `.gitignore`).

## Step 2: Configure & Seed Firestore Locally
```bash
cd backend
cp .env.example .env
npm install
npm run seed
npm run dev
```
Test health check: `http://localhost:5000/api/health` -> `{"ok":true,"db":"firestore"}`

## Step 3: Deploy Free on Render.com (No Credit Card)
1. Push your repo to GitHub.
2. On Render.com, create a **New Web Service** -> select `backend` as Root Directory:
   - Build Command: `npm install`
   - Start Command: `npm start`
   - Plan: **Free**
3. Add Environment Variables in Render:
   - `NODE_ENV=production`
   - `JWT_SECRET=<your-long-random-secret>`
   - `FIREBASE_SERVICE_ACCOUNT_JSON=<paste single-line contents of serviceAccountKey.json>`
   - `BAKONG_ACCOUNT_ID=<your-bakong-id>`
   - `BAKONG_MERCHANT_NAME=Phum Yeung Restaurant`
   - `BAKONG_TOKEN=<optional-nbc-bakong-token>`

## Step 4: Connect Your Flutter App
Open `flutter_app/lib/core/config/app_config.dart` and update `cloudApiBaseUrl`:
```dart
static const String cloudApiBaseUrl = 'https://<your-render-service>.onrender.com/api';
// Or for local Android emulator testing:
// static const String cloudApiBaseUrl = 'http://10.0.2.2:5000/api';
```

## Available API Endpoints (`/api/...`)

### Checkout security

- Send a random, stable `Idempotency-Key` (16–128 URL-safe characters) to
  `/payments/bakong/generate` and `/orders`. Reuse it for retries of that checkout;
  a different request body with the same key returns `409`.
- Guest clients generate a separate cryptographically random `guestAccessToken`
  (at least 32 URL-safe characters) and send it in the generate/order body.
  Keep it privately with the local order. Send `X-Order-Access-Token` to verify
  the payment or fetch `/orders/:id`. An order ID alone never grants access.
- Authenticated customers use their Bearer token for all checkout requests.
  Verified payments are bound to that customer/guest and that checkout.
- Payment references and the order are committed atomically. Failed validation
  does not consume payment. Retries return the original order. Menu dishes have
  no stock limits. Completed/cancelled orders cannot be reopened.
- Legacy guest orders without an access token are visible only through the
  authenticated admin API; their public detail endpoint is intentionally closed.

### Admin credentials

Set distinct `SEED_SUPER_ADMIN_PASSWORD`, `SEED_MANAGER_PASSWORD` and
`SEED_STAFF_PASSWORD` values before creating missing seeded admin accounts.
Passwords require 14–128 characters with uppercase, lowercase, number and symbol.
Seeding preserves all existing admin passwords, roles and session versions.

Run `npm run rotate-demo-passwords -- --apply` to replace only old demo passwords.
Each affected account receives a different generated password, saved locally in
`backend/.local/admin-credentials-*.json` (ignored by Git). Old sessions are
revoked. Keep this credential file private.

### Endpoints

Dish images can be uploaded with `POST /api/admin/dish-images` (admin session and
CSRF required), sending the image bytes with their image Content-Type. JPG, PNG,
WebP and GIF files up to 5 MB are supported. The returned `/images/uploads/...`
URL can be saved in a dish's `images` array. Files are stored in
`backend/public/images/uploads`; keep this directory on persistent storage in
hosted deployments and route `/images` to the backend alongside `/api`.

- `GET /api/health`
- `POST /api/auth/customer/register`
- `POST /api/auth/customer/verify`
- `POST /api/auth/customer/resend`
- `POST /api/auth/customer/login`
- `PUT /api/auth/customer/profile` *(Bearer JWT)*
- `GET /api/categories`
- `GET /api/dishes` *(supports `limit`, `cursor`, `category_id`, `search`, `featured`)*
- `GET /api/dishes/:id`
- `POST /api/promos/validate`
- `POST /api/payments/bakong/generate`
- `POST /api/payments/bakong/check-md5`
- `POST /api/orders`
- `GET /api/orders/my-orders` *(Bearer JWT)*
- `GET /api/orders/:id`
