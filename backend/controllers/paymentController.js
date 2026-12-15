// backend/controllers/paymentController.js
// Payment provider abstraction. Cash on Delivery works with zero config.
// Card payments use Stripe when STRIPE_SECRET_KEY is set (test keys work:
// https://docs.stripe.com/keys). The app reads /payments/methods to decide
// which options to show — no fake "success" is ever reported here.
import mongoose from 'mongoose';
import Order from '../models/orderModel.js';
import { asyncHandler, HttpError } from '../utils/asyncHandler.js';

const stripeKey = () => process.env.STRIPE_SECRET_KEY;
const currency = () => (process.env.PAYMENT_CURRENCY || 'usd').toLowerCase();

async function loadStripe() {
  if (!stripeKey()) {
    throw new HttpError(503, 'Card payments are not configured on the server yet. Please use Cash on Delivery.');
  }
  try {
    const { default: Stripe } = await import('stripe');
    return new Stripe(stripeKey());
  } catch {
    throw new HttpError(503, 'Card payments are not configured on the server yet. Please use Cash on Delivery.');
  }
}

async function loadOwnedOrder(req, orderId) {
  if (!mongoose.isValidObjectId(orderId)) throw new HttpError(404, 'Order not found');
  const order = await Order.findById(orderId);
  if (!order || String(order.user) !== String(req.user.id)) {
    throw new HttpError(404, 'Order not found');
  }
  return order;
}

// GET /api/payments/methods
export const listPaymentMethods = asyncHandler(async (_req, res) => {
  res.json({
    methods: [
      { id: 'cod', label: 'Cash on Delivery', description: 'Pay in cash when your order arrives', enabled: true },
      {
        id: 'card',
        label: 'Card',
        description: 'Pay securely by card',
        enabled: Boolean(stripeKey()),
        provider: 'stripe',
      },
    ],
    publishableKey: process.env.STRIPE_PUBLISHABLE_KEY || null,
    currency: currency(),
  });
});

// POST /api/payments/create-intent (auth) { orderId }
export const createPaymentIntent = asyncHandler(async (req, res) => {
  const order = await loadOwnedOrder(req, req.body?.orderId);
  if (order.paymentMethod !== 'card') {
    throw new HttpError(400, 'This order is not a card payment order');
  }
  if (order.paymentStatus === 'paid') throw new HttpError(400, 'This order is already paid');

  const stripe = await loadStripe();
  const amountCents = Math.round(order.total * 100);
  const intent = await stripe.paymentIntents.create({
    amount: amountCents,
    currency: currency(),
    automatic_payment_methods: { enabled: true },
    metadata: { orderId: String(order._id), userId: String(req.user.id) },
  });

  order.paymentIntentId = intent.id;
  await order.save();

  res.json({
    orderId: String(order._id),
    paymentIntentId: intent.id,
    clientSecret: intent.client_secret,
    amount: order.total,
    currency: currency(),
    publishableKey: process.env.STRIPE_PUBLISHABLE_KEY || null,
  });
});

// POST /api/payments/confirm (auth) { orderId, paymentIntentId }
// Fallback confirmation for local dev without a webhook tunnel: re-checks
// the intent with Stripe instead of trusting the client.
export const confirmPayment = asyncHandler(async (req, res) => {
  const order = await loadOwnedOrder(req, req.body?.orderId);
  if (order.paymentStatus === 'paid') {
    return res.json({ message: 'Payment already confirmed', orderId: String(order._id) });
  }
  const stripe = await loadStripe();
  const paymentIntentId = req.body?.paymentIntentId || order.paymentIntentId;
  if (!paymentIntentId) throw new HttpError(400, 'No payment intent to confirm');

  const intent = await stripe.paymentIntents.retrieve(paymentIntentId);
  if (intent.metadata?.orderId !== String(order._id)) {
    throw new HttpError(400, 'Payment does not belong to this order');
  }
  if (intent.status === 'succeeded') {
    order.paymentStatus = 'paid';
    order.paymentIntentId = intent.id;
    await order.save();
    return res.json({ message: 'Payment confirmed', orderId: String(order._id), paid: true });
  }
  throw new HttpError(402, `Payment is not complete (status: ${intent.status})`);
});

// POST /api/payments/webhook (raw body; Stripe-Signature header)
// Handles payment_intent.succeeded / payment_failed. Configure the endpoint
// URL https://<your-domain>/api/payments/webhook in the Stripe dashboard.
export const stripeWebhook = asyncHandler(async (req, res) => {
  const stripe = await loadStripe();
  const secret = process.env.STRIPE_WEBHOOK_SECRET;
  if (!secret) throw new HttpError(503, 'Stripe webhook secret is not configured');

  let event;
  try {
    event = stripe.webhooks.constructEvent(req.body, req.header('stripe-signature'), secret);
  } catch {
    throw new HttpError(400, 'Invalid webhook signature');
  }

  if (event.type === 'payment_intent.succeeded' || event.type === 'payment_intent.payment_failed') {
    const intent = event.data.object;
    const orderId = intent.metadata?.orderId;
    if (orderId && mongoose.isValidObjectId(orderId)) {
      await Order.findByIdAndUpdate(orderId, {
        paymentStatus: event.type === 'payment_intent.succeeded' ? 'paid' : 'failed',
        paymentIntentId: intent.id,
      });
    }
  }
  res.json({ received: true });
});
