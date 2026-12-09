import crypto from 'node:crypto';
import jwt from 'jsonwebtoken';
import { env } from '../config/env.js';
import { TtlCache } from '../utils/cache.js';

export const ADMIN_COOKIE_NAME = 'phum_yeung_admin_token';
export const ADMIN_CSRF_COOKIE = 'phum_yeung_admin_csrf';

// Short-lived cache (30s) to avoid hitting Firestore on every admin request while
// still enforcing near-real-time revocation when invalidated on logout/suspend/role change.
export const adminSessionCache = new TtlCache(30 * 1000);

export function parseCookies(cookieHeader = '') {
  const result = {};
  if (!cookieHeader || typeof cookieHeader !== 'string') return result;
  for (const part of cookieHeader.split(';')) {
    const idx = part.indexOf('=');
    if (idx <= 0) continue;
    const key = part.slice(0, idx).trim();
    const val = part.slice(idx + 1).trim();
    try {
      result[key] = decodeURIComponent(val);
    } catch {
      result[key] = val;
    }
  }
  return result;
}

function timingSafeEquals(a, b) {
  const bufA = Buffer.from(String(a || ''), 'utf8');
  const bufB = Buffer.from(String(b || ''), 'utf8');
  if (bufA.length !== bufB.length || bufA.length === 0) return false;
  return crypto.timingSafeEqual(bufA, bufB);
}

/**
 * Verifies Bearer JWT token issued at customer login/OTP verification.
 */
export function requireAuth(req, res, next) {
  const authHeader = req.headers.authorization || '';
  if (!authHeader.startsWith('Bearer ')) {
    return res.status(401).json({
      success: false,
      message: 'Unauthorized: missing Bearer token',
    });
  }

  const token = authHeader.slice(7).trim();
  try {
    const decoded = jwt.verify(token, env.jwtSecret);
    req.user = decoded;
    return next();
  } catch {
    return res.status(401).json({
      success: false,
      message: 'Unauthorized: invalid or expired token',
    });
  }
}

/**
 * Decodes Bearer JWT if present without rejecting guest requests.
 */
export function optionalAuth(req, _res, next) {
  const authHeader = req.headers.authorization || '';
  if (authHeader.startsWith('Bearer ')) {
    const token = authHeader.slice(7).trim();
    if (token) {
      try {
        req.user = jwt.verify(token, env.jwtSecret);
      } catch {
        // Ignore invalid/expired token for optional auth endpoints
      }
    }
  }
  return next();
}

/**
 * Verifies Admin JWT from HttpOnly cookie (or Bearer header for API tools),
 * enforces `isAdmin === true`, and checks Firestore `status` + `tokenVersion`
 * for instant session revocation.
 */
export async function requireAdminAuth(req, res, next) {
  const cookies = parseCookies(req.headers.cookie || '');
  let token = cookies[ADMIN_COOKIE_NAME] || '';
  let fromCookie = Boolean(token);

  if (!token) {
    const authHeader = req.headers.authorization || '';
    if (authHeader.startsWith('Bearer ')) {
      token = authHeader.slice(7).trim();
      fromCookie = false;
    }
  }

  if (!token) {
    return res.status(401).json({
      success: false,
      message: 'Unauthorized: admin authentication required',
    });
  }

  let decoded;
  try {
    decoded = jwt.verify(token, env.adminJwtSecret);
  } catch {
    return res.status(401).json({
      success: false,
      message: 'Unauthorized: invalid or expired admin session',
    });
  }

  if (!decoded?.id || decoded?.isAdmin !== true) {
    return res.status(403).json({
      success: false,
      message: 'Forbidden: admin token claim required',
    });
  }

  try {
    const cacheKey = `admin:${decoded.id}`;
    let adminRecord = adminSessionCache.get(cacheKey);
    if (!adminRecord) {
      const db = req.app.locals.getDb();
      const doc = await db.collection('admin_users').doc(String(decoded.id)).get();
      if (!doc.exists) {
        return res.status(401).json({
          success: false,
          message: 'Unauthorized: admin account no longer exists',
        });
      }
      adminRecord = { id: doc.id, ...doc.data() };
      adminSessionCache.set(cacheKey, adminRecord);
    }

    if (adminRecord.status === 'suspended') {
      return res.status(403).json({
        success: false,
        message: 'Forbidden: account suspended',
      });
    }

    const currentVersion = Number(adminRecord.tokenVersion) || 1;
    if (Number(decoded.tv) !== currentVersion) {
      return res.status(401).json({
        success: false,
        message: 'Unauthorized: session has been revoked',
      });
    }

    req.user = {
      id: adminRecord.id,
      email: adminRecord.email,
      role: adminRecord.role,
      isAdmin: true,
      tokenVersion: currentVersion,
    };
    req.authFromCookie = fromCookie;
    return next();
  } catch (err) {
    return next(err);
  }
}

/**
 * Double-submit CSRF protection for cookie-authenticated mutating requests.
 */
export function requireAdminCsrf(req, res, next) {
  if (['GET', 'HEAD', 'OPTIONS'].includes(req.method)) {
    return next();
  }
  if (!req.authFromCookie) {
    return next();
  }

  const cookies = parseCookies(req.headers.cookie || '');
  const cookieToken = cookies[ADMIN_CSRF_COOKIE] || '';
  const headerToken = String(req.headers['x-csrf-token'] || '');

  if (!timingSafeEquals(cookieToken, headerToken)) {
    return res.status(403).json({
      success: false,
      message: 'Forbidden: invalid CSRF token',
    });
  }

  return next();
}

/**
 * Enforces Role-Based Access Control (RBAC) for admin routes.
 */
export function requireRole(...allowedRoles) {
  return (req, res, next) => {
    const role = req.user?.role;
    if (!role || !allowedRoles.includes(role)) {
      return res.status(403).json({
        success: false,
        message: 'Forbidden: insufficient role permissions',
      });
    }
    return next();
  };
}
