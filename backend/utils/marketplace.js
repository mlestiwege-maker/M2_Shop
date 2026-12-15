// backend/utils/marketplace.js
// Multi-vendor order splitting + commission/wallet ledger operations.
// One customer checkout → one Order (payment/totals) → one SellerOrder per
// store, each with its own CommissionRecord and Delivery assignment.
import mongoose from 'mongoose';
import SellerOrder from '../models/sellerOrderModel.js';
import Store from '../models/storeModel.js';
import User, { LOYALTY_EARN_PER_DOLLAR } from '../models/userModel.js';
import Delivery from '../models/deliveryModel.js';
import { CommissionRecord, SellerWallet, getWallet } from '../models/marketplaceLedgerModels.js';
import { getStoreSettings } from '../models/settingsModel.js';

const round2 = (n) => Math.round(n * 100) / 100;
const STATUS_RANK = { confirmed: 0, packed: 1, shipped: 2, delivered: 3, cancelled: 99 };
const RANK_STATUS = ['confirmed', 'packed', 'shipped', 'delivered'];

async function platformSellerId() {
  const admin = await User.findOne({ role: 'admin' }).select('_id');
  return admin?._id || null;
}

/**
 * Split a freshly created customer order into per-store seller orders.
 * `lines`: [{ product (doc), quantity, variantLabel }]
 * `totalDiscount`: coupon + loyalty discount to allocate pro-rata by gross.
 */
export async function splitOrderBySeller(order, lines, totalDiscount) {
  const settings = await getStoreSettings();
  const groups = new Map();

  for (const line of lines) {
    const storeId = line.product.store ? String(line.product.store) : null;
    const sellerId = line.product.seller ? String(line.product.seller) : null;
    const key = storeId ? `store:${storeId}` : `seller:${sellerId || 'platform'}`;
    if (!groups.has(key)) {
      groups.set(key, { storeId, sellerId, items: [], gross: 0 });
    }
    const group = groups.get(key);
    group.items.push(line);
    group.gross = round2(group.gross + line.product.price * line.quantity);
  }

  // Resolve store docs + seller names + platform fallback seller.
  const storeIds = [...groups.values()].map((g) => g.storeId).filter(Boolean);
  const stores = storeIds.length
    ? await Store.find({ _id: { $in: storeIds } })
    : [];
  const storeById = new Map(stores.map((s) => [String(s._id), s]));
  const sellerIds = [...groups.values()].map((g) => g.sellerId).filter(Boolean);
  const sellers = sellerIds.length
    ? await User.find({ _id: { $in: sellerIds } }).select('fullName')
    : [];
  const sellerById = new Map(sellers.map((u) => [String(u._id), u]));
  const fallbackSeller = await platformSellerId();

  const grossTotal = [...groups.values()].reduce((sum, g) => sum + g.gross, 0) || 1;
  const created = [];
  let allocated = 0;
  const groupList = [...groups.values()];

  for (let i = 0; i < groupList.length; i++) {
    const group = groupList[i];
    const isLast = i === groupList.length - 1;
    // Allocate discount pro-rata; last group absorbs rounding remainder.
    const alloc = isLast
      ? round2(totalDiscount - allocated)
      : round2((totalDiscount * group.gross) / grossTotal);
    allocated = round2(allocated + alloc);

    const net = round2(group.gross - alloc);
    const store = group.storeId ? storeById.get(group.storeId) : null;
    const rate = store?.commissionRate ?? settings.commissionPercent ?? 5;
    const commission = round2((net * rate) / 100);
    const earnings = round2(net - commission);
    const sellerId =
      group.sellerId ||
      (store ? String(store.owner) : null) ||
      (fallbackSeller ? String(fallbackSeller) : String(order.user));

    const sellerOrder = await SellerOrder.create({
      customerOrder: order._id,
      store: store?._id || null,
      storeName: store?.name || sellerById.get(sellerId)?.fullName || 'M2 Official Store',
      seller: sellerId,
      buyer: order.user,
      items: group.items.map((l) => ({
        product: l.product._id,
        name: l.product.name,
        imageUrl: l.product.imageUrl || null,
        variantLabel: l.variantLabel || '',
        priceAtPurchase: l.product.price,
        quantity: l.quantity,
      })),
      grossSubtotal: group.gross,
      discountAmount: alloc,
      netSubtotal: net,
      commissionRate: rate,
      commissionAmount: commission,
      sellerEarnings: earnings,
      status: 'confirmed',
    });

    await CommissionRecord.create({
      sellerOrder: sellerOrder._id,
      customerOrder: order._id,
      store: store?._id || null,
      seller: sellerId,
      gross: net,
      commissionRate: rate,
      commissionAmount: commission,
      sellerEarnings: earnings,
      status: 'pending',
    });

    await Delivery.create({
      sellerOrder: sellerOrder._id,
      customerOrder: order._id,
      store: store?._id || null,
      seller: sellerId,
      status: 'unassigned',
    });

    const wallet = await getWallet(sellerId);
    wallet.pendingBalance = round2(wallet.pendingBalance + earnings);
    wallet.totalEarned = round2(wallet.totalEarned + earnings);
    wallet.totalCommission = round2(wallet.totalCommission + commission);
    await wallet.save();

    created.push(sellerOrder);
  }
  return created;
}

