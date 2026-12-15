// backend/models/productQuestionModel.js — customer Q&A on product pages.
import mongoose from 'mongoose';

const productQuestionSchema = new mongoose.Schema(
  {
    product: { type: mongoose.Schema.Types.ObjectId, ref: 'Product', required: true, index: true },
    user: { type: mongoose.Schema.Types.ObjectId, ref: 'User', required: true, index: true },
    question: { type: String, required: true, trim: true, maxlength: 1000 },
    answer: { type: String, trim: true, maxlength: 2000, default: '' },
    answeredBy: { type: mongoose.Schema.Types.ObjectId, ref: 'User', default: null },
    answeredAt: { type: Date, default: null },
  },
  { timestamps: true },
);

export function serializeQuestion(q) {
  const doc = typeof q.toObject === 'function' ? q.toObject() : { ...q };
  const userName =
    doc.user && typeof doc.user === 'object' ? doc.user.fullName || 'Customer' : 'Customer';
  return {
    id: String(doc._id),
    product: doc.product?._id ? String(doc.product._id) : String(doc.product),
    userName,
    question: doc.question,
    answer: doc.answer || '',
    answeredAt: doc.answeredAt || null,
    createdAt: doc.createdAt,
  };
}

export default mongoose.models.ProductQuestion ||
  mongoose.model('ProductQuestion', productQuestionSchema);
