// backend/routes/admin.js — dashboard APIs (admin role only)
import { Router } from 'express';
import auth from '../middleware/authMiddleware.js';
import { requireRole } from '../middleware/roles.js';
import {
  getStats,
  listUsers,
  setUserRole,
  listAllReviews,
  deleteReviewAdmin,
  listAuditLog,
  listStoresAdmin,
  setStoreStatus,
  listCommissions,
  listPayoutsAdmin,
  processPayout,
} from '../controllers/adminController.js';

const router = Router();
router.use(auth, requireRole('admin'));

router.get('/stats', getStats);
router.get('/users', listUsers);
router.patch('/users/:id/role', setUserRole);
router.get('/reviews', listAllReviews);
router.delete('/reviews/:id', deleteReviewAdmin);
router.get('/audit', listAuditLog);
router.get('/stores', listStoresAdmin);
router.patch('/stores/:id', setStoreStatus);
router.get('/commissions', listCommissions);
router.get('/payouts', listPayoutsAdmin);
router.patch('/payouts/:id', processPayout);

export default router;
