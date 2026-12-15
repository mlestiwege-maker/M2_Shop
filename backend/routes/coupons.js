// backend/routes/coupons.js
import { Router } from 'express';
import auth from '../middleware/authMiddleware.js';
import { requireRole } from '../middleware/roles.js';
import { quoteCoupon, listCoupons, listActiveCoupons, createCoupon } from '../controllers/couponController.js';

const router = Router();

router.post('/quote', auth, quoteCoupon);
router.get('/active', auth, listActiveCoupons);
router.get('/', auth, requireRole('admin'), listCoupons);
router.post('/', auth, requireRole('admin'), createCoupon);

export default router;
