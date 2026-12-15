// backend/routes/seller.js — seller console (own data only, enforced server-side)
import { Router } from 'express';
import auth from '../middleware/authMiddleware.js';
import { requireRole } from '../middleware/roles.js';
import {
  getSellerStats,
  listSellerOrders,
  getSellerOrder,
  updateSellerOrderStatus,
  getSellerWallet,
  listMyPayouts,
  requestPayout,
} from '../controllers/sellerController.js';

const router = Router();
router.use(auth, requireRole('supplier', 'admin'));

router.get('/stats', getSellerStats);
router.get('/orders', listSellerOrders);
router.get('/orders/:id', getSellerOrder);
router.patch('/orders/:id/status', updateSellerOrderStatus);
router.get('/wallet', getSellerWallet);
router.get('/payouts', listMyPayouts);
router.post('/payouts', requestPayout);

export default router;
