// backend/controllers/reviewController.js
import mongoose from 'mongoose';
import Review, { serializeReview } from '../models/reviewModel.js';
import Product from '../models/productModel.js';
import { asyncHandler, HttpError } from '../utils/asyncHandler.js';
import { cleanString } from '../utils/validate.js';

function assertProductId(id) {
  if (!mongoose.isValidObjectId(id)) throw new HttpError(404, 'Product not found');
}

// GET /api/products/:productId/reviews
export const listReviews = asyncHandler(async (req, res) => {
  assertProductId(req.params.productId);
  const reviews = await Review.find({ product: req.params.productId })
    .populate('user', 'fullName')
    .sort({ createdAt: -1 })
    .limit(100);
  res.json(reviews.map(serializeReview));
});

// POST /api/products/:productId/reviews (auth) — one review per user per product; re-posting updates it.
export const upsertReview = asyncHandler(async (req, res) => {
  assertProductId(req.params.productId);
  const rating = Number(req.body?.rating);
  if (!Number.isInteger(rating) || rating < 1 || rating > 5) {
    throw new HttpError(400, 'Rating must be a whole number between 1 and 5');
  }
  const product = await Product.findById(req.params.productId);
  if (!product) throw new HttpError(404, 'Product not found');

  const comment = cleanString(req.body?.comment, { max: 1000 });
  const review = await Review.findOneAndUpdate(
    { product: product._id, user: req.user.id },
    { rating, comment },
    { new: true, upsert: true, runValidators: true, setDefaultsOnInsert: true },
  ).populate('user', 'fullName');

  // findOneAndUpdate triggers model hooks only for findOneAndUpdate event — recalc explicitly to be safe.
  const stats = await Review.aggregate([
    { $match: { product: product._id } },
    { $group: { _id: '$product', average: { $avg: '$rating' }, count: { $sum: 1 } } },
  ]);
  if (stats.length) {
    product.ratingAverage = Math.round(stats[0].average * 10) / 10;
    product.ratingCount = stats[0].count;
    await product.save();
  }
  res.status(201).json(serializeReview(review));
});

// DELETE /api/products/:productId/reviews/:reviewId (author or admin)
export const deleteReview = asyncHandler(async (req, res) => {
  assertProductId(req.params.productId);
  const review = await Review.findOne({ _id: req.params.reviewId, product: req.params.productId });
  if (!review) throw new HttpError(404, 'Review not found');
  if (req.user.role !== 'admin' && String(review.user) !== String(req.user.id)) {
    throw new HttpError(403, 'You can only delete your own reviews');
  }
  await review.deleteOne();
  const product = await Product.findById(req.params.productId);
  if (product) {
    const stats = await Review.aggregate([
      { $match: { product: product._id } },
      { $group: { _id: '$product', average: { $avg: '$rating' }, count: { $sum: 1 } } },
    ]);
    product.ratingAverage = stats.length ? Math.round(stats[0].average * 10) / 10 : 0;
    product.ratingCount = stats.length ? stats[0].count : 0;
    await product.save();
  }
  res.json({ message: 'Review deleted' });
});
