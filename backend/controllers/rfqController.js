// backend/controllers/rfqController.js
import RFQ from '../models/rfqModel.js';
import { asyncHandler, HttpError } from '../utils/asyncHandler.js';
import { cleanString, isValidEmail, normalizeEmail, cleanPrice, cleanQuantity } from '../utils/validate.js';

// POST /api/rfqs (public RFQ form, validated)
export const createRfq = asyncHandler(async (req, res) => {
  const email = normalizeEmail(req.body?.email);
  const buyerName = cleanString(req.body?.buyerName, { max: 80, required: true });
  const productName = cleanString(req.body?.productName, { max: 150, required: true });
  const quantity = cleanQuantity(req.body?.quantity);
  if (!buyerName || !isValidEmail(email) || !productName || !quantity) {
    throw new HttpError(400, 'buyerName, a valid email, productName and quantity are required');
  }
  const targetPrice = req.body?.targetPrice != null ? cleanPrice(req.body.targetPrice) : null;
  const rfq = await RFQ.create({
    user: req.user?.id || null,
    buyerName,
    email,
    productName,
    quantity,
    targetPrice,
    destinationCountry: cleanString(req.body?.destinationCountry, { max: 80 }),
    notes: cleanString(req.body?.notes, { max: 2000 }),
  });
  res.status(201).json({ message: 'RFQ created successfully', data: rfq });
});

// GET /api/rfqs — staff see all; signed-in buyers see their own.
export const listRfqs = asyncHandler(async (req, res) => {
  const privileged = req.user && (req.user.role === 'admin' || req.user.role === 'supplier');
  const filter = privileged
    ? {}
    : { $or: [{ user: req.user.id }, { email: req.user.email }] };
  const rfqs = await RFQ.find(filter).sort({ createdAt: -1 }).limit(100);
  res.json(rfqs);
});
