// backend/routes/products.js
import { Router } from 'express';
import auth from '../middleware/authMiddleware.js';
import { requireRole } from '../middleware/roles.js';
import upload from '../middleware/uploadMiddleware.js';
import {
  listProducts,
  getProduct,
  createProduct,
  updateProduct,
  deleteProduct,
} from '../controllers/productController.js';
import { listQuestions, createQuestion, answerQuestion } from '../controllers/questionController.js';

const router = Router();
const canSell = [auth, requireRole('supplier', 'admin')];

router.get('/', listProducts);
router.get('/:id', getProduct);
router.get('/:id/questions', listQuestions);
router.post('/:id/questions', auth, createQuestion);
router.patch('/:id/questions/:questionId', auth, answerQuestion);
// JSON bodies work too (multer skips non-multipart requests); image is optional.
router.post('/', ...canSell, upload.single('image'), createProduct);
router.put('/:id', ...canSell, upload.single('image'), updateProduct);
router.delete('/:id', ...canSell, deleteProduct);

export default router;
