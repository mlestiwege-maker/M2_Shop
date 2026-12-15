// backend/models/paymentTransactionModel.js — every payment attempt, auditable.
import mongoose from 'mongoose';

const paymentTransactionSchema = new mongoose.Schema(
  {
    user: { type: mongoose.Schema.Types.ObjectId, ref: 'User', required: true, index: true },
    order: { type: mongoose.Schema.Types.ObjectId, ref: 'Order', required: true, index: true },
    provider: {
      type: String,
      enum: ['cod', 'stripe', 'paynow', 'bank_transfer'],
      required: true,
      index: true,
    },
    // Channel within the provider: ecocash | onemoney | innbucks | card | cod | bank_transfer
    method: { type: String, trim: true, default: '' },
    amount: { type: Number, required: true, min: 0 },
    currency: { type: String, trim: true, uppercase: true, default: 'USD' },
    status: {
      type: String,
      enum: ['pending', 'initiated', 'paid', 'failed', 'refunded', 'cancelled'],
      default: 'pending',
      index: true,
    },
    providerRef: { type: String, trim: true, default: null, index: true },
    pollUrl: { type: String, trim: true, default: null },
    meta: { type: mongoose.Schema.Types.Mixed, default: {} },
  },
  { timestamps: true },
);

export function serializeTransaction(t) {
  const doc = typeof t.toObject === 'function' ? t.toObject() : { ...t };
  return {
    id: String(doc._id),
    order: doc.order?._id ? String(doc.order._id) : String(doc.order),
    provider: doc.provider,
    method: doc.method || '',
    amount: doc.amount,
    currency: doc.currency,
    status: doc.status,
    providerRef: doc.providerRef || null,
    createdAt: doc.createdAt,
    updatedAt: doc.updatedAt,
  };
}

export default mongoose.models.PaymentTransaction ||
  mongoose.model('PaymentTransaction', paymentTransactionSchema);
