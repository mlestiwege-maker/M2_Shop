// backend/routes/authRoutes.js
import { Router } from 'express';
import rateLimit from 'express-rate-limit';
import { register, login, forgotPassword, resetPassword, logout } from '../controllers/authController.js';
import auth from '../middleware/authMiddleware.js';

const router = Router();

// Stricter limits on credential endpoints (brute-force / enumeration defense).
const authLimiter = rateLimit({
  windowMs: 15 * 60 * 1000,
  max: 20,
  standardHeaders: true,
  legacyHeaders: false,
  message: { error: 'Too many attempts. Please try again later.' },
});

router.post('/register', authLimiter, register);
router.post('/login', authLimiter, login);
router.post('/forgot-password', authLimiter, forgotPassword);
router.post('/reset-password', authLimiter, resetPassword);
router.post('/logout', auth, logout);

export default router;
