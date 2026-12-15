// backend/routes/support.js — support tickets
import { Router } from 'express';
import auth from '../middleware/authMiddleware.js';
import { requireRole } from '../middleware/roles.js';
import {
  createTicket,
  listTickets,
  getTicket,
  replyTicket,
  updateTicketStatus,
} from '../controllers/supportController.js';

const router = Router();

router.post('/', auth, createTicket);
router.get('/', auth, listTickets);
router.get('/:id', auth, getTicket);
router.post('/:id/replies', auth, replyTicket);
router.patch('/:id/status', auth, requireRole('admin'), updateTicketStatus);

export default router;
