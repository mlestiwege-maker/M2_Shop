// backend/routes/deliveries.js — courier assignments
import { Router } from 'express';
import auth from '../middleware/authMiddleware.js';
import { requireRole } from '../middleware/roles.js';
import {
  listDeliveries,
  assignDelivery,
  updateDeliveryStatus,
} from '../controllers/deliveryController.js';

const router = Router();

router.get('/', auth, listDeliveries);
router.patch('/:id/assign', auth, requireRole('admin', 'supplier'), assignDelivery);
router.patch('/:id/status', auth, updateDeliveryStatus);

export default router;
