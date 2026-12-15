// backend/routes/settings.js
import { Router } from 'express';
import auth from '../middleware/authMiddleware.js';
import { requireRole } from '../middleware/roles.js';
import { getSettings, updateSettings } from '../controllers/settingsController.js';

const router = Router();

router.get('/', getSettings);
router.patch('/', auth, requireRole('admin'), updateSettings);

export default router;
