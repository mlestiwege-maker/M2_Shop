// backend/models/orderModel.js
// Money fields are ALWAYS computed on the server from Product documents.
// Clients send only { productId, quantity } — never prices.
import mongoose from 'mongoose';
import { addressSchema } from './userModel.js';

export const ORDER_STATUSES = ['confirmed', 'packed', 'shipped', 'delivered', 'cancelled'];
// Card = Stripe. EcoCash/OneMoney/InnBucks are delivered via Paynow when
// configured (see utils/paynow.js). Bank transfer is manual instructions.
export const PAYMENT_METHODS = ['cod', 'card', 'ecocash', 'onemoney', 'innbucks', 'bank_transfer'];
export const PAYNOW_METHODS = ['ecocash', 'onemoney', 'innbucks'];
export const FREE_DELIVERY_THRESHOLD = 100;
export const DELIVERY_FEE = 6.99;
export const ESTIMATED_DELIVERY_DAYS = 3;

const orderItemSchema = new mongoose.Schema(
  {
    product: { type: mongoose.Schema.Types.ObjectId, ref: 'Product', required: true },
    name: { type: String, required: true },
    imageUrl: { type: String, default: null },
    // Selected variant summary, e.g. "Size: 41 · Colour: Black".
    variantLabel: { type: String, trim: true, maxlength: 200, default: '' },
    priceAtPurchase: { type: Number, required: true, min: 0 },
    quantity: { type: Number, required: true, min: 1 },
  },
  { _id: false },
);

const orderSchema = new mongoose.Schema(
  {
    user: { type: mongoose.Schema.Types.ObjectId, ref: 'User', required: true, index: true },
    items: { type: [orderItemSchema], required: true },
    shippingAddress: { type: addressSchema, required: true },
    subtotal: { type: Number, required: true, min: 0 },
    discountAmount: { type: Number, default: 0, min: 0 },
    deliveryFee: { type: Number, required: true, min: 0 },
    total: { type: Number, required: true, min: 0 },
    couponCode: { type: String, trim: true, uppercase: true, default: null },
    loyaltyPointsRedeemed: { type: Number, default: 0, min: 0 },
    loyaltyDiscount: { type: Number, default: 0, min: 0 },
    loyaltyCredited: { type: Boolean, default: false },
    deliveredAt: { type: Date, default: null },
    paymentMethod: { type: String, enum: PAYMENT_METHODS, required: true },
    paymentStatus: {
      type: String,
      enum: ['pending', 'paid', 'failed', 'refunded'],
      default: 'pending',
      index: true,
    },
    paymentIntentId: { type: String, default: null, index: true },
    status: {
      type: String,
      enum: ORDER_STATUSES,
      default: 'confirmed',
      index: true,
    },
    trackingNumber: { type: String, trim: true, maxlength: 60, default: null },
  },
  { timestamps: true },
);

export function serializeOrder(order) {
  const doc = typeof order.toObject === 'function' ? order.toObject() : { ...order };
  return {
    id: String(doc._id),
    _id: String(doc._id),
    user: doc.user?._id ? String(doc.user._id) : String(doc.user),
    items: (doc.items || []).map((item) => ({
      product: item.product?._id ? String(item.product._id) : String(item.product),
      name: item.name,
      imageUrl: item.imageUrl || null,
      variantLabel: item.variantLabel || '',
      priceAtPurchase: item.priceAtPurchase,
      quantity: item.quantity,
      lineTotal: Math.round(item.priceAtPurchase * item.quantity * 100) / 100,
    })),
    shippingAddress: doc.shippingAddress,
    subtotal: doc.subtotal,
    discountAmount: doc.discountAmount,
    deliveryFee: doc.deliveryFee,
    total: doc.total,
    couponCode: doc.couponCode || null,
    loyaltyPointsRedeemed: doc.loyaltyPointsRedeemed || 0,
    loyaltyDiscount: doc.loyaltyDiscount || 0,
    paymentMethod: doc.paymentMethod,
    paymentStatus: doc.paymentStatus,
    status: doc.status,
    trackingNumber: doc.trackingNumber || null,
    estimatedDeliveryAt:
      doc.status === 'delivered'
        ? doc.deliveredAt || null
        : doc.status === 'cancelled'
          ? null
          : doc.createdAt
            ? new Date(new Date(doc.createdAt).getTime() + ESTIMATED_DELIVERY_DAYS * 86400000)
            : null,
    createdAt: doc.createdAt,
    updatedAt: doc.updatedAt,
  };
}

export default mongoose.models.Order || mongoose.model('Order', orderSchema);
