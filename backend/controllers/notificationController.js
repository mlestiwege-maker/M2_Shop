// backend/controllers/notificationController.js
import mongoose from 'mongoose';
import Notification, { serializeNotification } from '../models/notificationModel.js';
import User from '../models/userModel.js';
import { asyncHandler, HttpError } from '../utils/asyncHandler.js';
import { cleanString } from '../utils/validate.js';
import { logAudit } from '../models/auditLogModel.js';

// GET /api/notifications — mine, newest first (unread flagged)
export const listNotifications = asyncHandler(async (req, res) => {
  const notifications = await Notification.find({ user: req.user.id })
    .sort({ isRead: 1, createdAt: -1 })
    .limit(100);
  res.json(notifications.map(serializeNotification));
});

// PATCH /api/notifications/:id/read
export const markNotificationRead = asyncHandler(async (req, res) => {
  if (!mongoose.isValidObjectId(req.params.id)) throw new HttpError(404, 'Notification not found');
  const updated = await Notification.findOneAndUpdate(
    { _id: req.params.id, user: req.user.id },
    { isRead: true },
    { new: true },
  );
  if (!updated) throw new HttpError(404, 'Notification not found');
  res.json(serializeNotification(updated));
});

// PATCH /api/notifications/read-all
export const markAllRead = asyncHandler(async (req, res) => {
  await Notification.updateMany({ user: req.user.id, isRead: false }, { isRead: true });
  res.json({ message: 'All notifications marked read' });
});

// POST /api/notifications/broadcast (admin) { title, body }
export const broadcastNotification = asyncHandler(async (req, res) => {
  const title = cleanString(req.body?.title, { max: 150, required: true });
  const body = cleanString(req.body?.body, { max: 1000 });
  if (!title) throw new HttpError(400, 'Title is required');
  const recipients = await User.find().select('_id');
  if (recipients.length) {
    // eslint-disable-next-line no-await-in-loop
    await Notification.insertMany(
      recipients.map((u) => ({ user: u._id, type: 'promo', title, body })),
    );
  }
  await logAudit(req, 'notification.broadcast', 'notification', '', { title, recipients: recipients.length });
  res.status(201).json({ message: 'Announcement sent', recipients: recipients.length });
});
