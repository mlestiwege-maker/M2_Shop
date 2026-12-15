// backend/models/settingsModel.js — singleton store settings (admin-editable).
import mongoose from 'mongoose';
import { DELIVERY_FEE, FREE_DELIVERY_THRESHOLD } from './orderModel.js';

const settingsSchema = new mongoose.Schema(
  {
    key: { type: String, required: true, unique: true, default: 'store' },
    storeName: { type: String, trim: true, maxlength: 80, default: 'M2 Shop' },
    supportEmail: { type: String, trim: true, maxlength: 120, default: '' },
    supportPhone: { type: String, trim: true, maxlength: 40, default: '' },
    whatsappNumber: { type: String, trim: true, maxlength: 40, default: '' },
    deliveryFee: { type: Number, min: 0, default: DELIVERY_FEE },
    freeDeliveryThreshold: { type: Number, min: 0, default: FREE_DELIVERY_THRESHOLD },
    bankTransferInstructions: { type: String, trim: true, maxlength: 1000, default: '' },
  },
  { timestamps: true },
);

export async function getStoreSettings() {
  let settings = await mongoose.model('StoreSettings').findOne({ key: 'store' });
  if (!settings) {
    settings = await mongoose.model('StoreSettings').create({ key: 'store' });
  }
  return settings;
}

export function serializeSettings(s) {
  const doc = typeof s.toObject === 'function' ? s.toObject() : { ...s };
  return {
    storeName: doc.storeName,
    supportEmail: doc.supportEmail || '',
    supportPhone: doc.supportPhone || '',
    whatsappNumber: doc.whatsappNumber || '',
    deliveryFee: doc.deliveryFee,
    freeDeliveryThreshold: doc.freeDeliveryThreshold,
    bankTransferInstructions: doc.bankTransferInstructions || '',
    updatedAt: doc.updatedAt,
  };
}

export default mongoose.models.StoreSettings ||
  mongoose.model('StoreSettings', settingsSchema);
