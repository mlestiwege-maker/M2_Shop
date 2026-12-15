// backend/routes/userRoutes.js
import { Router } from 'express';
import auth from '../middleware/authMiddleware.js';
import upload from '../middleware/uploadMiddleware.js';
import {
  getProfile,
  updateProfile,
  changePassword,
  addAddress,
  deleteAddress,
  setAvatarPhoto,
  deleteAccount,
} from '../controllers/userController.js';

const router = Router();

router.get('/', auth, getProfile);
router.put('/', auth, updateProfile);
router.put('/password', auth, changePassword);
router.post('/avatar', auth, upload.single('image'), setAvatarPhoto);
router.delete('/account', auth, deleteAccount);
router.post('/addresses', auth, addAddress);
router.delete('/addresses/:addressId', auth, deleteAddress);

export default router;
