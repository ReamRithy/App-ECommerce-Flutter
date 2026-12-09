import { Router } from 'express';
import {
  getCustomerMe,
  loginCustomer,
  registerCustomer,
  resendCustomerOtp,
  updateCustomerProfile,
  verifyCustomerOtp,
} from '../controllers/auth.controller.js';
import { requireAuth } from '../middleware/auth.middleware.js';
import { createRateLimiter } from '../middleware/rateLimit.middleware.js';

const router = Router();

const authLimiter = createRateLimiter({
  windowMs: 15 * 60 * 1000,
  max: 15,
  message: 'អ្នកបានព្យាយាមច្រើនដងពេក សូមរង់ចាំ ១៥ នាទីសិន',
});

const resendOtpLimiter = createRateLimiter({
  windowMs: 60 * 1000,
  max: 2,
  keyGenerator: (req) => `${req.ip || 'unknown'}:${String(req.body?.email || '').trim().toLowerCase()}`,
  message: 'សូមរង់ចាំ ១ នាទីមុននឹងស្នើសុំលេខកូដថ្មីម្តងទៀត',
});

router.post('/register', authLimiter, registerCustomer);
router.post('/verify', authLimiter, verifyCustomerOtp);
router.post('/resend', resendOtpLimiter, resendCustomerOtp);
router.post('/login', authLimiter, loginCustomer);
router.get('/me', requireAuth, getCustomerMe);
router.put('/profile', requireAuth, updateCustomerProfile);

export default router;
