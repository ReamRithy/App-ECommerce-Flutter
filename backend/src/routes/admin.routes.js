import { raw, Router } from 'express';
import { MAX_DISH_IMAGE_BYTES, uploadDishImage } from '../controllers/dish-image.controller.js';
import {
  adminLogin,
  adminLogout,
  createAdminCategory,
  createAdminDish,
  createAdminPromo,
  createAdminUser,
  deleteAdminCategory,
  deleteAdminDish,
  getAdminAnalytics,
  getAdminMe,
  getAdminSession,
  getAdminSettings,
  listAdminOrders,
  listAdminPromos,
  listAdminUsers,
  listAuditLogs,
  toggleAdminPromo,
  updateAdminDish,
  updateAdminOrderPayment,
  updateAdminOrderStatus,
  updateAdminSettings,
  updateAdminUserRole,
} from '../controllers/admin.controller.js';
import {
  requireAdminAuth,
  requireAdminCsrf,
  requireRole,
} from '../middleware/auth.middleware.js';
import { createRateLimiter } from '../middleware/rateLimit.middleware.js';
import { ADMIN_LOGIN_COOLDOWN_MS } from '../config/admin-auth.js';

const router = Router();

const adminLoginLimiter = createRateLimiter({
  windowMs: ADMIN_LOGIN_COOLDOWN_MS,
  max: 10,
  keyGenerator: (req) =>
    `${req.ip || 'unknown'}:${String(req.body?.email || '').trim().toLowerCase()}`,
  message: 'ព្យាយាមចូលច្រើនដងពេក។ សូមរង់ចាំ ៣០ វិនាទី រួចព្យាយាមម្ដងទៀត។',
});

// Public admin auth endpoints
router.post('/auth/login', adminLoginLimiter, adminLogin);
router.get('/auth/session', getAdminSession);

// All routes below require valid Admin JWT (HttpOnly cookie or Bearer), active status, tokenVersion & CSRF check
router.use(requireAdminAuth, requireAdminCsrf, requireRole('super_admin', 'manager', 'staff'));

router.post('/auth/logout', adminLogout);
router.get('/auth/me', getAdminMe);
router.get('/analytics', getAdminAnalytics);

// Orders (all staff can view and progress kitchen status; only manager/super_admin can mark payment)
router.get('/orders', listAdminOrders);
router.patch('/orders/:id/status', updateAdminOrderStatus);
router.patch(
  '/orders/:id/payment',
  requireRole('super_admin', 'manager'),
  updateAdminOrderPayment,
);

// Catalog (all staff can create/edit; only manager/super_admin can delete)
router.post('/dish-images', raw({ type: ['image/jpeg', 'image/png', 'image/webp', 'image/gif'], limit: MAX_DISH_IMAGE_BYTES }), uploadDishImage);
router.post('/dishes', createAdminDish);
router.put('/dishes/:id', updateAdminDish);
router.delete('/dishes/:id', requireRole('super_admin', 'manager'), deleteAdminDish);
router.post('/categories', createAdminCategory);
router.delete(
  '/categories/:id',
  requireRole('super_admin', 'manager'),
  deleteAdminCategory,
);

// Promos & Team (Manager + Super Admin; role changes are Super Admin only)
router.get('/promos', requireRole('super_admin', 'manager'), listAdminPromos);
router.post('/promos', requireRole('super_admin', 'manager'), createAdminPromo);
router.patch('/promos/:code', requireRole('super_admin', 'manager'), toggleAdminPromo);

router.get('/users', requireRole('super_admin', 'manager'), listAdminUsers);
router.post('/users', requireRole('super_admin', 'manager'), createAdminUser);
router.patch('/users/:id/role', requireRole('super_admin'), updateAdminUserRole);

// Settings & Audit Logs (Super Admin only)
router.get('/settings', requireRole('super_admin'), getAdminSettings);
router.put('/settings', requireRole('super_admin'), updateAdminSettings);
router.get('/audit-logs', requireRole('super_admin'), listAuditLogs);

export default router;
