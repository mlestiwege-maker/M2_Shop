// backend/routes/categories.js
import { Router } from 'express';
import auth from '../middleware/authMiddleware.js';
import { requireRole } from '../middleware/roles.js';
import { listCategories, createCategory } from '../controllers/categoryController.js';

const router = Router();

router.get('/', listCategories);
router.post('/', auth, requireRole('admin'), createCategory);

export default router;
