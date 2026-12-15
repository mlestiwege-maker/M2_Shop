// backend/routes/coupons.js
import { Router } from 'express';
import auth from '../middleware/authMiddleware.js';
import { requireRole } from '../middleware/roles.js';
import { quoteCoupon, listCoupons, createCoupon } from '../controllers/couponController.js';

const router = Router();

router.post('/quote', auth, quoteCoupon);
router.get('/', auth, requireRole('admin'), listCoupons);
router.post('/', auth, requireRole('admin'), createCoupon);

export default router;
