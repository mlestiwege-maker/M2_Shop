// backend/controllers/categoryController.js
import Category from '../models/categoryModel.js';
import Product from '../models/productModel.js';
import { asyncHandler, HttpError } from '../utils/asyncHandler.js';
import { cleanString } from '../utils/validate.js';
import { logAudit } from '../models/auditLogModel.js';

// GET /api/categories — includes live product counts for the category grid.
export const listCategories = asyncHandler(async (_req, res) => {
  const categories = await Category.find().sort({ sortOrder: 1, name: 1 }).lean();
  const counts = await Product.aggregate([
    { $group: { _id: '$category', count: { $sum: 1 } } },
  ]);
  const countByName = new Map(counts.map((c) => [c._id, c.count]));
  res.json(
    categories.map((c) => ({
      id: String(c._id),
      name: c.name,
      slug: c.slug,
      description: c.description || '',
      icon: c.icon || 'shopping_bag',
      parent: c.parent ? String(c.parent) : null,
      productCount: countByName.get(c.name) || 0,
    })),
  );
});

// POST /api/categories (admin)
export const createCategory = asyncHandler(async (req, res) => {
  const name = cleanString(req.body?.name, { max: 60, required: true });
  if (!name) throw new HttpError(400, 'Category name is required');
  const existing = await Category.findOne({ name });
  if (existing) throw new HttpError(409, 'Category already exists');
  let parent = null;
  if (req.body?.parentId) {
    const parentDoc = await Category.findById(req.body.parentId).catch(() => null);
    if (!parentDoc) throw new HttpError(400, 'Parent category not found');
    parent = parentDoc._id;
  }
  const category = await Category.create({
    name,
    description: cleanString(req.body?.description, { max: 300 }),
    icon: cleanString(req.body?.icon, { max: 40 }) || 'shopping_bag',
    sortOrder: Number(req.body?.sortOrder) || 0,
    parent,
  });
  await logAudit(req, 'category.create', 'category', category._id, { name });
  res.status(201).json(category);
});
