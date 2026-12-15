// backend/controllers/orderController.js
// Orders are priced entirely on the server: clients send product + quantity
// (and an optional variant selection) only — never prices.
import mongoose from 'mongoose';
import Order, { serializeOrder, ORDER_STATUSES, PAYMENT_METHODS } from '../models/orderModel.js';
import Product from '../models/productModel.js';
import Coupon, { evaluateCoupon } from '../models/couponModel.js';
import User, { LOYALTY_POINT_VALUE, LOYALTY_EARN_PER_DOLLAR } from '../models/userModel.js';
import PaymentTransaction from '../models/paymentTransactionModel.js';
import { notifyUser } from '../models/notificationModel.js';
import { getStoreSettings } from '../models/settingsModel.js';
import { asyncHandler, HttpError } from '../utils/asyncHandler.js';
import { cleanString, cleanQuantity } from '../utils/validate.js';
import { isPrivileged } from '../middleware/roles.js';
import SellerOrder from '../models/sellerOrderModel.js';
import {
  splitOrderBySeller,
  releaseSellerEarnings,
  reverseSellerEarnings,
  recomputeMasterStatus,
} from '../utils/marketplace.js';

const round2 = (n) => Math.round(n * 100) / 100;

const PROVIDER_BY_METHOD = {
  cod: ['cod', 'cod'],
  card: ['stripe', 'card'],
  ecocash: ['paynow', 'ecocash'],
  onemoney: ['paynow', 'onemoney'],
  innbucks: ['paynow', 'innbucks'],
  bank_transfer: ['bank_transfer', 'bank_transfer'],
};

function cleanShippingAddress(raw) {
  const street = cleanString(raw?.street, { max: 200, required: true });
  const city = cleanString(raw?.city, { max: 80, required: true });
  if (!street || !city) throw new HttpError(400, 'A shipping address with street and city is required');
  return {
    label: cleanString(raw.label, { max: 40 }) || 'Home',
    fullName: cleanString(raw.fullName, { max: 80 }),
    phone: cleanString(raw.phone, { max: 30 }),
    street,
    city,
    state: cleanString(raw.state, { max: 80 }),
    postalCode: cleanString(raw.postalCode, { max: 20 }),
    country: cleanString(raw.country, { max: 80 }),
  };
}

/**
 * Build + validate the human-readable variant label for an order line.
 * Accepts item.variant as an object ({Size:'41'}) — validated against the
 * product's variant groups — or a free-form item.variantLabel string.
 */
function buildVariantLabel(product, rawItem) {
  const groups = product.variants || [];
  if (rawItem.variant && typeof rawItem.variant === 'object' && !Array.isArray(rawItem.variant)) {
    const parts = [];
    for (const [name, value] of Object.entries(rawItem.variant)) {
      const group = groups.find((g) => g.name.toLowerCase() === String(name).toLowerCase());
      if (groups.length && !group) throw new HttpError(400, `Unknown option group "${name}" for ${product.name}`);
      if (group && !group.options.includes(String(value))) {
        throw new HttpError(400, `Option "${value}" is not available for ${product.name} (${name})`);
      }
      parts.push(`${name}: ${String(value).trim().slice(0, 60)}`);
    }
    return parts.join(' · ').slice(0, 200);
  }
  if (typeof rawItem.variantLabel === 'string') {
    return rawItem.variantLabel.trim().slice(0, 200);
  }
  return '';
}

async function restoreStock(items) {
  for (const item of items) {
    await Product.findByIdAndUpdate(item.product, {
      $inc: { stock: item.quantity, soldCount: -item.quantity },
    });
  }
}

async function recordTransaction(order, method) {
  const [provider, channel] = PROVIDER_BY_METHOD[method] || ['cod', method];
  try {
    return await PaymentTransaction.create({
      user: order.user,
      order: order._id,
      provider,
      method: channel,
      amount: order.total,
      currency: (process.env.PAYMENT_CURRENCY || 'USD').toUpperCase(),
      status: 'pending',
    });
  } catch (err) {
    console.error('payment transaction record failed:', err.message);
    return null;
  }
}

