// backend/controllers/questionController.js — product Q&A.
import mongoose from 'mongoose';
import ProductQuestion, { serializeQuestion } from '../models/productQuestionModel.js';
import Product from '../models/productModel.js';
import { notifyUser } from '../models/notificationModel.js';
import { asyncHandler, HttpError } from '../utils/asyncHandler.js';
import { cleanString } from '../utils/validate.js';

function productIdOf(req) {
  return req.params.productId || req.params.id;
}

function assertProductId(id) {
  if (!mongoose.isValidObjectId(id)) throw new HttpError(404, 'Product not found');
}

// GET /api/products/:productId/questions
export const listQuestions = asyncHandler(async (req, res) => {
  assertProductId(productIdOf(req));
  const questions = await ProductQuestion.find({ product: productIdOf(req) })
    .populate('user', 'fullName')
    .sort({ createdAt: -1 })
    .limit(100);
  res.json(questions.map(serializeQuestion));
});

// POST /api/products/:productId/questions (auth)
export const createQuestion = asyncHandler(async (req, res) => {
  assertProductId(productIdOf(req));
  const question = cleanString(req.body?.question, { max: 1000, required: true });
  if (!question) throw new HttpError(400, 'Question is required');
  const product = await Product.findById(productIdOf(req));
  if (!product) throw new HttpError(404, 'Product not found');

  const created = await ProductQuestion.create({
    product: product._id,
    user: req.user.id,
    question,
  });
  const populated = await created.populate('user', 'fullName');
  if (product.seller && String(product.seller) !== String(req.user.id)) {
    await notifyUser(product.seller, 'question', 'New product question', question.slice(0, 120), '/products');
  }
  res.status(201).json(serializeQuestion(populated));
});

// PATCH /api/products/:productId/questions/:questionId (product owner or admin)
export const answerQuestion = asyncHandler(async (req, res) => {
  assertProductId(productIdOf(req));
  if (!mongoose.isValidObjectId(req.params.questionId)) throw new HttpError(404, 'Question not found');
  const answer = cleanString(req.body?.answer, { max: 2000, required: true });
  if (!answer) throw new HttpError(400, 'Answer is required');

  const product = await Product.findById(productIdOf(req));
  if (!product) throw new HttpError(404, 'Product not found');
  const canAnswer =
    req.user.role === 'admin' ||
    (product.seller && String(product.seller) === String(req.user.id));
  if (!canAnswer) throw new HttpError(403, 'Only the product seller or an admin can answer');

  const question = await ProductQuestion.findOne({
    _id: req.params.questionId,
    product: product._id,
  }).populate('user', 'fullName');
  if (!question) throw new HttpError(404, 'Question not found');

  question.answer = answer;
  question.answeredBy = req.user.id;
  question.answeredAt = new Date();
  await question.save();

  if (String(question.user._id || question.user) !== String(req.user.id)) {
    await notifyUser(question.user._id || question.user, 'question', 'Your question was answered', answer.slice(0, 150), '/products');
  }
  res.json(serializeQuestion(question));
});
