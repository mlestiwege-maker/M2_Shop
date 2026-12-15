// backend/models/couponModel.js
import mongoose from 'mongoose';

const couponSchema = new mongoose.Schema(
  {
    code: { type: String, required: true, unique: true, trim: true, uppercase: true, maxlength: 30 },
    description: { type: String, trim: true, maxlength: 200, default: '' },
    discountPercent: { type: Number, required: true, min: 1, max: 90 },
    minSubtotal: { type: Number, min: 0, default: 0 },
    expiresAt: { type: Date, default: null },
    isActive: { type: Boolean, default: true, index: true },
    maxRedemptions: { type: Number, min: 1, default: null },
    redeemedCount: { type: Number, min: 0, default: 0 },
  },
  { timestamps: true },
);

/** Returns { discountAmount } or throws an Error with a user-facing message. */
export function evaluateCoupon(coupon, subtotal) {
  if (!coupon || !coupon.isActive) throw new Error('This coupon is not active');
  if (coupon.expiresAt && coupon.expiresAt.getTime() < Date.now())
    throw new Error('This coupon has expired');
  if (coupon.maxRedemptions != null && coupon.redeemedCount >= coupon.maxRedemptions)
    throw new Error('This coupon has reached its redemption limit');
  if (subtotal < (coupon.minSubtotal || 0))
    throw new Error(`This coupon requires a minimum subtotal of $${coupon.minSubtotal.toFixed(2)}`);
  const discountAmount = Math.round(subtotal * (coupon.discountPercent / 100) * 100) / 100;
  return { discountAmount };
}

export default mongoose.models.Coupon || mongoose.model('Coupon', couponSchema);
