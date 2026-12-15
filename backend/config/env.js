// backend/config/env.js — fail fast with a readable message, not per-request 500s.
export function assertRequiredEnv() {
  const required = ['MONGO_URI', 'JWT_SECRET'];
  const missing = required.filter((k) => !process.env[k]?.trim());
  if (missing.length) {
    throw new Error(
      `Missing required environment variable(s): ${missing.join(', ')}. ` +
        'Copy backend/.env.example to backend/.env and fill them in.',
    );
  }
  if (process.env.JWT_SECRET.length < 16) {
    throw new Error('JWT_SECRET is too short (minimum 16 characters). Use a long random secret.');
  }
}

export const isProduction = () => process.env.NODE_ENV === 'production';
