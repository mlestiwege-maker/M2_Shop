// backend/middleware/roles.js
export const requireRole = (...roles) => (req, res, next) => {
  if (!req.user) return res.status(401).json({ error: 'Authentication required' });
  if (!roles.includes(req.user.role)) {
    return res.status(403).json({ error: 'You do not have permission to perform this action' });
  }
  return next();
};

export const isPrivileged = (user) => user && (user.role === 'admin' || user.role === 'supplier');
