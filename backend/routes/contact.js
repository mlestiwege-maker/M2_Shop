// backend/routes/contact.js
import { Router } from 'express';
import auth from '../middleware/authMiddleware.js';
import { requireRole } from '../middleware/roles.js';
import { createContact, listContacts } from '../controllers/contactController.js';

const router = Router();

router.post('/', createContact);
router.get('/', auth, requireRole('admin'), listContacts);

export default router;
