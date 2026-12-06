import { Router } from 'express';
import {
  checkBakongPayment,
  generateBakongKhqr,
} from '../controllers/payment.controller.js';

const router = Router();

router.post('/generate', generateBakongKhqr);
router.post('/check-md5', checkBakongPayment);

export default router;
