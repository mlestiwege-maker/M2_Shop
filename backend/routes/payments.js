// backend/routes/payments.js
import { Router } from 'express';
import auth from '../middleware/authMiddleware.js';
import { requireRole } from '../middleware/roles.js';
import {
  listPaymentMethods,
  listTransactions,
  createPaymentIntent,
  confirmPayment,
  stripeWebhook,
  initiatePaynow,
  pollPaynow,
  paynowResult,
  refundOrderPayment,
} from '../controllers/paymentController.js';

const router = Router();

router.get('/methods', listPaymentMethods);
router.get('/transactions', auth, listTransactions);
router.post('/create-intent', auth, createPaymentIntent);
router.post('/confirm', auth, confirmPayment);
// Raw body is parsed in server.js before express.json() for signature checks.
router.post('/webhook', stripeWebhook);
router.post('/paynow/initiate', auth, initiatePaynow);
router.post('/paynow/poll', auth, pollPaynow);
router.get('/paynow/result', paynowResult);
router.post('/paynow/result', paynowResult);
router.post('/:orderId/refund', auth, requireRole('admin'), refundOrderPayment);

export default router;
