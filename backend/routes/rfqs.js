// backend/routes/rfqs.js
import { Router } from 'express';
import auth from '../middleware/authMiddleware.js';
import optionalAuth from '../middleware/optionalAuth.js';
import { createRfq, listRfqs } from '../controllers/rfqController.js';

const router = Router();

router.post('/', optionalAuth, createRfq);
router.get('/', auth, listRfqs);

export default router;
