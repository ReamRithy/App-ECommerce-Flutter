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

const router = Router();

router.post('/register', registerCustomer);
router.post('/verify', verifyCustomerOtp);
router.post('/resend', resendCustomerOtp);
router.post('/login', loginCustomer);
router.get('/me', requireAuth, getCustomerMe);
router.put('/profile', requireAuth, updateCustomerProfile);

export default router;
