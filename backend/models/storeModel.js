// backend/models/storeModel.js — a seller's public storefront.
import mongoose from 'mongoose';

const storeSchema = new mongoose.Schema(
  {
    owner: { type: mongoose.Schema.Types.ObjectId, ref: 'User', required: true, unique: true, index: true },
    name: { type: String, required: true, trim: true, maxlength: 100 },
    slug: { type: String, required: true, unique: true, trim: true, lowercase: true },
    description: { type: String, trim: true, maxlength: 1000, default: '' },
    logoUrl: { type: String, default: null },
    bannerUrl: { type: String, default: null },
    contactEmail: { type: String, trim: true, lowercase: true, maxlength: 120, default: '' },
    contactPhone: { type: String, trim: true, maxlength: 40, default: '' },
    address: { type: String, trim: true, maxlength: 300, default: '' },
    // pending → approved (can sell) ⇄ suspended (hidden, cannot sell)
    status: {
      type: String,
      enum: ['pending', 'approved', 'suspended'],
      default: 'pending',
      index: true,
    },
    // Per-store commission override (%); null = use marketplace default.
    commissionRate: { type: Number, min: 0, max: 90, default: null },
    ratingAverage: { type: Number, min: 0, max: 5, default: 0 },
    ratingCount: { type: Number, min: 0, default: 0 },
  },
  { timestamps: true },
);

storeSchema.pre('validate', function slugify() {
  if (this.name && (!this.slug || this.isModified('name'))) {
    this.slug = this.name.toLowerCase().replace(/[^a-z0-9]+/g, '-').replace(/^-+|-+$/g, '');
  }
});

const expand = (value, host) =>
  !value ? null : /^https?:\/\//.test(value) ? value : `${host}/uploads/${value.replace(/^\/?uploads\//, '')}`;

export function serializeStore(store, host = null) {
  const doc = typeof store.toObject === 'function' ? store.toObject() : { ...store };
  return {
    id: String(doc._id),
    owner: doc.owner?._id ? String(doc.owner._id) : String(doc.owner),
    ownerName: doc.owner?.fullName || null,
    name: doc.name,
    slug: doc.slug,
    description: doc.description || '',
    logoUrl: host ? expand(doc.logoUrl, host) : doc.logoUrl || null,
    bannerUrl: host ? expand(doc.bannerUrl, host) : doc.bannerUrl || null,
    contactEmail: doc.contactEmail || '',
    contactPhone: doc.contactPhone || '',
    address: doc.address || '',
    status: doc.status,
    commissionRate: doc.commissionRate ?? null,
    ratingAverage: doc.ratingAverage ?? 0,
    ratingCount: doc.ratingCount ?? 0,
    createdAt: doc.createdAt,
  };
}

export default mongoose.models.Store || mongoose.model('Store', storeSchema);
