// backend/routes/stores.js
import { Router } from 'express';
import auth from '../middleware/authMiddleware.js';
import optionalAuth from '../middleware/optionalAuth.js';
import { requireRole } from '../middleware/roles.js';
import upload from '../middleware/uploadMiddleware.js';
import {
  listStores,
  getStore,
  getMyStore,
  createMyStore,
  updateMyStore,
  uploadStoreLogo,
} from '../controllers/storeController.js';

const router = Router();
const canSell = [auth, requireRole('supplier', 'admin')];

router.get('/', listStores);
router.get('/mine', ...canSell, getMyStore);
router.post('/mine', ...canSell, createMyStore);
router.put('/mine', ...canSell, updateMyStore);
router.post('/mine/logo', ...canSell, upload.single('image'), uploadStoreLogo);
router.get('/:slugOrId', optionalAuth, getStore);

export default router;
