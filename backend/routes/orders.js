// backend/routes/orders.js
import { Router } from 'express';
import auth from '../middleware/authMiddleware.js';
import { requireRole } from '../middleware/roles.js';
import { createOrder, listOrders, getOrder, updateOrderStatus } from '../controllers/orderController.js';

const router = Router();

router.post('/', auth, createOrder);
router.get('/', auth, listOrders);
router.get('/:id', auth, getOrder);
router.patch('/:id/status', auth, requireRole('supplier', 'admin'), updateOrderStatus);

export default router;
