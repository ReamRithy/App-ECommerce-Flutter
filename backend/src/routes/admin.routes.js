import { Router } from 'express';
import {
  adminLogin,
  createAdminCategory,
  createAdminDish,
  createAdminPromo,
  createAdminUser,
  deleteAdminCategory,
  deleteAdminDish,
  getAdminAnalytics,
  getAdminMe,
  getAdminSettings,
  listAdminOrders,
  listAdminPromos,
  listAdminUsers,
  toggleAdminPromo,
  updateAdminDish,
  updateAdminOrderPayment,
  updateAdminOrderStatus,
  updateAdminSettings,
  updateAdminUserRole,
} from '../controllers/admin.controller.js';
import { requireAuth, requireRole } from '../middleware/auth.middleware.js';
import { createRateLimiter } from '../middleware/rateLimit.middleware.js';

const router = Router();

const adminLoginLimiter = createRateLimiter({
  windowMs: 15 * 60 * 1000,
  max: 30,
  message: 'Too many login attempts. Please wait a few minutes.',
});

// Public admin auth endpoint
router.post('/auth/login', adminLoginLimiter, adminLogin);

// All routes below require valid Admin JWT
router.use(requireAuth, requireRole('super_admin', 'manager', 'staff'));

router.get('/auth/me', getAdminMe);
router.get('/analytics', getAdminAnalytics);

// Orders (all admin roles)
router.get('/orders', listAdminOrders);
router.patch('/orders/:id/status', updateAdminOrderStatus);
router.patch('/orders/:id/payment', updateAdminOrderPayment);

// Catalog (all admin roles)
router.post('/dishes', createAdminDish);
router.put('/dishes/:id', updateAdminDish);
router.delete('/dishes/:id', deleteAdminDish);
router.post('/categories', createAdminCategory);
router.delete('/categories/:id', deleteAdminCategory);

// Promos & Team (Manager + Super Admin)
router.get('/promos', requireRole('super_admin', 'manager'), listAdminPromos);
router.post('/promos', requireRole('super_admin', 'manager'), createAdminPromo);
router.patch('/promos/:code', requireRole('super_admin', 'manager'), toggleAdminPromo);

router.get('/users', requireRole('super_admin', 'manager'), listAdminUsers);
router.post('/users', requireRole('super_admin', 'manager'), createAdminUser);
router.patch('/users/:id/role', requireRole('super_admin'), updateAdminUserRole);

// Settings (Get: all admins, Update: Super Admin only)
router.get('/settings', getAdminSettings);
router.put('/settings', requireRole('super_admin'), updateAdminSettings);

export default router;
