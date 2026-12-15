// backend/routes/messages.js
import { Router } from 'express';
import auth from '../middleware/authMiddleware.js';
import { createMessage, listMessages } from '../controllers/messageController.js';

const router = Router();

router.post('/', auth, createMessage);
router.get('/', auth, listMessages);

export default router;
