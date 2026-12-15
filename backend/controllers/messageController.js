// backend/controllers/messageController.js
import Message from '../models/messageModel.js';
import { asyncHandler, HttpError } from '../utils/asyncHandler.js';
import { cleanString } from '../utils/validate.js';
import { isPrivileged } from '../middleware/roles.js';

// POST /api/messages (auth) — sender identity always comes from the token,
// never from the request body.
export const createMessage = asyncHandler(async (req, res) => {
  const receiverName = cleanString(req.body?.receiverName, { max: 80, required: true });
  const subject = cleanString(req.body?.subject, { max: 150, required: true });
  const body = cleanString(req.body?.body, { max: 3000, required: true });
  if (!receiverName || !subject || !body) {
    throw new HttpError(400, 'receiverName, subject and body are required');
  }
  const message = await Message.create({
    senderId: req.user.id,
    senderName: req.user.fullName,
    receiverName,
    subject,
    body,
  });
  res.status(201).json({ message: 'Message sent', data: message });
});

// GET /api/messages — your own sent messages, or everything for staff.
export const listMessages = asyncHandler(async (req, res) => {
  const filter = isPrivileged(req.user) ? {} : { senderId: req.user.id };
  const messages = await Message.find(filter).sort({ createdAt: -1 }).limit(200);
  res.json(messages);
});
