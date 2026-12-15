// backend/controllers/orderController.js
// Orders are priced entirely on the server: clients send product + quantity only.
import mongoose from 'mongoose';
import Order, { serializeOrder, ORDER_STATUSES, FREE_DELIVERY_THRESHOLD, DELIVERY_FEE } from '../models/orderModel.js';
import Product from '../models/productModel.js';
import Coupon, { evaluateCoupon } from '../models/couponModel.js';
import User from '../models/userModel.js';
import { asyncHandler, HttpError } from '../utils/asyncHandler.js';
import { cleanString, cleanQuantity } from '../utils/validate.js';
import { isPrivileged } from '../middleware/roles.js';

const round2 = (n) => Math.round(n * 100) / 100;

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

async function restoreStock(items) {
  for (const item of items) {
    await Product.findByIdAndUpdate(item.product, {
      $inc: { stock: item.quantity, soldCount: -item.quantity },
    });
  }
}

// POST /api/orders (auth) { items:[{productId,quantity}], shippingAddress|addressId, paymentMethod, couponCode? }
export const createOrder = asyncHandler(async (req, res) => {
  const body = req.body || {};
  const rawItems = Array.isArray(body.items) ? body.items : [];
  if (!rawItems.length) throw new HttpError(400, 'Order must contain at least one item');

  const paymentMethod = body.paymentMethod === 'card' ? 'card' : 'cod';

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
    lines.push({ product, quantity });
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

  const discounted = subtotal - discountAmount;
  const deliveryFee = discounted >= FREE_DELIVERY_THRESHOLD || discounted === 0 ? 0 : DELIVERY_FEE;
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

  const order = await Order.create({
    user: req.user.id,
    items: lines.map(({ product, quantity }) => ({
      product: product._id,
      name: product.name,
      imageUrl: product.imageUrl || null,
      priceAtPurchase: product.price,
      quantity,
    })),
    shippingAddress,
    subtotal,
    discountAmount,
    deliveryFee,
    total,
    couponCode,
    paymentMethod,
    paymentStatus: 'pending',
    // Card orders are confirmed once Stripe reports success (webhook / confirm endpoint).
    status: 'confirmed',
  });

  if (coupon) {
    coupon.redeemedCount += 1;
    await coupon.save();
  }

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

// PATCH /api/orders/:id/status (supplier/admin) { status, trackingNumber? }
export const updateOrderStatus = asyncHandler(async (req, res) => {
  if (!mongoose.isValidObjectId(req.params.id)) throw new HttpError(404, 'Order not found');
  const order = await Order.findById(req.params.id);
  if (!order) throw new HttpError(404, 'Order not found');

  const status = req.body?.status;
  if (!ORDER_STATUSES.includes(status)) {
    throw new HttpError(400, `Status must be one of: ${ORDER_STATUSES.join(', ')}`);
  }
  const trackingNumber = cleanString(req.body?.trackingNumber, { max: 60 });
  if (trackingNumber) order.trackingNumber = trackingNumber;

  const cancelling = status === 'cancelled' && order.status !== 'cancelled';
  order.status = status;
  await order.save();

  if (cancelling) await restoreStock(order.items);
  res.json(serializeOrder(order));
});