// POST /api/orders (auth) { items:[{productId,quantity,variant?}], shippingAddress|addressId, paymentMethod, couponCode?, loyaltyPointsRedeemed? }
export const createOrder = asyncHandler(async (req, res) => {
  const body = req.body || {};
  const rawItems = Array.isArray(body.items) ? body.items : [];
  if (!rawItems.length) throw new HttpError(400, 'Order must contain at least one item');

  const paymentMethod = PAYMENT_METHODS.includes(body.paymentMethod) ? body.paymentMethod : 'cod';
  const settings = await getStoreSettings();

  // Resolve shipping address: saved address by id, or an inline address.
  let shippingAddress;
  if (body.addressId) {
    const user = await User.findById(req.user.id);
    const found = user?.addresses?.find((a) => String(a._id) === String(body.addressId));
    if (!found) throw new HttpError(400, 'Saved address not found');
    shippingAddress = found.toObject();
    delete shippingAddress._id;
  } else {
    shippingAddress = cleanShippingAddress(body.shippingAddress);
  }

  // Load and validate every product before mutating anything.
  const lines = [];
  for (const raw of rawItems) {
    const productId = raw.productId || raw.product || raw._id || raw.id;
    const quantity = cleanQuantity(raw.quantity ?? 1);
    if (!mongoose.isValidObjectId(productId) || !quantity) {
      throw new HttpError(400, 'Each item needs a valid product and quantity');
    }
    const product = await Product.findById(productId);
    if (!product) throw new HttpError(400, `Product ${productId} not found`);
    if (product.stock < quantity) {
      throw new HttpError(400, `Insufficient stock for "${product.name}" (only ${product.stock} left)`);
    }
    lines.push({ product, quantity, variantLabel: buildVariantLabel(product, raw) });
  }

  const subtotal = round2(lines.reduce((sum, l) => sum + l.product.price * l.quantity, 0));

  // Coupon (server-evaluated against the server-computed subtotal).
  let discountAmount = 0;
  let coupon = null;
  const couponCode = cleanString(body.couponCode, { max: 30 })?.toUpperCase() || null;
  if (couponCode) {
    coupon = await Coupon.findOne({ code: couponCode });
    if (!coupon) throw new HttpError(400, 'Coupon code not found');
    try {
      discountAmount = evaluateCoupon(coupon, subtotal).discountAmount;
    } catch (e) {
      throw new HttpError(400, e.message);
    }
  }

  // Loyalty redemption: points are worth $0.01 each, capped at the
  // post-coupon subtotal so an order can never go negative.
  let loyaltyPointsRedeemed = 0;
  let loyaltyDiscount = 0;
  const requestedPoints = Number.parseInt(body.loyaltyPointsRedeemed, 10) || 0;
  if (requestedPoints > 0) {
    if (!Number.isInteger(requestedPoints)) throw new HttpError(400, 'Loyalty points must be a whole number');
    const buyer = await User.findById(req.user.id).select('loyaltyPoints');
    const balance = buyer?.loyaltyPoints || 0;
    if (requestedPoints > balance) {
      throw new HttpError(400, `You only have ${balance} loyalty points`);
    }
    loyaltyPointsRedeemed = requestedPoints;
    loyaltyDiscount = Math.min(
      round2(requestedPoints * LOYALTY_POINT_VALUE),
      round2(subtotal - discountAmount),
    );
  }

  const discounted = subtotal - discountAmount - loyaltyDiscount;
  const deliveryFee =
    discounted >= settings.freeDeliveryThreshold || discounted === 0 ? 0 : settings.deliveryFee;
  const total = round2(discounted + deliveryFee);

  // Reserve stock atomically per line; roll back if any line races out of stock.
  const reserved = [];
  try {
    for (const { product, quantity } of lines) {
      const updated = await Product.findOneAndUpdate(
        { _id: product._id, stock: { $gte: quantity } },
        { $inc: { stock: -quantity, soldCount: quantity } },
        { new: true },
      );
      if (!updated) throw new HttpError(400, `Insufficient stock for "${product.name}"`);
      reserved.push({ product: product._id, quantity });
    }
  } catch (err) {
    await restoreStock(reserved);
    throw err;
  }

  // Deduct redeemed points only after stock is safely reserved.
  if (loyaltyPointsRedeemed > 0) {
    const deducted = await User.findOneAndUpdate(
      { _id: req.user.id, loyaltyPoints: { $gte: loyaltyPointsRedeemed } },
      { $inc: { loyaltyPoints: -loyaltyPointsRedeemed } },
    );
    if (!deducted) {
      await restoreStock(reserved);
      throw new HttpError(400, 'Not enough loyalty points');
    }
  }

  let order;
  try {
    order = await Order.create({
      user: req.user.id,
      items: lines.map(({ product, quantity, variantLabel }) => ({
        product: product._id,
        name: product.name,
        imageUrl: product.imageUrl || null,
        variantLabel,
        priceAtPurchase: product.price,
        quantity,
      })),
      shippingAddress,
      subtotal,
      discountAmount,
      loyaltyPointsRedeemed,
      loyaltyDiscount,
      deliveryFee,
      total,
      couponCode,
      paymentMethod,
      paymentStatus: 'pending',
      status: 'confirmed',
    });
  } catch (err) {
    await restoreStock(reserved);
    if (loyaltyPointsRedeemed > 0) {
      await User.findByIdAndUpdate(req.user.id, { $inc: { loyaltyPoints: loyaltyPointsRedeemed } });
    }
    throw err;
  }

  if (coupon) {
    coupon.redeemedCount += 1;
    await coupon.save();
  }

  await recordTransaction(order, paymentMethod);

  // Multi-vendor split: one seller order (+ commission ledger row,
  // delivery assignment, wallet pending balance) per store. The
  // allocated discount is coupon + loyalty, split pro-rata by gross.
  await splitOrderBySeller(order, lines, discountAmount + loyaltyDiscount);
  await notifyUser(
    req.user.id,
    'order',
    'Order confirmed',
    `Order ${String(order._id).slice(-8)} for ${order.total.toFixed(2)} is confirmed.`,
    '/orders',
  );

  res.status(201).json({ message: 'Order created', order: serializeOrder(order) });
});

