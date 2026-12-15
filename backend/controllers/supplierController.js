// backend/controllers/supplierController.js
// Read-only directory: defaults are created by the seed script, never as a
// side effect of a GET request.
import Supplier from '../models/supplierModel.js';
import { asyncHandler, HttpError } from '../utils/asyncHandler.js';
import { cleanString } from '../utils/validate.js';

// GET /api/suppliers (public business directory)
export const listSuppliers = asyncHandler(async (_req, res) => {
  const suppliers = await Supplier.find().sort({ rating: -1, createdAt: -1 }).limit(100);
  res.json(suppliers);
});

// POST /api/suppliers (admin)
export const createSupplier = asyncHandler(async (req, res) => {
  const name = cleanString(req.body?.name, { max: 150, required: true });
  if (!name) throw new HttpError(400, 'Supplier name is required');
  const rating = Number(req.body?.rating);
  const supplier = await Supplier.create({
    name,
    country: cleanString(req.body?.country, { max: 80 }),
    category: cleanString(req.body?.category, { max: 60 }),
    rating: Number.isFinite(rating) ? Math.min(5, Math.max(0, rating)) : 4.5,
    verified: req.body?.verified === true,
    minOrderQty: Math.max(1, Number.parseInt(req.body?.minOrderQty, 10) || 100),
    yearsInBusiness: Math.max(0, Number.parseInt(req.body?.yearsInBusiness, 10) || 1),
  });
  res.status(201).json(supplier);
});
