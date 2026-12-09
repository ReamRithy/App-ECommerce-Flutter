import { Router } from 'express';
import {
  createOrder,
  getMyOrders,
  getOrderById,
} from '../controllers/order.controller.js';
import { optionalAuth, requireAuth } from '../middleware/auth.middleware.js';
import { createRateLimiter } from '../middleware/rateLimit.middleware.js';

const router = Router();

const orderCreateLimiter = createRateLimiter({
  windowMs: 15 * 60 * 1000,
  max: 30,
  message: 'អ្នកបានបង្កើតការកុម្ម៉ង់ញឹកញាប់ពេក សូមរង់ចាំបន្តិច',
});

router.post('/', orderCreateLimiter, optionalAuth, createOrder);
router.get('/my-orders', requireAuth, getMyOrders);
router.get('/:id', optionalAuth, getOrderById);

export default router;
