// backend/routes/rfqs.js
import { Router } from 'express';
import auth from '../middleware/authMiddleware.js';
import { requireRole } from '../middleware/roles.js';
import { createRfq, listRfqs } from '../controllers/rfqController.js';

const router = Router();

router.post('/', createRfq);
router.get('/', auth, requireRole('supplier', 'admin'), listRfqs);

export default router;
