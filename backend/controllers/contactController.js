// backend/controllers/contactController.js
import Contact from '../models/contactModel.js';
import { asyncHandler, HttpError } from '../utils/asyncHandler.js';
import { cleanString, isValidEmail, normalizeEmail } from '../utils/validate.js';

const INQUIRY_TYPES = ['general', 'bulk-order', 'partnership', 'support'];

// POST /api/contact (public contact form, validated + rate-limited by route)
export const createContact = asyncHandler(async (req, res) => {
  const email = normalizeEmail(req.body?.email);
  const contactPerson = cleanString(req.body?.contactPerson, { max: 80, required: true });
  const message = cleanString(req.body?.message, { max: 3000, required: true });
  if (!contactPerson || !isValidEmail(email) || !message) {
    throw new HttpError(400, 'contactPerson, a valid email and message are required');
  }
  const inquiryType = INQUIRY_TYPES.includes(req.body?.inquiryType) ? req.body.inquiryType : 'general';
  const saved = await Contact.create({
    companyName: cleanString(req.body?.companyName, { max: 120 }),
    contactPerson,
    email,
    phone: cleanString(req.body?.phone, { max: 30 }),
    country: cleanString(req.body?.country, { max: 80 }),
    inquiryType,
    message,
  });
  res.status(201).json({ message: 'Contact inquiry submitted', data: saved });
});

// GET /api/contact (admin only — enforced in routes)
export const listContacts = asyncHandler(async (_req, res) => {
  const contacts = await Contact.find().sort({ createdAt: -1 }).limit(100);
  res.json(contacts);
});
