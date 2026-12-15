// backend/models/notificationModel.js — durable in-app notifications.
import mongoose from 'mongoose';

export const NOTIFICATION_TYPES = [
  'order',
  'payment',
  'delivery',
  'promo',
  'question',
  'price_drop',
  'back_in_stock',
  'system',
];

const notificationSchema = new mongoose.Schema(
  {
    user: { type: mongoose.Schema.Types.ObjectId, ref: 'User', required: true, index: true },
    type: { type: String, enum: NOTIFICATION_TYPES, default: 'system', index: true },
    title: { type: String, required: true, trim: true, maxlength: 150 },
    body: { type: String, trim: true, maxlength: 1000, default: '' },
    link: { type: String, trim: true, maxlength: 200, default: '' },
    isRead: { type: Boolean, default: false, index: true },
  },
  { timestamps: true },
);

/** Fire-and-forget helper — notification failures must never break the parent flow. */
export async function notifyUser(userId, type, title, body = '', link = '') {
  if (!userId) return null;
  try {
    return await mongoose.model('Notification').create({ user: userId, type, title, body, link });
  } catch (err) {
    console.error('notifyUser failed:', err.message);
    return null;
  }
}

export function serializeNotification(n) {
  const doc = typeof n.toObject === 'function' ? n.toObject() : { ...n };
  return {
    id: String(doc._id),
    type: doc.type,
    title: doc.title,
    body: doc.body || '',
    link: doc.link || '',
    isRead: Boolean(doc.isRead),
    createdAt: doc.createdAt,
  };
}

export default mongoose.models.Notification ||
  mongoose.model('Notification', notificationSchema);
