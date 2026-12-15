// backend/middleware/uploadMiddleware.js
// Hardened uploads: size-capped, extension + mimetype allow-listed, random
// filenames, directory resolved relative to the backend folder (not the cwd)
// and overridable via UPLOAD_DIR.
import multer from 'multer';
import path from 'node:path';
import crypto from 'node:crypto';
import fs from 'node:fs';
import { fileURLToPath } from 'node:url';

const backendRoot = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');
export const uploadsDir = path.resolve(backendRoot, process.env.UPLOAD_DIR || 'uploads');
fs.mkdirSync(uploadsDir, { recursive: true });

const ALLOWED = {
  'image/jpeg': '.jpg',
  'image/png': '.png',
  'image/webp': '.webp',
  'image/gif': '.gif',
};

const storage = multer.diskStorage({
  destination: (_req, _file, cb) => cb(null, uploadsDir),
  filename: (_req, file, cb) => {
    const ext = ALLOWED[file.mimetype] || '.png';
    cb(null, `${crypto.randomUUID()}${ext}`);
  },
});

const fileFilter = (_req, file, cb) => {
  if (ALLOWED[file.mimetype]) cb(null, true);
  else cb(Object.assign(new Error('Only JPG, PNG, WebP or GIF images are allowed'), { status: 400 }));
};

const upload = multer({
  storage,
  fileFilter,
  limits: { fileSize: 5 * 1024 * 1024, files: 1 },
});

export default upload;
