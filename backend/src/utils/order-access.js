import crypto from 'node:crypto';

export function orderError(status, message, code) {
  return Object.assign(new Error(message), { status, code });
}

export function hashSecret(value) {
  return crypto.createHash('sha256').update(String(value)).digest('hex');
}

export function checkoutIdentity(req) {
  const customerId = req.user?.id || 'guest';
  const guestToken = String(req.body?.guestAccessToken || req.headers['x-order-access-token'] || '');
  if (customerId === 'guest' && !/^[A-Za-z0-9_-]{32,128}$/.test(guestToken)) {
    throw orderError(403, 'A valid guest order access token is required', 'ORDER_ACCESS_REQUIRED');
  }
  return { customerId, guestTokenHash: customerId === 'guest' ? hashSecret(guestToken) : null };
}

export function checkoutOrderId(req, identity) {
  const key = String(req.headers['idempotency-key'] || req.body?.idempotencyKey || '');
  if (!/^[A-Za-z0-9_-]{16,128}$/.test(key)) {
    throw orderError(400, 'A stable Idempotency-Key (16–128 characters) is required', 'IDEMPOTENCY_KEY_REQUIRED');
  }
  const scope = identity.customerId === 'guest' ? identity.guestTokenHash : identity.customerId;
  return `PY-ORD-${hashSecret(`${scope}:${key}`).slice(0, 32).toUpperCase()}`;
}

export function canAccessOrder(record, req) {
  if (record.customer_id && record.customer_id !== 'guest') return req.user?.id === record.customer_id;
  const token = String(req.headers['x-order-access-token'] || '');
  if (!token || !record.guestAccessTokenHash) return false;
  const actual = Buffer.from(hashSecret(token));
  const expected = Buffer.from(record.guestAccessTokenHash);
  return actual.length === expected.length && crypto.timingSafeEqual(actual, expected);
}

export function publicOrder(record) {
  const { guestAccessTokenHash, requestFingerprint, ...safe } = record;
  return safe;
}
