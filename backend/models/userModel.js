// backend/models/userModel.js
import mongoose from 'mongoose';
import bcrypt from 'bcryptjs';

export const addressSchema = new mongoose.Schema(
  {
    label: { type: String, trim: true, maxlength: 40, default: 'Home' },
    fullName: { type: String, trim: true, maxlength: 80 },
    phone: { type: String, trim: true, maxlength: 30 },
    street: { type: String, trim: true, maxlength: 200, required: true },
    city: { type: String, trim: true, maxlength: 80, required: true },
    state: { type: String, trim: true, maxlength: 80 },
    postalCode: { type: String, trim: true, maxlength: 20 },
    country: { type: String, trim: true, maxlength: 80, default: '' },
  },
  { _id: true, timestamps: true },
);

const userSchema = new mongoose.Schema(
  {
    fullName: {
      type: String,
      required: [true, 'Full name is required'],
      trim: true,
      maxlength: 80,
    },
    email: {
      type: String,
      required: [true, 'Email is required'],
      unique: true,
      lowercase: true,
      trim: true,
    },
    password: {
      type: String,
      required: [true, 'Password is required'],
      minlength: [8, 'Password must be at least 8 characters'],
    },
    // buyer: shops · supplier: sells · admin: operates the platform · delivery: courier
    role: {
      type: String,
      enum: ['buyer', 'supplier', 'admin', 'delivery'],
      default: 'buyer',
      index: true,
    },
    profilePicUrl: { type: String, default: null },
    addresses: { type: [addressSchema], default: [] },
    // Loyalty: 1 point per $1 on delivered orders; 100 points = $1.00 off.
    loyaltyPoints: { type: Number, default: 0, min: 0 },
    referralCode: { type: String, unique: true, sparse: true, trim: true, uppercase: true },
    referredBy: { type: mongoose.Schema.Types.ObjectId, ref: 'User', default: null },
    // Password-reset (only the hash + expiry are stored)
    resetPasswordTokenHash: { type: String, select: false },
    resetPasswordExpiresAt: { type: Date, select: false },
  },
  { timestamps: true },
);

userSchema.pre('save', async function hashPassword() {
  if (!this.isModified('password')) return;
  const salt = await bcrypt.genSalt(10);
  this.password = await bcrypt.hash(this.password, salt);
});

userSchema.methods.matchPassword = async function matchPassword(entered) {
  return bcrypt.compare(String(entered), this.password);
};

export const publicUser = (user) => ({
  id: String(user._id),
  fullName: user.fullName,
  email: user.email,
  profilePicUrl: user.profilePicUrl || null,
  role: user.role,
  addresses: user.addresses || [],
  loyaltyPoints: user.loyaltyPoints || 0,
  referralCode: user.referralCode || null,
  createdAt: user.createdAt,
});

export const LOYALTY_POINT_VALUE = 0.01; // $0.01 per point (100 pts = $1)
export const LOYALTY_EARN_PER_DOLLAR = 1;

export function generateReferralCode(fullName = '') {
  const base = fullName.replace(/[^A-Za-z]/g, '').slice(0, 4).toUpperCase() || 'M2';
  const suffix = Math.random().toString(36).slice(2, 6).toUpperCase();
  return `${base}${suffix}`;
}

export default mongoose.models.User || mongoose.model('User', userSchema);
