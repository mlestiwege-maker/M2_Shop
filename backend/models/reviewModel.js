// backend/models/reviewModel.js
import mongoose from 'mongoose';
import Product from './productModel.js';

const reviewSchema = new mongoose.Schema(
  {
    product: { type: mongoose.Schema.Types.ObjectId, ref: 'Product', required: true, index: true },
    user: { type: mongoose.Schema.Types.ObjectId, ref: 'User', required: true, index: true },
    rating: { type: Number, required: true, min: 1, max: 5 },
    comment: { type: String, trim: true, maxlength: 1000, default: '' },
  },
  { timestamps: true },
);

reviewSchema.index({ product: 1, user: 1 }, { unique: true });

async function recalcRating(productId) {
  const [stats] = await mongoose.model('Review').aggregate([
    { $match: { product: new mongoose.Types.ObjectId(productId) } },
    { $group: { _id: '$product', average: { $avg: '$rating' }, count: { $sum: 1 } } },
  ]);
  await Product.findByIdAndUpdate(productId, {
    ratingAverage: stats ? Math.round(stats.average * 10) / 10 : 0,
    ratingCount: stats ? stats.count : 0,
  });
}

reviewSchema.post('save', function afterSave() {
  recalcRating(this.product).catch((e) => console.error('rating recalc failed:', e.message));
});
reviewSchema.post('findOneAndDelete', function afterDelete(doc) {
  if (doc) recalcRating(doc.product).catch((e) => console.error('rating recalc failed:', e.message));
});
reviewSchema.post('findOneAndUpdate', function afterUpdate(doc) {
  if (doc) recalcRating(doc.product).catch((e) => console.error('rating recalc failed:', e.message));
});

export function serializeReview(review) {
  const doc = typeof review.toObject === 'function' ? review.toObject() : { ...review };
  return {
    id: String(doc._id),
    product: doc.product?._id ? String(doc.product._id) : String(doc.product),
    user: doc.user?._id
      ? { id: String(doc.user._id), fullName: doc.user.fullName }
      : String(doc.user),
    rating: doc.rating,
    comment: doc.comment || '',
    createdAt: doc.createdAt,
    updatedAt: doc.updatedAt,
  };
}

export default mongoose.models.Review || mongoose.model('Review', reviewSchema);
