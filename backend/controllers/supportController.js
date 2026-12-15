// backend/controllers/supportController.js — support tickets with replies.
import mongoose from 'mongoose';
import SupportTicket, { serializeTicket } from '../models/supportTicketModel.js';
import { notifyUser } from '../models/notificationModel.js';
import { asyncHandler, HttpError } from '../utils/asyncHandler.js';
import { cleanString } from '../utils/validate.js';

const CATEGORIES = ['order', 'payment', 'complaint', 'refund', 'other'];
const STATUSES = ['open', 'in_progress', 'resolved', 'closed'];

const authorRoleOf = (user) =>
  user.role === 'admin' ? 'admin' : user.role === 'supplier' ? 'seller' : 'customer';

async function loadVisible(req, id) {
  if (!mongoose.isValidObjectId(id)) throw new HttpError(404, 'Ticket not found');
  const ticket = await SupportTicket.findById(id);
  if (!ticket) throw new HttpError(404, 'Ticket not found');
  if (req.user.role !== 'admin' && String(ticket.user) !== String(req.user.id)) {
    throw new HttpError(404, 'Ticket not found');
  }
  return ticket;
}

// POST /api/support (auth) { subject, category?, orderId?, message }
export const createTicket = asyncHandler(async (req, res) => {
  const subject = cleanString(req.body?.subject, { max: 150, required: true });
  const message = cleanString(req.body?.message, { max: 3000, required: true });
  if (!subject || !message) throw new HttpError(400, 'Subject and message are required');
  const category = CATEGORIES.includes(req.body?.category) ? req.body.category : 'other';

  const ticket = await SupportTicket.create({
    user: req.user.id,
    subject,
    category,
    order: mongoose.isValidObjectId(req.body?.orderId) ? req.body.orderId : null,
    replies: [{
      author: req.user.id,
      authorName: req.user.fullName || '',
      authorRole: authorRoleOf(req.user),
      message,
    }],
  });
  const populated = await SupportTicket.findById(ticket._id).populate('user', 'fullName email');
  res.status(201).json(serializeTicket(populated));
});

// GET /api/support — mine, or all for admins
export const listTickets = asyncHandler(async (req, res) => {
  const filter = req.user.role === 'admin' ? {} : { user: req.user.id };
  if (req.query.status && STATUSES.includes(req.query.status)) filter.status = req.query.status;
  const tickets = await SupportTicket.find(filter)
    .populate('user', 'fullName email')
    .sort({ updatedAt: -1 })
    .limit(100);
  res.json(tickets.map(serializeTicket));
});

// GET /api/support/:id
export const getTicket = asyncHandler(async (req, res) => {
  const ticket = await loadVisible(req, req.params.id);
  const populated = await SupportTicket.findById(ticket._id).populate('user', 'fullName email');
  res.json(serializeTicket(populated));
});

// POST /api/support/:id/replies { message }
export const replyTicket = asyncHandler(async (req, res) => {
  const ticket = await loadVisible(req, req.params.id);
  const message = cleanString(req.body?.message, { max: 3000, required: true });
  if (!message) throw new HttpError(400, 'Message is required');
  ticket.replies.push({
    author: req.user.id,
    authorName: req.user.fullName || '',
    authorRole: authorRoleOf(req.user),
    message,
  });
  if (req.user.role === 'admin' && ticket.status === 'open') ticket.status = 'in_progress';
  await ticket.save();

  if (String(ticket.user) !== String(req.user.id)) {
    await notifyUser(
      ticket.user,
      'system',
      'Support replied',
      `Re: ${ticket.subject}`,
      '/support',
    );
  }
  const populated = await SupportTicket.findById(ticket._id).populate('user', 'fullName email');
  res.json(serializeTicket(populated));
});

// PATCH /api/support/:id/status (admin) { status }
export const updateTicketStatus = asyncHandler(async (req, res) => {
  const ticket = await loadVisible(req, req.params.id);
  if (req.user.role !== 'admin') throw new HttpError(403, 'Only support staff can change ticket status');
  if (!STATUSES.includes(req.body?.status)) {
    throw new HttpError(400, `status must be one of: ${STATUSES.join(', ')}`);
  }
  ticket.status = req.body.status;
  await ticket.save();
  await notifyUser(ticket.user, 'system', `Support ticket ${ticket.status}`, ticket.subject, '/support');
  const populated = await SupportTicket.findById(ticket._id).populate('user', 'fullName email');
  res.json(serializeTicket(populated));
});
