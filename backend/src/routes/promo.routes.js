import { Router } from 'express';
import { validatePromo } from '../controllers/promo.controller.js';
import { createRateLimiter } from '../middleware/rateLimit.middleware.js';

const router = Router();

const promoLimiter = createRateLimiter({
  windowMs: 5 * 60 * 1000,
  max: 30,
  message: 'អ្នកបានសាកល្បងកូដបញ្ចុះតម្លៃញឹកញាប់ពេក សូមរង់ចាំបន្តិច',
});

router.post('/validate', promoLimiter, validatePromo);

export default router;
