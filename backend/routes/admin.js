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
} from '../controllers/adminController.js';

const router = Router();
router.use(auth, requireRole('admin'));

router.get('/stats', getStats);
router.get('/users', listUsers);
router.patch('/users/:id/role', setUserRole);
router.get('/reviews', listAllReviews);
router.delete('/reviews/:id', deleteReviewAdmin);
router.get('/audit', listAuditLog);

export default router;
