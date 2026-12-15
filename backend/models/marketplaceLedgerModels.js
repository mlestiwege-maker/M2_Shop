// backend/models/marketplaceLedgerModels.js — commissions, wallets, payouts.
import mongoose from 'mongoose';

const round2 = (n) => Math.round(n * 100) / 100;

// --- CommissionRecord: one ledger row per seller order ---------------------
const commissionSchema = new mongoose.Schema(
  {
    sellerOrder: { type: mongoose.Schema.Types.ObjectId, ref: 'SellerOrder', required: true, unique: true, index: true },
    customerOrder: { type: mongoose.Schema.Types.ObjectId, ref: 'Order', required: true, index: true },
    store: { type: mongoose.Schema.Types.ObjectId, ref: 'Store', default: null, index: true },
    seller: { type: mongoose.Schema.Types.ObjectId, ref: 'User', required: true, index: true },
    gross: { type: Number, required: true, min: 0 },
    commissionRate: { type: Number, required: true, min: 0, max: 90 },
    commissionAmount: { type: Number, required: true, min: 0 },
    sellerEarnings: { type: Number, required: true, min: 0 },
    // pending (awaiting delivery) → released (payable) → refunded (reversed)
    status: {
      type: String,
      enum: ['pending', 'released', 'refunded'],
      default: 'pending',
      index: true,
    },
    releasedAt: { type: Date, default: null },
  },
  { timestamps: true },
);

// --- SellerWallet: cached balances maintained alongside the ledger ---------
const walletSchema = new mongoose.Schema(
  {
    seller: { type: mongoose.Schema.Types.ObjectId, ref: 'User', required: true, unique: true, index: true },
    availableBalance: { type: Number, default: 0, min: 0 },
    pendingBalance: { type: Number, default: 0, min: 0 },
    totalEarned: { type: Number, default: 0, min: 0 },
    totalCommission: { type: Number, default: 0, min: 0 },
    totalWithdrawn: { type: Number, default: 0, min: 0 },
  },
  { timestamps: true },
);

export async function getWallet(sellerId) {
  let wallet = await mongoose.model('SellerWallet').findOne({ seller: sellerId });
  if (!wallet) {
    wallet = await mongoose.model('SellerWallet').create({ seller: sellerId });
  }
  return wallet;
}

export function serializeWallet(w) {
  const doc = typeof w.toObject === 'function' ? w.toObject() : { ...w };
  return {
    seller: doc.seller?._id ? String(doc.seller._id) : String(doc.seller),
    availableBalance: round2(doc.availableBalance || 0),
    pendingBalance: round2(doc.pendingBalance || 0),
    totalEarned: round2(doc.totalEarned || 0),
    totalCommission: round2(doc.totalCommission || 0),
    totalWithdrawn: round2(doc.totalWithdrawn || 0),
    updatedAt: doc.updatedAt,
  };
}

// --- Payout: a seller withdrawal request -----------------------------------
const payoutSchema = new mongoose.Schema(
  {
    seller: { type: mongoose.Schema.Types.ObjectId, ref: 'User', required: true, index: true },
    store: { type: mongoose.Schema.Types.ObjectId, ref: 'Store', default: null },
    amount: { type: Number, required: true, min: 0 },
    currency: { type: String, trim: true, uppercase: true, default: 'USD' },
    method: { type: String, trim: true, maxlength: 60, default: 'bank_transfer' },
    status: {
      type: String,
      enum: ['requested', 'approved', 'paid', 'rejected'],
      default: 'requested',
      index: true,
    },
    note: { type: String, trim: true, maxlength: 300, default: '' },
    processedBy: { type: mongoose.Schema.Types.ObjectId, ref: 'User', default: null },
    processedAt: { type: Date, default: null },
  },
  { timestamps: true },
);

export function serializePayout(p) {
  const doc = typeof p.toObject === 'function' ? p.toObject() : { ...p };
  return {
    id: String(doc._id),
    seller: doc.seller?._id ? String(doc.seller._id) : String(doc.seller),
    sellerName: doc.seller?.fullName || null,
    sellerEmail: doc.seller?.email || null,
    amount: doc.amount,
    currency: doc.currency,
    method: doc.method,
    status: doc.status,
    note: doc.note || '',
    createdAt: doc.createdAt,
    processedAt: doc.processedAt || null,
  };
}

export const CommissionRecord =
  mongoose.models.CommissionRecord || mongoose.model('CommissionRecord', commissionSchema);
export const SellerWallet =
  mongoose.models.SellerWallet || mongoose.model('SellerWallet', walletSchema);
export const Payout = mongoose.models.Payout || mongoose.model('Payout', payoutSchema);
export default CommissionRecord;
