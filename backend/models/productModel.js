// backend/models/productModel.js
import mongoose from 'mongoose';

const productSchema = new mongoose.Schema(
  {
    name: { type: String, required: true, trim: true, maxlength: 150 },
    description: { type: String, trim: true, maxlength: 5000, default: '' },
    price: { type: Number, required: true, min: 0 },
    originalPrice: { type: Number, min: 0, default: null },
    category: { type: String, required: true, trim: true, maxlength: 60, index: true },
    // Stored as a bare filename; routes build the full URL. Supports external URLs too.
    imageUrl: { type: String, default: null },
    // Full gallery. Bare filenames are expanded to /uploads URLs on serialize.
    images: { type: [String], default: [] },
    // Free-form specification table shown on the product page.
    specifications: { type: Map, of: String, default: {} },
    // purchasable option groups, e.g. [{ name: 'Size', options: ['40','41'] }, { name: 'Colour', options: ['Black'] }]
    variants: {
      type: [{
        name: { type: String, required: true, trim: true, maxlength: 40 },
        options: { type: [String], default: [] },
      }],
      default: [],
    },
    stock: { type: Number, min: 0, default: 0 },
    soldCount: { type: Number, min: 0, default: 0 },
    ratingAverage: { type: Number, min: 0, max: 5, default: 0 },
    ratingCount: { type: Number, min: 0, default: 0 },
    isFeatured: { type: Boolean, default: false, index: true },
    seller: { type: mongoose.Schema.Types.ObjectId, ref: 'User', default: null, index: true },
    store: { type: mongoose.Schema.Types.ObjectId, ref: 'Store', default: null, index: true },
  },
  { timestamps: true },
);

productSchema.virtual('discountPercent').get(function discountPercent() {
  if (this.originalPrice && this.originalPrice > this.price && this.originalPrice > 0) {
    return Math.round((1 - this.price / this.originalPrice) * 100);
  }
  return 0;
});

productSchema.set('toJSON', { virtuals: true });
productSchema.set('toObject', { virtuals: true });

const expandImage = (value, host) => {
  if (!value) return null;
  return /^https?:\/\//.test(value)
    ? value
    : `${host}/uploads/${value.replace(/^\/?uploads\//, '')}`;
};

/** Serialize for the API, expanding bare filenames into full /uploads URLs. */
export function serializeProduct(product, host) {
  const doc = typeof product.toObject === 'function' ? product.toObject() : { ...product };
  const imageUrl = expandImage(doc.imageUrl, host);
  const gallery = (doc.images || []).map((img) => expandImage(img, host)).filter(Boolean);
  if (imageUrl && !gallery.includes(imageUrl)) gallery.unshift(imageUrl);
  const seller =
    doc.seller && typeof doc.seller === 'object' && doc.seller.fullName
      ? { id: String(doc.seller._id), name: doc.seller.fullName }
      : doc.seller
        ? { id: String(doc.seller), name: null }
        : null;
  const store =
    doc.store && typeof doc.store === 'object' && doc.store.name
      ? {
          id: String(doc.store._id),
          name: doc.store.name,
          slug: doc.store.slug,
          logoUrl: doc.store.logoUrl ? expandImage(doc.store.logoUrl, host) : null,
        }
      : doc.store
        ? { id: String(doc.store), name: null, slug: null, logoUrl: null }
        : null;
  return {
    id: String(doc._id),
    _id: String(doc._id),
    name: doc.name,
    description: doc.description || '',
    price: doc.price,
    originalPrice: doc.originalPrice ?? null,
    discountPercent: doc.discountPercent ?? 0,
    category: doc.category,
    imageUrl,
    images: gallery,
    // Mongoose Maps do not JSON-serialize — convert to a plain object.
    specifications:
      doc.specifications instanceof Map
        ? Object.fromEntries(doc.specifications)
        : doc.specifications || {},
    variants: doc.variants || [],
    stock: doc.stock ?? 0,
    soldCount: doc.soldCount ?? 0,
    ratingAverage: doc.ratingAverage ?? 0,
    ratingCount: doc.ratingCount ?? 0,
    isFeatured: Boolean(doc.isFeatured),
    inStock: (doc.stock ?? 0) > 0,
    seller,
    store,
    createdAt: doc.createdAt,
    updatedAt: doc.updatedAt,
  };
}

export default mongoose.models.Product || mongoose.model('Product', productSchema);
