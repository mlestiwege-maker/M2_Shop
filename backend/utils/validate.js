// backend/utils/validate.js — small shared validation helpers (no extra deps).
const EMAIL_RE = /^[^\s@]+@[^\s@]+\.[^\s@]{2,}$/;

export const isValidEmail = (email) =>
  typeof email === 'string' && email.length <= 254 && EMAIL_RE.test(email.trim());

export const normalizeEmail = (email) =>
  typeof email === 'string' ? email.trim().toLowerCase() : '';

export const PASSWORD_MIN_LENGTH = 8;

export const validatePassword = (password) => {
  if (typeof password !== 'string' || password.length < PASSWORD_MIN_LENGTH) {
    return `Password must be at least ${PASSWORD_MIN_LENGTH} characters`;
  }
  if (password.length > 128) return 'Password must be at most 128 characters';
  return null;
};

/** Parse ?page=&limit= with sane bounds. */
export const parsePagination = (req, { defaultLimit = 20, maxLimit = 50 } = {}) => {
  const page = Math.max(1, Number.parseInt(req.query.page, 10) || 1);
  const limit = Math.min(maxLimit, Math.max(1, Number.parseInt(req.query.limit, 10) || defaultLimit));
  return { page, limit, skip: (page - 1) * limit };
};

/** Escape user input before embedding in a RegExp (search must be literal, not regex). */
export const escapeRegExp = (value) =>
  String(value).replace(/[.*+?^${}()|[\]\\]/g, '\\$&');

/** Trim + length-cap a string field; returns null when invalid. */
export const cleanString = (value, { max = 1000, required = false } = {}) => {
  if (typeof value !== 'string') return required ? null : '';
  const cleaned = value.trim().slice(0, max);
  if (required && !cleaned) return null;
  return cleaned;
};

/** Coerce to a finite non-negative number, or null. */
export const cleanPrice = (value) => {
  const n = Number(value);
  return Number.isFinite(n) && n >= 0 ? Math.round(n * 100) / 100 : null;
};

export const cleanQuantity = (value, { min = 1, max = 999 } = {}) => {
  const n = Number.parseInt(value, 10);
  return Number.isInteger(n) && n >= min && n <= max ? n : null;
};
