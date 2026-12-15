// backend/controllers/userController.js — profile + saved addresses.
import User, { publicUser } from '../models/userModel.js';
import { asyncHandler, HttpError } from '../utils/asyncHandler.js';
import { cleanString, validatePassword } from '../utils/validate.js';

async function loadUser(req) {
  const user = await User.findById(req.user.id);
  if (!user) throw new HttpError(404, 'User not found');
  return user;
}

function cleanAddress(body) {
  const street = cleanString(body?.street, { max: 200, required: true });
  const city = cleanString(body?.city, { max: 80, required: true });
  if (!street || !city) throw new HttpError(400, 'Street address and city are required');
  return {
    label: cleanString(body.label, { max: 40 }) || 'Home',
    fullName: cleanString(body.fullName, { max: 80 }),
    phone: cleanString(body.phone, { max: 30 }),
    street,
    city,
    state: cleanString(body.state, { max: 80 }),
    postalCode: cleanString(body.postalCode, { max: 20 }),
    country: cleanString(body.country, { max: 80 }),
  };
}

// GET /api/user
export const getProfile = asyncHandler(async (req, res) => {
  const user = await loadUser(req);
  res.json(publicUser(user));
});

// PUT /api/user { fullName?, profilePicUrl? }
export const updateProfile = asyncHandler(async (req, res) => {
  const user = await loadUser(req);
  const fullName = cleanString(req.body?.fullName, { max: 80 });
  if (req.body?.fullName !== undefined && !fullName) {
    throw new HttpError(400, 'Full name cannot be empty');
  }
  if (fullName) user.fullName = fullName;
  if (typeof req.body?.profilePicUrl === 'string') {
    user.profilePicUrl = req.body.profilePicUrl.slice(0, 500) || null;
  }
  await user.save();
  res.json(publicUser(user));
});

// PUT /api/user/password { currentPassword, newPassword, confirmPassword }
export const changePassword = asyncHandler(async (req, res) => {
  const { currentPassword, newPassword, confirmPassword } = req.body || {};
  if (!currentPassword || !newPassword || !confirmPassword) {
    throw new HttpError(400, 'Current password, new password and confirmation are required');
  }
  const pwError = validatePassword(newPassword);
  if (pwError) throw new HttpError(400, pwError);
  if (newPassword !== confirmPassword) throw new HttpError(400, 'Passwords do not match');

  const user = await loadUser(req);
  if (!(await user.matchPassword(currentPassword))) {
    throw new HttpError(401, 'Current password is incorrect');
  }
  user.password = newPassword;
  await user.save();
  res.json({ message: 'Password changed successfully' });
});

// POST /api/user/addresses
export const addAddress = asyncHandler(async (req, res) => {
  const user = await loadUser(req);
  if (user.addresses.length >= 10) throw new HttpError(400, 'Maximum of 10 saved addresses');
  user.addresses.push(cleanAddress(req.body));
  await user.save();
  const saved = user.addresses[user.addresses.length - 1];
  res.status(201).json(saved);
});

// DELETE /api/user/addresses/:addressId
export const deleteAddress = asyncHandler(async (req, res) => {
  const user = await loadUser(req);
  const before = user.addresses.length;
  user.addresses = user.addresses.filter((a) => String(a._id) !== req.params.addressId);
  if (user.addresses.length === before) throw new HttpError(404, 'Address not found');
  await user.save();
  res.json({ message: 'Address removed' });
});
