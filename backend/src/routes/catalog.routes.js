import { Router } from 'express';
import {
  getCategories,
  getDishById,
  getDishes,
} from '../controllers/catalog.controller.js';

const router = Router();

router.get('/categories', getCategories);
router.get('/dishes', getDishes);
router.get('/dishes/:id', getDishById);
router.get('/products', getDishes);
router.get('/products/:id', getDishById);

export default router;
