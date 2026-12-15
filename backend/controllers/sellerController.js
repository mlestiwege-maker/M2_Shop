// backend/controllers/sellerController.js — seller console APIs:
// own orders, wallet and payouts. Every query is scoped to req.user.id.
import mongoose from 'mongoose';
import SellerOrder, { serializeSellerOrder, SELLER_ORDER_STATUSES } from '../models/sellerOrderModel.js';
import Product from '../models/productModel.js';
import Order from '../models/orderModel.js';
import Store from '../models/storeModel.js';
import { Payout, serializePayout, getWallet, serializeWallet } from '../models/marketplaceLedgerModels.js';
import { releaseSellerEarnings, releaseDueEarnings, recomputeMasterStatus } from '../utils/marketplace.js';
import { notifyUser } from '../models/notificationModel.js';
import { asyncHandler, HttpError } from '../utils/asyncHandler.js';
import { cleanString, cleanPrice } from '../utils/validate.js';

const round2 = (n) => Math.round(n * 100) / 100;

async function loadOwnedSellerOrder(req, id) {
  if (!mongoose.isValidObjectId(id)) throw new HttpError(404, 'Seller order not found');
  const so = await SellerOrder.findById(id);
  if (!so) throw new HttpError(404, 'Seller order not found');
  if (req.user.role !== 'admin' && String(so.seller) !== String(req.user.id)) {
    throw new HttpError(404, 'Seller order not found');
  }
  return so;
}

// GET /api/seller/stats
export const getSellerStats = asyncHandler(async (req, res) => {
  const sellerId = req.user.id;
  const [orders, wallet, store, lowStock] = await Promise.all([
    SellerOrder.find({ seller: sellerId }).sort({ createdAt: -1 }),
    getWallet(sellerId),
    Store.findOne({ owner: sellerId }),
    Product.find({ seller: sellerId, stock: { $lte: 5 } }).sort({ stock: 1 }).limit(20).lean(),
  ]);
  await releaseDueEarnings(sellerId);
  const freshWallet = await getWallet(sellerId);

  const active = orders.filter((o) => o.status !== 'cancelled');
  const byStatus = {};
  for (const o of orders) byStatus[o.status] = (byStatus[o.status] || 0) + 1;

  const sevenDaysAgo = new Date(Date.now() - 7 * 86400000);
  const last7 = new Map();
  for (const o of active) {
    if (o.createdAt < sevenDaysAgo) continue;
    const day = o.createdAt.toISOString().slice(0, 10);
    const row = last7.get(day) || { date: day, earnings: 0, orders: 0 };
    row.earnings = round2(row.earnings + o.sellerEarnings);
    row.orders += 1;
    last7.set(day, row);
  }

  res.json({
    store: store
      ? { id: String(store._id), name: store.name, slug: store.slug, status: store.status }
      : null,
    ordersTotal: orders.length,
    ordersByStatus: byStatus,
    grossSales: round2(active.reduce((s, o) => s + o.netSubtotal, 0)),
    earnings: round2(active.reduce((s, o) => s + o.sellerEarnings, 0)),
    commissionPaid: round2(active.reduce((s, o) => s + o.commissionAmount, 0)),
    wallet: serializeWallet(freshWallet),
    lowStock: lowStock.map((p) => ({ id: String(p._id), name: p.name, stock: p.stock })),
    last7Days: [...last7.values()].sort((a, b) => a.date.localeCompare(b.date)),
  });
});

// GET /api/seller/orders?status=
export const listSellerOrders = asyncHandler(async (req, res) => {
  const filter = { seller: req.user.id };
  if (req.query.status && SELLER_ORDER_STATUSES.includes(req.query.status)) {
    filter.status = req.query.status;
  }
  const orders = await SellerOrder.find(filter)
    .populate('buyer', 'fullName email')
    .sort({ createdAt: -1 })
    .limit(200);
  res.json(orders.map(serializeSellerOrder));
});

// GET /api/seller/orders/:id
export const getSellerOrder = asyncHandler(async (req, res) => {
  const so = await loadOwnedSellerOrder(req, req.params.id);
  const populated = await SellerOrder.findById(so._id).populate('buyer', 'fullName email');
  res.json(serializeSellerOrder(populated));
});

// PATCH /api/seller/orders/:id/status (seller owner or admin)
export const updateSellerOrderStatus = asyncHandler(async (req, res) => {
  const so = await loadOwnedSellerOrder(req, req.params.id);
  const status = req.body?.status;
  if (!SELLER_ORDER_STATUSES.includes(status)) {
    throw new HttpError(400, `status must be one of: ${SELLER_ORDER_STATUSES.join(', ')}`);
  }
  const trackingNumber = cleanString(req.body?.trackingNumber, { max: 60 });
  if (trackingNumber) so.trackingNumber = trackingNumber;

  const previous = so.status;
  so.status = status;
  if (status === 'delivered' && !so.deliveredAt) so.deliveredAt = new Date();
  await so.save();

  if (status === 'delivered') {
    await releaseSellerEarnings(so);
  }
  if (status !== previous) {
    await notifyUser(
      so.buyer,
      status === 'shipped' || status === 'delivered' ? 'delivery' : 'order',
      `Seller order ${String(so._id).slice(-8)}: ${status}`,
      trackingNumber ? `Tracking: ${trackingNumber}` : `Items from ${so.storeName} are ${status}.`,
      '/orders',
    );
  }

  const master = await Order.findById(so.customerOrder);
  if (master) await recomputeMasterStatus(master);

  // Re-read after side effects (release/recompute may have saved).
  const fresh = await SellerOrder.findById(so._id);
  res.json(serializeSellerOrder(fresh));
});

// GET /api/seller/wallet
export const getSellerWallet = asyncHandler(async (req, res) => {
  await releaseDueEarnings(req.user.id);
  res.json(serializeWallet(await getWallet(req.user.id)));
});

// GET /api/seller/payouts
export const listMyPayouts = asyncHandler(async (req, res) => {
  const payouts = await Payout.find({ seller: req.user.id }).sort({ createdAt: -1 }).limit(100);
  res.json(payouts.map(serializePayout));
});

// POST /api/seller/payouts { amount, method? }
export const requestPayout = asyncHandler(async (req, res) => {
  const amount = cleanPrice(req.body?.amount);
  if (amount == null || amount <= 0) throw new HttpError(400, 'A valid payout amount is required');
  await releaseDueEarnings(req.user.id);
  const wallet = await getWallet(req.user.id);
  if (amount > wallet.availableBalance) {
    throw new HttpError(400, `Insufficient available balance (available: ${wallet.availableBalance.toFixed(2)})`);
  }
  wallet.availableBalance = round2(wallet.availableBalance - amount);
  await wallet.save();

  const store = await Store.findOne({ owner: req.user.id }).select('_id');
  const payout = await Payout.create({
    seller: req.user.id,
    store: store?._id || null,
    amount,
    currency: (process.env.PAYMENT_CURRENCY || 'USD').toUpperCase(),
    method: cleanString(req.body?.method, { max: 60 }) || 'bank_transfer',
    note: cleanString(req.body?.note, { max: 300 }),
    status: 'requested',
  });
  res.status(201).json(serializePayout(payout));
});
