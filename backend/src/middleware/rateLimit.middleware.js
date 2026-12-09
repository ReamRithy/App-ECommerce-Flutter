import { env } from '../config/env.js';

/**
 * Lightweight sliding-window in-memory rate limiter with automatic stale-entry cleanup.
 */
export function createRateLimiter({
  windowMs = 15 * 60 * 1000,
  max = 20,
  message = 'អ្នកបានស្នើសុំច្រើនដងពេក សូមរង់ចាំបន្តិចសិន',
  keyGenerator = (req) => req.ip || 'unknown',
} = {}) {
  const hits = new Map();

  return function rateLimiter(req, res, next) {
    // Allow automated Node contract tests to override/disable via test header or NODE_ENV=test
    if (env.nodeEnv === 'test') {
      return next();
    }

    const now = Date.now();
    const key = String(keyGenerator(req));
    let entry = hits.get(key);

    if (!entry || now >= entry.resetAt) {
      entry = { count: 1, resetAt: now + windowMs };
      hits.set(key, entry);
      if (hits.size > 5000) {
        for (const [k, v] of hits.entries()) {
          if (now >= v.resetAt) hits.delete(k);
        }
      }
      return next();
    }

    entry.count += 1;
    if (entry.count > max) {
      const retryAfterSec = Math.max(1, Math.ceil((entry.resetAt - now) / 1000));
      res.setHeader('Retry-After', String(retryAfterSec));
      return res.status(429).json({
        success: false,
        message,
        retryAfterSeconds: retryAfterSec,
      });
    }

    return next();
  };
}
