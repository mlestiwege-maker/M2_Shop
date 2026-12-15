// backend/controllers/adminController.js — dashboard data + staff actions.
import mongoose from 'mongoose';
import User, { publicUser } from '../models/userModel.js';
import Product from '../models/productModel.js';
import Order, { serializeOrder } from '../models/orderModel.js';
import Review, { serializeReview } from '../models/reviewModel.js';
import AuditLog from '../models/auditLogModel.js';
import { logAudit } from '../models/auditLogModel.js';
import { asyncHandler, HttpError } from '../utils/asyncHandler.js';
import { parsePagination } from '../utils/validate.js';

const round2 = (n) => Math.round(n * 100) / 100;

// GET /api/admin/stats (admin)
export const getStats = asyncHandler(async (_req, res) => {
  const now = new Date();
  const startOfToday = new Date(now); startOfToday.setHours(0, 0, 0, 0);
  const sevenDaysAgo = new Date(now.getTime() - 7 * 86400000);

  const [revenueAll, revenueToday, orderCounts, recentOrders, customerCount, productCount, lowStock, bestSellers, daily] =
    await Promise.all([
      Order.aggregate([
        { $match: { status: { $ne: 'cancelled' } } },
        { $group: { _id: null, total: { $sum: '$total' } } },
      ]),
      Order.aggregate([
        { $match: { status: { $ne: 'cancelled' }, createdAt: { $gte: startOfToday } } },
        { $group: { _id: null, total: { $sum: '$total' } } },
      ]),
      Order.aggregate([{ $group: { _id: '$status', count: { $sum: 1 } } }]),
      Order.find().sort({ createdAt: -1 }).limit(10),
      User.countDocuments({ role: 'buyer' }),
      Product.countDocuments(),
      Product.find({ stock: { $lte: 5 } }).sort({ stock: 1 }).limit(20).lean(),
      Product.aggregate([
        { $group: { _id: '$_id', name: { $first: '$name' }, soldCount: { $sum: '$soldCount' }, price: { $first: '$price' } } },
        { $sort: { soldCount: -1 } },
        { $limit: 5 },
      ]),
      Order.aggregate([
        { $match: { status: { $ne: 'cancelled' }, createdAt: { $gte: sevenDaysAgo } } },
        {
          $group: {
            _id: { $dateToString: { format: '%Y-%m-%d', date: '$createdAt' } },
            revenue: { $sum: '$total' },
            orders: { $sum: 1 },
          },
        },
        { $sort: { _id: 1 } },
      ]),
    ]);

  const byStatus = {};
  for (const row of orderCounts) byStatus[row._id] = row.count;
  const totalOrders = Object.values(byStatus).reduce((a, b) => a + b, 0);

  res.json({
    revenueAllTime: round2(revenueAll[0]?.total || 0),
    revenueToday: round2(revenueToday[0]?.total || 0),
    ordersTotal: totalOrders,
    ordersToday: byStatus ? await Order.countDocuments({ createdAt: { $gte: startOfToday } }) : 0,
    ordersByStatus: byStatus,
    customers: customerCount,
    products: productCount,
    lowStock: lowStock.map((p) => ({ id: String(p._id), name: p.name, stock: p.stock, category: p.category })),
    bestSellers: bestSellers.map((p) => ({ id: String(p._id), name: p.name, soldCount: p.soldCount, price: p.price })),
    last7Days: daily.map((d) => ({ date: d._id, revenue: round2(d.revenue), orders: d.orders })),
    recentOrders: recentOrders.map(serializeOrder),
  });
});

// GET /api/admin/users?page=&limit= (admin)
export const listUsers = asyncHandler(async (req, res) => {
  const { page, limit, skip } = parsePagination(req);
  const [users, total] = await Promise.all([
    User.find().sort({ createdAt: -1 }).skip(skip).limit(limit),
    User.countDocuments(),
  ]);
  res.json({
    users: users.map(publicUser),
    page,
    limit,
    total,
    totalPages: Math.max(1, Math.ceil(total / limit)),
  });
});

// PATCH /api/admin/users/:id/role (admin) { role }
export const setUserRole = asyncHandler(async (req, res) => {
  if (!mongoose.isValidObjectId(req.params.id)) throw new HttpError(404, 'User not found');
  const role = req.body?.role;
  if (!['buyer', 'supplier', 'admin'].includes(role)) {
    throw new HttpError(400, 'role must be buyer, supplier or admin');
  }
  const user = await User.findById(req.params.id);
  if (!user) throw new HttpError(404, 'User not found');

  if (user.role === 'admin' && role !== 'admin') {
    const adminCount = await User.countDocuments({ role: 'admin' });
    if (adminCount <= 1) throw new HttpError(400, 'Cannot demote the last administrator');
    if (String(user._id) === String(req.user.id)) {
      throw new HttpError(400, 'You cannot demote your own account');
    }
  }

  const previousRole = user.role;
  user.role = role;
  await user.save();
  await logAudit(req, 'user.role_change', 'user', user._id, { from: previousRole, to: role });
  res.json(publicUser(user));
});

// GET /api/admin/reviews (admin) — moderation queue, newest first
export const listAllReviews = asyncHandler(async (_req, res) => {
  const reviews = await Review.find()
    .populate('user', 'fullName')
    .populate('product', 'name')
    .sort({ createdAt: -1 })
    .limit(100);
  res.json(
    reviews.map((r) => ({
      ...serializeReview(r),
      productName: r.product?.name || '',
    })),
  );
});

// DELETE /api/admin/reviews/:id (admin)
export const deleteReviewAdmin = asyncHandler(async (req, res) => {
  if (!mongoose.isValidObjectId(req.params.id)) throw new HttpError(404, 'Review not found');
  const review = await Review.findById(req.params.id);
  if (!review) throw new HttpError(404, 'Review not found');
  const productId = review.product;
  await review.deleteOne();
  const stats = await Review.aggregate([
    { $match: { product: productId } },
    { $group: { _id: '$product', average: { $avg: '$rating' }, count: { $sum: 1 } } },
  ]);
  await Product.findByIdAndUpdate(productId, {
    ratingAverage: stats.length ? Math.round(stats[0].average * 10) / 10 : 0,
    ratingCount: stats.length ? stats[0].count : 0,
  });
  await logAudit(req, 'review.delete', 'review', req.params.id, {});
  res.json({ message: 'Review deleted' });
});

// GET /api/admin/audit (admin)
export const listAuditLog = asyncHandler(async (_req, res) => {
  const entries = await AuditLog.find().sort({ createdAt: -1 }).limit(100).lean();
  res.json(
    entries.map((e) => ({
      id: String(e._id),
      actorName: e.actorName || '',
      action: e.action,
      entity: e.entity,
      entityId: e.entityId,
      meta: e.meta || {},
      createdAt: e.createdAt,
    })),
  );
});
