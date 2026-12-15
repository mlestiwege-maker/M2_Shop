// backend/models/sellerOrderModel.js — one customer's order split per seller.
import mongoose from 'mongoose';

export const SELLER_ORDER_STATUSES = ['confirmed', 'packed', 'shipped', 'delivered', 'cancelled'];

const sellerOrderItemSchema = new mongoose.Schema(
  {
    product: { type: mongoose.Schema.Types.ObjectId, ref: 'Product', required: true },
    name: { type: String, required: true },
    imageUrl: { type: String, default: null },
    variantLabel: { type: String, trim: true, maxlength: 200, default: '' },
    priceAtPurchase: { type: Number, required: true, min: 0 },
    quantity: { type: Number, required: true, min: 1 },
  },
  { _id: false },
);

const sellerOrderSchema = new mongoose.Schema(
  {
    customerOrder: { type: mongoose.Schema.Types.ObjectId, ref: 'Order', required: true, index: true },
    store: { type: mongoose.Schema.Types.ObjectId, ref: 'Store', default: null, index: true },
    storeName: { type: String, trim: true, default: 'M2 Official' },
    seller: { type: mongoose.Schema.Types.ObjectId, ref: 'User', required: true, index: true },
    buyer: { type: mongoose.Schema.Types.ObjectId, ref: 'User', required: true, index: true },
    items: { type: [sellerOrderItemSchema], required: true },
    grossSubtotal: { type: Number, required: true, min: 0 }, // before coupon/loyalty allocation
    discountAmount: { type: Number, default: 0, min: 0 }, // allocated share of coupon+loyalty
    netSubtotal: { type: Number, required: true, min: 0 },
    commissionRate: { type: Number, required: true, min: 0, max: 90 },
    commissionAmount: { type: Number, required: true, min: 0 },
    sellerEarnings: { type: Number, required: true, min: 0 },
    status: {
      type: String,
      enum: SELLER_ORDER_STATUSES,
      default: 'confirmed',
      index: true,
    },
    trackingNumber: { type: String, trim: true, maxlength: 60, default: null },
    deliveredAt: { type: Date, default: null },
  },
  { timestamps: true },
);

export function serializeSellerOrder(so) {
  const doc = typeof so.toObject === 'function' ? so.toObject() : { ...so };
  return {
    id: String(doc._id),
    customerOrder: doc.customerOrder?._id ? String(doc.customerOrder._id) : String(doc.customerOrder),
    store: doc.store?._id ? String(doc.store._id) : doc.store ? String(doc.store) : null,
    storeName: doc.storeName || 'M2 Official',
    seller: doc.seller?._id ? String(doc.seller._id) : String(doc.seller),
    buyer: doc.buyer?._id
      ? { id: String(doc.buyer._id), fullName: doc.buyer.fullName || null, email: doc.buyer.email || null }
      : String(doc.buyer),
    items: (doc.items || []).map((item) => ({
      product: item.product?._id ? String(item.product._id) : String(item.product),
      name: item.name,
      imageUrl: item.imageUrl || null,
      variantLabel: item.variantLabel || '',
      priceAtPurchase: item.priceAtPurchase,
      quantity: item.quantity,
      lineTotal: Math.round(item.priceAtPurchase * item.quantity * 100) / 100,
    })),
    grossSubtotal: doc.grossSubtotal,
    discountAmount: doc.discountAmount || 0,
    netSubtotal: doc.netSubtotal,
    commissionRate: doc.commissionRate,
    commissionAmount: doc.commissionAmount,
    sellerEarnings: doc.sellerEarnings,
    status: doc.status,
    trackingNumber: doc.trackingNumber || null,
    deliveredAt: doc.deliveredAt || null,
    createdAt: doc.createdAt,
    updatedAt: doc.updatedAt,
  };
}

export default mongoose.models.SellerOrder || mongoose.model('SellerOrder', sellerOrderSchema);
