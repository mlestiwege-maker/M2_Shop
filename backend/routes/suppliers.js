// backend/routes/suppliers.js
import { Router } from 'express';
import auth from '../middleware/authMiddleware.js';
import { requireRole } from '../middleware/roles.js';
import { listSuppliers, createSupplier } from '../controllers/supplierController.js';

const router = Router();

router.get('/', listSuppliers);
router.post('/', auth, requireRole('admin'), createSupplier);

export default router;
