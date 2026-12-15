// backend/routes/reviews.js — mounted at /api/products/:productId/reviews
import { Router } from 'express';
import auth from '../middleware/authMiddleware.js';
import { listReviews, upsertReview, deleteReview } from '../controllers/reviewController.js';

const router = Router({ mergeParams: true });

router.get('/', listReviews);
router.post('/', auth, upsertReview);
router.delete('/:reviewId', auth, deleteReview);

export default router;
