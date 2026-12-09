import { Router } from 'express';
import {
  checkBakongPayment,
  generateBakongKhqr,
} from '../controllers/payment.controller.js';
import { createRateLimiter } from '../middleware/rateLimit.middleware.js';

const router = Router();

const paymentLimiter = createRateLimiter({
  windowMs: 5 * 60 * 1000,
  max: 120,
  message: 'ការស្នើសុំពិនិត្យការទូទាត់ញឹកញាប់ពេក សូមរង់ចាំបន្តិច',
});

router.post('/generate', paymentLimiter, generateBakongKhqr);
router.post('/check-md5', paymentLimiter, checkBakongPayment);

export default router;