// GET /api/orders — buyers see their own; suppliers/admins see all (dashboard).
export const listOrders = asyncHandler(async (req, res) => {
  const filter = {};
  if (!isPrivileged(req.user)) filter.user = req.user.id;
  if (req.query.status && ORDER_STATUSES.includes(req.query.status)) filter.status = req.query.status;
  const orders = await Order.find(filter).sort({ createdAt: -1 }).limit(200);
  res.json(orders.map(serializeOrder));
});

// GET /api/orders/:id — owner or privileged staff.
export const getOrder = asyncHandler(async (req, res) => {
  if (!mongoose.isValidObjectId(req.params.id)) throw new HttpError(404, 'Order not found');
  const order = await Order.findById(req.params.id);
  if (!order) throw new HttpError(404, 'Order not found');
  if (!isPrivileged(req.user) && String(order.user) !== String(req.user.id)) {
    throw new HttpError(404, 'Order not found');
  }
  res.json(serializeOrder(order));
});

async function applyCancellation(order) {
  const wasPaid = order.paymentStatus === 'paid';
  order.status = 'cancelled';
  if (wasPaid) order.paymentStatus = 'refunded';
  await order.save();
  await restoreStock(order.items);
  await PaymentTransaction.updateMany(
    { order: order._id, status: { $in: ['pending', 'initiated', 'paid'] } },
    { status: wasPaid ? 'refunded' : 'cancelled' },
  );
  // Cancel each seller slice and reverse its pending earnings.
  const sellerOrders = await SellerOrder.find({ customerOrder: order._id });
  for (const so of sellerOrders) {
    if (so.status === 'cancelled') continue;
    so.status = 'cancelled';
    // eslint-disable-next-line no-await-in-loop
    await so.save();
    // eslint-disable-next-line no-await-in-loop
    await reverseSellerEarnings(so);
  }

  // Refund redeemed loyalty points on cancellation.
  if (order.loyaltyPointsRedeemed > 0) {
    await User.findByIdAndUpdate(order.user, {
      $inc: { loyaltyPoints: order.loyaltyPointsRedeemed },
    });
  }
}

