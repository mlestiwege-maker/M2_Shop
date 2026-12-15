// backend/middleware/authMiddleware.js
// Verifies the JWT, then loads a minimal user document so role checks always
// reflect the database (role changes take effect immediately, not at next login).
import jwt from 'jsonwebtoken';
import User from '../models/userModel.js';

export default async function auth(req, res, next) {
  const header = req.header('Authorization') || '';
  const [scheme, token] = header.split(' ');
  if (scheme !== 'Bearer' || !token) {
    return res.status(401).json({ error: 'Authentication required' });
  }
  try {
    const decoded = jwt.verify(token, process.env.JWT_SECRET);
    const user = await User.findById(decoded.id).select('fullName email role profilePicUrl');
    if (!user) return res.status(401).json({ error: 'Account no longer exists' });
    req.user = { id: String(user._id), ...user.toObject() };
    req.user.id = String(user._id);
    delete req.user.password;
    next();
  } catch {
    return res.status(401).json({ error: 'Token is invalid or expired' });
  }
}