/** Move a delivered seller order's earnings pending → available (once). */
export async function releaseSellerEarnings(sellerOrder) {
  const record = await CommissionRecord.findOne({ sellerOrder: sellerOrder._id });
  if (!record || record.status !== 'pending') return record;
  const settings = await getStoreSettings();
  const holdDays = settings.payoutHoldDays || 0;
  const deliveredAt = sellerOrder.deliveredAt ? new Date(sellerOrder.deliveredAt) : new Date();
  const releasableAt = new Date(deliveredAt.getTime() + holdDays * 86400000);
  if (holdDays > 0 && releasableAt.getTime() > Date.now()) {
    return record; // still in hold period — released lazily by releaseDueEarnings
  }
  record.status = 'released';
  record.releasedAt = new Date();
  await record.save();
  const wallet = await getWallet(sellerOrder.seller);
  wallet.pendingBalance = Math.max(0, round2(wallet.pendingBalance - record.sellerEarnings));
  wallet.availableBalance = round2(wallet.availableBalance + record.sellerEarnings);
  await wallet.save();
  return record;
}

/** Release any pending earnings whose hold period has elapsed (lazy cron). */
export async function releaseDueEarnings(sellerId) {
  const pending = await CommissionRecord.find({ seller: sellerId, status: 'pending' });
  for (const record of pending) {
    // eslint-disable-next-line no-await-in-loop
    const so = await SellerOrder.findById(record.sellerOrder);
    if (so && so.status === 'delivered') {
      // eslint-disable-next-line no-await-in-loop
      await releaseSellerEarnings(so);
    }
  }
}

/** Reverse a seller order's earnings (cancellation/refund). Idempotent. */
export async function reverseSellerEarnings(sellerOrder) {
  const record = await CommissionRecord.findOne({ sellerOrder: sellerOrder._id });
  if (!record || record.status === 'refunded') return record;
  const wallet = await getWallet(sellerOrder.seller);
  if (record.status === 'released') {
    wallet.availableBalance = Math.max(0, round2(wallet.availableBalance - record.sellerEarnings));
  } else {
    wallet.pendingBalance = Math.max(0, round2(wallet.pendingBalance - record.sellerEarnings));
  }
  wallet.totalEarned = Math.max(0, round2(wallet.totalEarned - record.sellerEarnings));
  wallet.totalCommission = Math.max(0, round2(wallet.totalCommission - record.commissionAmount));
  await wallet.save();
  record.status = 'refunded';
  await record.save();
  return record;
}

/** Credit buyer loyalty points once a (master) order is delivered. */
export async function creditLoyaltyIfDelivered(order) {
  if (order.status !== 'delivered' || order.loyaltyCredited) return;
  const earned = Math.floor(order.total) * LOYALTY_EARN_PER_DOLLAR;
  if (earned > 0) {
    await User.findByIdAndUpdate(order.user, { $inc: { loyaltyPoints: earned } });
  }
  order.loyaltyCredited = true;
  await order.save();
}

/**
 * Recompute the customer-facing order status from its seller orders:
 * the master status is the slowest active seller order's stage.
 */
export async function recomputeMasterStatus(order) {
  const sellerOrders = await SellerOrder.find({ customerOrder: order._id });
  const active = sellerOrders.filter((so) => so.status !== 'cancelled');
  if (!active.length || order.status === 'cancelled') return order;
  const minRank = Math.min(...active.map((so) => STATUS_RANK[so.status] ?? 0));
  const nextStatus = RANK_STATUS[minRank];
  if (nextStatus && nextStatus !== order.status) {
    order.status = nextStatus;
    if (nextStatus === 'delivered' && !order.deliveredAt) order.deliveredAt = new Date();
    await order.save();
  }
  if (order.status === 'delivered') await creditLoyaltyIfDelivered(order);
  return order;
}

export { round2 as moneyRound };
export const isValidObjectId = (id) => mongoose.isValidObjectId(id);
