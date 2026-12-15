// backend/controllers/authController.js
import User, { publicUser, generateReferralCode, LOYALTY_EARN_PER_DOLLAR } from '../models/userModel.js';
import { asyncHandler, HttpError } from '../utils/asyncHandler.js';
import { signAuthToken, generateResetToken, hashToken } from '../utils/tokens.js';
import { isValidEmail, normalizeEmail, validatePassword, cleanString } from '../utils/validate.js';
import { sendPasswordResetEmail } from '../utils/mail.js';

const RESET_TTL_MS = 30 * 60 * 1000;

const authResponse = (res, status, user) =>
  res.status(status).json({
    message: status === 201 ? 'User registered successfully' : 'Login successful',
    token: signAuthToken(user._id),
    user: publicUser(user),
  });

// POST /api/auth/register { fullName, email, password, confirmPassword, role? }
export const register = asyncHandler(async (req, res) => {
  const { fullName, password, confirmPassword } = req.body || {};
  const email = normalizeEmail(req.body?.email);
  const name = cleanString(fullName, { max: 80, required: true });

  if (!name || !email || !password || !confirmPassword) {
    throw new HttpError(400, 'Full name, email, password and password confirmation are required');
  }
  if (!isValidEmail(email)) throw new HttpError(400, 'Please enter a valid email address');
  const pwError = validatePassword(password);
  if (pwError) throw new HttpError(400, pwError);
  if (password !== confirmPassword) throw new HttpError(400, 'Passwords do not match');

  // Self-service accounts may be buyers or suppliers — never admins.
  const role = req.body.role === 'supplier' ? 'supplier' : 'buyer';

  const existing = await User.findOne({ email });
  if (existing) throw new HttpError(409, 'Email already registered');

  // Referral: optional code from the signup form. Both sides earn a welcome
  // bonus of 50 loyalty points when the code resolves to a real account.
  const referralCodeInput = typeof req.body.referralCode === 'string'
    ? req.body.referralCode.trim().toUpperCase()
    : '';
  const referrer = referralCodeInput
    ? await User.findOne({ referralCode: referralCodeInput })
    : null;
  const REFERRAL_BONUS_POINTS = 50 * LOYALTY_EARN_PER_DOLLAR;

  let ownReferralCode = generateReferralCode(name);
  for (let attempt = 0; attempt < 5; attempt++) {
    // eslint-disable-next-line no-await-in-loop
    if (!(await User.exists({ referralCode: ownReferralCode }))) break;
    ownReferralCode = generateReferralCode(name);
  }

  const user = await User.create({
    fullName: name,
    email,
    password,
    role,
    referralCode: ownReferralCode,
    referredBy: referrer?._id || null,
    loyaltyPoints: referrer ? REFERRAL_BONUS_POINTS : 0,
  });

  if (referrer) {
    referrer.loyaltyPoints = (referrer.loyaltyPoints || 0) + REFERRAL_BONUS_POINTS;
    await referrer.save();
  }

  authResponse(res, 201, user);
});

// POST /api/auth/login { email, password }
export const login = asyncHandler(async (req, res) => {
  const email = normalizeEmail(req.body?.email);
  const { password } = req.body || {};
  if (!email || !password) throw new HttpError(400, 'Email and password are required');

  const user = await User.findOne({ email });
  // Run the same error for unknown email and wrong password (no account enumeration).
  if (!user || !(await user.matchPassword(password))) {
    throw new HttpError(401, 'Invalid email or password');
  }
  authResponse(res, 200, user);
});

// POST /api/auth/forgot-password { email }
// Always responds the same way so attackers cannot probe which emails exist.
export const forgotPassword = asyncHandler(async (req, res) => {
  const email = normalizeEmail(req.body?.email);
  if (isValidEmail(email)) {
    const user = await User.findOne({ email }).select('+resetPasswordTokenHash +resetPasswordExpiresAt');
    if (user) {
      const rawToken = generateResetToken();
      user.resetPasswordTokenHash = hashToken(rawToken);
      user.resetPasswordExpiresAt = new Date(Date.now() + RESET_TTL_MS);
      await user.save();
      const sent = await sendPasswordResetEmail(email, rawToken).catch((e) => {
        console.error('password reset mail failed:', e.message);
        return false;
      });
      // Local development convenience only — never in production.
      if (process.env.NODE_ENV === 'development') {
        return res.json({
          message: 'If an account exists for that email, a reset code has been sent.',
          devResetToken: rawToken,
          devEmailSent: sent,
        });
      }
    }
  }
  return res.json({ message: 'If an account exists for that email, a reset code has been sent.' });
});

// POST /api/auth/reset-password { token, password, confirmPassword }
export const resetPassword = asyncHandler(async (req, res) => {
  const { token, password, confirmPassword } = req.body || {};
  if (!token || !password || !confirmPassword) {
    throw new HttpError(400, 'Reset code, password and password confirmation are required');
  }
  const pwError = validatePassword(password);
  if (pwError) throw new HttpError(400, pwError);
  if (password !== confirmPassword) throw new HttpError(400, 'Passwords do not match');

  const user = await User.findOne({
    resetPasswordTokenHash: hashToken(token),
    resetPasswordExpiresAt: { $gt: new Date() },
  }).select('+resetPasswordTokenHash +resetPasswordExpiresAt');
  if (!user) throw new HttpError(400, 'This reset code is invalid or has expired');

  user.password = password; // hashed by pre-save hook
  user.resetPasswordTokenHash = undefined;
  user.resetPasswordExpiresAt = undefined;
  await user.save();
  return authResponse(res, 200, user);
});

// POST /api/auth/logout — stateless JWTs are discarded client-side.
export const logout = asyncHandler(async (_req, res) => {
  res.json({ message: 'Logout successful' });
});