// POST /api/orders/:id/cancel (owner) — allowed while confirmed or packed.
export const cancelOwnOrder = asyncHandler(async (req, res) => {
  if (!mongoose.isValidObjectId(req.params.id)) throw new HttpError(404, 'Order not found');
  const order = await Order.findById(req.params.id);
  if (!order || String(order.user) !== String(req.user.id)) {
    throw new HttpError(404, 'Order not found');
  }
  if (!['confirmed', 'packed'].includes(order.status)) {
    throw new HttpError(400, `This order can no longer be cancelled (status: ${order.status})`);
  }
  await applyCancellation(order);
  await notifyUser(
    req.user.id,
    'order',
    'Order cancelled',
    `Order ${String(order._id).slice(-8)} was cancelled and its stock restored.`,
    '/orders',
  );
  res.json(serializeOrder(order));
});

// PATCH /api/orders/:id/status (supplier/admin) { status, trackingNumber? }
export const updateOrderStatus = asyncHandler(async (req, res) => {
  if (!mongoose.isValidObjectId(req.params.id)) throw new HttpError(404, 'Order not found');
  const order = await Order.findById(req.params.id);
  if (!order) throw new HttpError(404, 'Order not found');

  const status = req.body?.status;
  if (!ORDER_STATUSES.includes(status)) {
    throw new HttpError(400, `Status must be one of: ${ORDER_STATUSES.join(', ')}`);
  }
  const previousStatus = order.status;
  const trackingNumber = cleanString(req.body?.trackingNumber, { max: 60 });
  if (trackingNumber) order.trackingNumber = trackingNumber;

  if (status === 'cancelled' && previousStatus !== 'cancelled') {
    await applyCancellation(order);
  } else {
    order.status = status;
    if (status === 'delivered' && !order.deliveredAt) {
      order.deliveredAt = new Date();
    }
    await order.save();

    // Loyalty: credit the buyer once, on delivery.
    if (status === 'delivered' && !order.loyaltyCredited) {
      const earned = Math.floor(order.total) * LOYALTY_EARN_PER_DOLLAR;
      if (earned > 0) {
        await User.findByIdAndUpdate(order.user, { $inc: { loyaltyPoints: earned } });
        order.loyaltyCredited = true;
        await order.save();
      }
    }
  }

  // Keep seller slices in step with the master status.
  if (status === 'delivered' || status === 'shipped' || status === 'packed') {
    const sellerOrders = await SellerOrder.find({
      customerOrder: order._id,
      status: { $nin: ['cancelled', 'delivered'] },
    });
    for (const so of sellerOrders) {
      so.status = status;
      if (trackingNumber) so.trackingNumber = trackingNumber;
      if (status === 'delivered') so.deliveredAt = new Date();
      // eslint-disable-next-line no-await-in-loop
      await so.save();
      if (status === 'delivered') {
        // eslint-disable-next-line no-await-in-loop
        await releaseSellerEarnings(so);
      }
    }
    await recomputeMasterStatus(order);
  }

  if (status !== previousStatus) {
    await notifyUser(
      order.user,
      status === 'shipped' || status === 'delivered' ? 'delivery' : 'order',
      `Order ${String(order._id).slice(-8)}: ${status}`,
      trackingNumber ? `Tracking number: ${trackingNumber}` : 'Your order status has been updated.',
      '/orders',
    );
  }

  res.json(serializeOrder(order));
});
