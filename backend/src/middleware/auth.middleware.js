import jwt from 'jsonwebtoken';
import { env } from '../config/env.js';

/**
 * Verifies Bearer JWT token issued at login/OTP verification.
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
