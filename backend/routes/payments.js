// backend/routes/payments.js
import { Router } from 'express';
import auth from '../middleware/authMiddleware.js';
import {
  listPaymentMethods,
  createPaymentIntent,
  confirmPayment,
  stripeWebhook,
} from '../controllers/paymentController.js';

const router = Router();

router.get('/methods', listPaymentMethods);
router.post('/create-intent', auth, createPaymentIntent);
router.post('/confirm', auth, confirmPayment);
// Raw body is parsed in server.js before express.json() for signature checks.
router.post('/webhook', stripeWebhook);

export default router;
