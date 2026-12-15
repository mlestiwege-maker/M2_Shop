// backend/models/auditLogModel.js — trail of administrative actions.
import mongoose from 'mongoose';

const auditLogSchema = new mongoose.Schema(
  {
    actor: { type: mongoose.Schema.Types.ObjectId, ref: 'User', required: true, index: true },
    actorName: { type: String, trim: true, default: '' },
    action: { type: String, required: true, trim: true, maxlength: 80, index: true },
    entity: { type: String, trim: true, maxlength: 60, default: '' },
    entityId: { type: String, trim: true, maxlength: 80, default: '' },
    meta: { type: mongoose.Schema.Types.Mixed, default: {} },
  },
  { timestamps: true },
);

/** Fire-and-forget: auditing must never break the audited operation. */
export async function logAudit(req, action, entity = '', entityId = '', meta = {}) {
  try {
    await mongoose.model('AuditLog').create({
      actor: req.user?.id,
      actorName: req.user?.fullName || '',
      action,
      entity,
      entityId: String(entityId || ''),
      meta,
    });
  } catch (err) {
    console.error('audit log failed:', err.message);
  }
}

export default mongoose.models.AuditLog || mongoose.model('AuditLog', auditLogSchema);
