// backend/controllers/couponController.js
import Coupon, { evaluateCoupon } from '../models/couponModel.js';
import { logAudit } from '../models/auditLogModel.js';
import { asyncHandler, HttpError } from '../utils/asyncHandler.js';
import { cleanString, cleanPrice } from '../utils/validate.js';

// POST /api/coupons/quote { code, subtotal } — UX preview only;
// the authoritative discount is always recomputed when the order is created.
export const quoteCoupon = asyncHandler(async (req, res) => {
  const code = cleanString(req.body?.code, { max: 30 })?.toUpperCase();
  const subtotal = cleanPrice(req.body?.subtotal);
  if (!code || subtotal == null) throw new HttpError(400, 'Coupon code and subtotal are required');
  const coupon = await Coupon.findOne({ code });
  if (!coupon) throw new HttpError(400, 'Coupon code not found');
  try {
    const { discountAmount } = evaluateCoupon(coupon, subtotal);
    res.json({ code: coupon.code, discountPercent: coupon.discountPercent, discountAmount });
  } catch (e) {
    throw new HttpError(400, e.message);
  }
});

// GET /api/coupons/active (auth) — shopper-facing offers (no redemption counters).
export const listActiveCoupons = asyncHandler(async (_req, res) => {
  const now = new Date();
  const coupons = await Coupon.find({
    isActive: true,
    $or: [{ expiresAt: null }, { expiresAt: { $gt: now } }],
  })
    .sort({ discountPercent: -1 })
    .select('code description discountPercent minSubtotal expiresAt')
    .lean();
  res.json(
    coupons.filter(
      (c) => c.maxRedemptions == null || (c.redeemedCount || 0) < c.maxRedemptions,
    ),
  );
});

// GET /api/coupons (admin)
export const listCoupons = asyncHandler(async (_req, res) => {
  const coupons = await Coupon.find().sort({ createdAt: -1 }).limit(200);
  res.json(coupons);
});

// POST /api/coupons (admin)
export const createCoupon = asyncHandler(async (req, res) => {
  const code = cleanString(req.body?.code, { max: 30 })?.toUpperCase();
  const discountPercent = Number(req.body?.discountPercent);
  if (!code) throw new HttpError(400, 'Coupon code is required');
  if (!Number.isFinite(discountPercent) || discountPercent < 1 || discountPercent > 90) {
    throw new HttpError(400, 'Discount percent must be between 1 and 90');
  }
  const existing = await Coupon.findOne({ code });
  if (existing) throw new HttpError(409, 'Coupon code already exists');
  const coupon = await Coupon.create({
    code,
    description: cleanString(req.body?.description, { max: 200 }),
    discountPercent,
    minSubtotal: cleanPrice(req.body?.minSubtotal) || 0,
    expiresAt: req.body?.expiresAt ? new Date(req.body.expiresAt) : null,
    isActive: req.body?.isActive !== false,
    maxRedemptions: req.body?.maxRedemptions ? Number(req.body.maxRedemptions) : null,
  });
  await logAudit(req, 'coupon.create', 'coupon', coupon._id, { code: coupon.code, discountPercent: coupon.discountPercent });
  res.status(201).json(coupon);
});
