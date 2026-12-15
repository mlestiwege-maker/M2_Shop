// backend/middleware/optionalAuth.js
// Attaches the user when a valid Bearer token is present, but never rejects.
// Used on endpoints that work anonymously yet get better with an identity
// (e.g. RFQ submission records the requesting user when signed in).
import jwt from 'jsonwebtoken';
import User from '../models/userModel.js';

export default async function optionalAuth(req, _res, next) {
  const header = req.header('Authorization') || '';
  const [scheme, token] = header.split(' ');
  if (scheme !== 'Bearer' || !token) return next();
  try {
    const decoded = jwt.verify(token, process.env.JWT_SECRET);
    const user = await User.findById(decoded.id).select('fullName email role');
    if (user) {
      req.user = { id: String(user._id), ...user.toObject() };
      req.user.id = String(user._id);
    }
  } catch {
    // Invalid token on an optional-auth route: proceed anonymously.
  }
  return next();
}
