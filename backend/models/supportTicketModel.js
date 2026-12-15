// backend/models/supportTicketModel.js — customer support cases with replies.
import mongoose from 'mongoose';

const replySchema = new mongoose.Schema(
  {
    author: { type: mongoose.Schema.Types.ObjectId, ref: 'User', required: true },
    authorName: { type: String, trim: true, default: '' },
    authorRole: { type: String, trim: true, default: 'customer' },
    message: { type: String, required: true, trim: true, maxlength: 3000 },
  },
  { timestamps: { createdAt: true, updatedAt: false } },
);

const supportTicketSchema = new mongoose.Schema(
  {
    user: { type: mongoose.Schema.Types.ObjectId, ref: 'User', required: true, index: true },
    subject: { type: String, required: true, trim: true, maxlength: 150 },
    category: {
      type: String,
      enum: ['order', 'payment', 'complaint', 'refund', 'other'],
      default: 'other',
      index: true,
    },
    order: { type: mongoose.Schema.Types.ObjectId, ref: 'Order', default: null },
    status: {
      type: String,
      enum: ['open', 'in_progress', 'resolved', 'closed'],
      default: 'open',
      index: true,
    },
    replies: { type: [replySchema], default: [] },
  },
  { timestamps: true },
);

export function serializeTicket(t) {
  const doc = typeof t.toObject === 'function' ? t.toObject() : { ...t };
  return {
    id: String(doc._id),
    user: doc.user?._id
      ? { id: String(doc.user._id), fullName: doc.user.fullName || null, email: doc.user.email || null }
      : { id: String(doc.user), fullName: null, email: null },
    subject: doc.subject,
    category: doc.category,
    order: doc.order?._id ? String(doc.order._id) : doc.order ? String(doc.order) : null,
    status: doc.status,
    replies: (doc.replies || []).map((r) => ({
      id: String(r._id),
      authorName: r.authorName || '',
      authorRole: r.authorRole || '',
      message: r.message,
      createdAt: r.createdAt,
    })),
    createdAt: doc.createdAt,
    updatedAt: doc.updatedAt,
  };
}

export default mongoose.models.SupportTicket ||
  mongoose.model('SupportTicket', supportTicketSchema);
