// backend/controllers/settingsController.js — store settings.
import { getStoreSettings, serializeSettings } from '../models/settingsModel.js';
import { logAudit } from '../models/auditLogModel.js';
import { asyncHandler, HttpError } from '../utils/asyncHandler.js';
import { cleanString, cleanPrice, isValidEmail } from '../utils/validate.js';

// GET /api/settings (public — the app needs delivery fees/support contacts)
export const getSettings = asyncHandler(async (_req, res) => {
  res.json(serializeSettings(await getStoreSettings()));
});

// PATCH /api/settings (admin)
export const updateSettings = asyncHandler(async (req, res) => {
  const settings = await getStoreSettings();
  const body = req.body || {};

  if (body.storeName !== undefined) {
    const v = cleanString(body.storeName, { max: 80 });
    if (!v) throw new HttpError(400, 'Store name cannot be empty');
    settings.storeName = v;
  }
  if (body.supportEmail !== undefined) {
    const v = (body.supportEmail || '').trim();
    if (v && !isValidEmail(v)) throw new HttpError(400, 'Support email must be a valid email address');
    settings.supportEmail = v;
  }
  if (body.supportPhone !== undefined) settings.supportPhone = cleanString(body.supportPhone, { max: 40 });
  if (body.whatsappNumber !== undefined) settings.whatsappNumber = cleanString(body.whatsappNumber, { max: 40 });
  if (body.bankTransferInstructions !== undefined) {
    settings.bankTransferInstructions = cleanString(body.bankTransferInstructions, { max: 1000 });
  }
  if (body.deliveryFee !== undefined) {
    const v = cleanPrice(body.deliveryFee);
    if (v == null) throw new HttpError(400, 'Delivery fee must be a valid amount');
    settings.deliveryFee = v;
  }
  if (body.freeDeliveryThreshold !== undefined) {
    const v = cleanPrice(body.freeDeliveryThreshold);
    if (v == null) throw new HttpError(400, 'Free-delivery threshold must be a valid amount');
    settings.freeDeliveryThreshold = v;
  }

  if (body.commissionPercent !== undefined) {
    const v = Number(body.commissionPercent);
    if (!Number.isFinite(v) || v < 0 || v > 90) throw new HttpError(400, 'Commission must be between 0 and 90 (%)');
    settings.commissionPercent = v;
  }
  if (body.payoutHoldDays !== undefined) {
    const v = Number.parseInt(body.payoutHoldDays, 10);
    if (!Number.isInteger(v) || v < 0 || v > 90) throw new HttpError(400, 'Payout hold days must be a whole number 0–90');
    settings.payoutHoldDays = v;
  }

  await settings.save();
  await logAudit(req, 'settings.update', 'settings', settings._id, {
    deliveryFee: settings.deliveryFee,
    freeDeliveryThreshold: settings.freeDeliveryThreshold,
  });
  res.json(serializeSettings(settings));
});
