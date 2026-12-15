// backend/routes/notifications.js
import { Router } from 'express';
import auth from '../middleware/authMiddleware.js';
import { requireRole } from '../middleware/roles.js';
import {
  listNotifications,
  markNotificationRead,
  markAllRead,
  broadcastNotification,
} from '../controllers/notificationController.js';

const router = Router();

router.get('/', auth, listNotifications);
router.patch('/read-all', auth, markAllRead);
router.patch('/:id/read', auth, markNotificationRead);
router.post('/broadcast', auth, requireRole('admin'), broadcastNotification);

export default router;
