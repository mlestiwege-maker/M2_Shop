// backend/routes/userRoutes.js
import { Router } from 'express';
import auth from '../middleware/authMiddleware.js';
import {
  getProfile,
  updateProfile,
  changePassword,
  addAddress,
  deleteAddress,
} from '../controllers/userController.js';

const router = Router();

router.get('/', auth, getProfile);
router.put('/', auth, updateProfile);
router.put('/password', auth, changePassword);
router.post('/addresses', auth, addAddress);
router.delete('/addresses/:addressId', auth, deleteAddress);

export default router;
