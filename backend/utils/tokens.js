// backend/utils/tokens.js
import crypto from 'node:crypto';
import jwt from 'jsonwebtoken';

export const signAuthToken = (userId) =>
  jwt.sign({ id: String(userId) }, process.env.JWT_SECRET, {
    expiresIn: process.env.JWT_EXPIRES_IN || '7d',
  });

/** One-time secrets (password reset): store only the SHA-256 hash in the DB. */
export const hashToken = (raw) => crypto.createHash('sha256').update(String(raw)).digest('hex');

export const generateResetToken = () => crypto.randomBytes(32).toString('hex');
