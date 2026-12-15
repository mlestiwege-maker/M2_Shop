// backend/models/deliveryModel.js — courier assignments for seller orders.
import mongoose from 'mongoose';

const deliverySchema = new mongoose.Schema(
  {
    sellerOrder: { type: mongoose.Schema.Types.ObjectId, ref: 'SellerOrder', required: true, unique: true, index: true },
    customerOrder: { type: mongoose.Schema.Types.ObjectId, ref: 'Order', required: true, index: true },
    store: { type: mongoose.Schema.Types.ObjectId, ref: 'Store', default: null },
    seller: { type: mongoose.Schema.Types.ObjectId, ref: 'User', required: true, index: true },
    courier: { type: mongoose.Schema.Types.ObjectId, ref: 'User', default: null, index: true },
    status: {
      type: String,
      enum: ['unassigned', 'assigned', 'picked_up', 'delivered', 'failed'],
      default: 'unassigned',
      index: true,
    },
    notes: { type: String, trim: true, maxlength: 500, default: '' },
    pickedUpAt: { type: Date, default: null },
    deliveredAt: { type: Date, default: null },
  },
  { timestamps: true },
);

export function serializeDelivery(d) {
  const doc = typeof d.toObject === 'function' ? d.toObject() : { ...d };
  const person = (v) =>
    v && typeof v === 'object' && v._id
      ? { id: String(v._id), fullName: v.fullName || null, email: v.email || null }
      : v
        ? String(v)
        : null;
  return {
    id: String(doc._id),
    sellerOrder: doc.sellerOrder?._id ? String(doc.sellerOrder._id) : String(doc.sellerOrder),
    customerOrder: doc.customerOrder?._id ? String(doc.customerOrder._id) : String(doc.customerOrder),
    store: doc.store?._id ? String(doc.store._id) : doc.store ? String(doc.store) : null,
    seller: person(doc.seller),
    courier: person(doc.courier),
    status: doc.status,
    notes: doc.notes || '',
    pickedUpAt: doc.pickedUpAt || null,
    deliveredAt: doc.deliveredAt || null,
    createdAt: doc.createdAt,
  };
}

export default mongoose.models.Delivery || mongoose.model('Delivery', deliverySchema);
