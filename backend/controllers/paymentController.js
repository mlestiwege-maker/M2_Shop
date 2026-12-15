// backend/controllers/paymentController.js
// Payment provider abstraction — every method is verified server-side:
//  • cod            : cash on delivery (recorded pending, collected on delivery)
//  • card           : Stripe PaymentIntents + webhook/confirm verification
//  • ecocash/one money/innbucks : Paynow (Zimbabwe) — requires merchant keys
//  • bank_transfer  : manual instructions from store settings
// A payment is marked `paid` ONLY after the provider confirms it. Every
// attempt is recorded as a PaymentTransaction for the transaction history.
import mongoose from 'mongoose';
import Order from '../models/orderModel.js';
import PaymentTransaction, { serializeTransaction } from '../models/paymentTransactionModel.js';
import { PAYNOW_METHODS } from '../models/orderModel.js';
import { notifyUser } from '../models/notificationModel.js';
import { getStoreSettings, serializeSettings } from '../models/settingsModel.js';
import { logAudit } from '../models/auditLogModel.js';
import SellerOrder from '../models/sellerOrderModel.js';
import { reverseSellerEarnings } from '../utils/marketplace.js';
import { asyncHandler, HttpError } from '../utils/asyncHandler.js';
import { isPaynowConfigured, initiatePaynowTransaction, pollPaynowTransaction, paynowCurrency } from '../utils/paynow.js';

const stripeKey = () => process.env.STRIPE_SECRET_KEY;
const paynowOn = () => isPaynowConfigured();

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

/** Single place that marks an order paid + records/notifies. Idempotent. */
async function markOrderPaid(order, { providerRef = null, source = '' } = {}) {
  if (order.paymentStatus === 'paid') return order;
  order.paymentStatus = 'paid';
  order.paymentIntentId = providerRef || order.paymentIntentId;
  await order.save();

  const txn = providerRef
    ? await PaymentTransaction.findOneAndUpdate(
        { order: order._id, providerRef },
        { status: 'paid', providerRef },
        { upsert: true, new: true, setDefaultsOnInsert: true },
      )
    : null;
  if (!txn) {
    await PaymentTransaction.findOneAndUpdate(
      { order: order._id, status: { $in: ['pending', 'initiated'] } },
      { status: 'paid', providerRef },
      { new: true },
    ).sort({ createdAt: -1 });
  } else {
    await PaymentTransaction.updateMany(
      { order: order._id, _id: { $ne: txn._id }, status: { $in: ['pending', 'initiated'] } },
      { status: 'paid' },
    );
  }

  await notifyUser(
    order.user,
    'payment',
    'Payment confirmed',
    `We received your payment of ${order.total.toFixed(2)} for order ${String(order._id).slice(-8)}.${source ? ` (${source})` : ''}`,
    '/orders',
  );
  return order;
}

// GET /api/payments/methods
export const listPaymentMethods = asyncHandler(async (_req, res) => {
  const settings = serializeSettings(await getStoreSettings()).bankTransferInstructions;
  const paynow = paynowOn();
  const usd = (process.env.PAYMENT_CURRENCY || 'USD').toUpperCase();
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
      {
        id: 'ecocash',
        label: 'EcoCash',
        description: 'Pay with EcoCash mobile money',
        enabled: paynow,
        provider: 'paynow',
      },
      {
        id: 'onemoney',
        label: 'OneMoney',
        description: 'Pay with OneMoney mobile money',
        enabled: paynow,
        provider: 'paynow',
      },
      {
        id: 'innbucks',
        label: 'InnBucks',
        description: 'Pay with InnBucks',
        enabled: paynow,
        provider: 'paynow',
      },
      {
        id: 'bank_transfer',
        label: 'Bank Transfer',
        description: settings ? 'Transfer to our bank account (details shown at checkout)' : 'Bank transfer',
        enabled: true,
        provider: 'bank_transfer',
      },
    ],
    publishableKey: process.env.STRIPE_PUBLISHABLE_KEY || null,
    currency: paynow ? paynowCurrency() : usd,
    paynowConfigured: paynow,
  });
});

// GET /api/payments/transactions — caller's history (admins: ?all=true for all)
export const listTransactions = asyncHandler(async (req, res) => {
  const filter = {};
  if (!(req.user.role === 'admin' && req.query.all === 'true')) {
    filter.user = req.user.id;
  }
  const txns = await PaymentTransaction.find(filter).sort({ createdAt: -1 }).limit(200);
  res.json(txns.map(serializeTransaction));
});

// POST /api/payments/create-intent (auth) { orderId } — Stripe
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
    currency: (process.env.PAYMENT_CURRENCY || 'usd').toLowerCase(),
    automatic_payment_methods: { enabled: true },
    metadata: { orderId: String(order._id), userId: String(req.user.id) },
  });

  order.paymentIntentId = intent.id;
  await order.save();

  await PaymentTransaction.create({
    user: req.user.id,
    order: order._id,
    provider: 'stripe',
    method: 'card',
    amount: order.total,
    currency: (process.env.PAYMENT_CURRENCY || 'USD').toUpperCase(),
    status: 'initiated',
    providerRef: intent.id,
    meta: { orderId: String(order._id) },
  });

  res.json({
    orderId: String(order._id),
    paymentIntentId: intent.id,
    clientSecret: intent.client_secret,
    amount: order.total,
    currency: (process.env.PAYMENT_CURRENCY || 'usd').toLowerCase(),
    publishableKey: process.env.STRIPE_PUBLISHABLE_KEY || null,
  });
});

// POST /api/payments/confirm (auth) { orderId, paymentIntentId }
export const confirmPayment = asyncHandler(async (req, res) => {
  const order = await loadOwnedOrder(req, req.body?.orderId);
  if (order.paymentStatus === 'paid') {
    return res.json({ message: 'Payment already confirmed', orderId: String(order._id), paid: true });
  }
  const stripe = await loadStripe();
  const paymentIntentId = req.body?.paymentIntentId || order.paymentIntentId;
  if (!paymentIntentId) throw new HttpError(400, 'No payment intent to confirm');

  const intent = await stripe.paymentIntents.retrieve(paymentIntentId);
  if (intent.metadata?.orderId !== String(order._id)) {
    throw new HttpError(400, 'Payment does not belong to this order');
  }
  if (intent.status === 'succeeded') {
    await markOrderPaid(order, { providerRef: intent.id, source: 'card' });
    return res.json({ message: 'Payment confirmed', orderId: String(order._id), paid: true });
  }
  throw new HttpError(402, `Payment is not complete (status: ${intent.status})`);
});

// POST /api/payments/webhook (raw body; Stripe-Signature header)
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
      const order = await Order.findById(orderId);
      if (order) {
        if (event.type === 'payment_intent.succeeded') {
          await markOrderPaid(order, { providerRef: intent.id, source: 'card' });
        } else {
          order.paymentStatus = 'failed';
          await order.save();
          await PaymentTransaction.updateOne(
            { order: order._id, providerRef: intent.id },
            { status: 'failed' },
          );
        }
      }
    }
  }
  res.json({ received: true });
});

// POST /api/payments/paynow/initiate (auth) { orderId, method }
export const initiatePaynow = asyncHandler(async (req, res) => {
  const method = req.body?.method;
  if (!PAYNOW_METHODS.includes(method)) {
    throw new HttpError(400, `method must be one of: ${PAYNOW_METHODS.join(', ')}`);
  }
  if (!paynowOn()) {
    throw new HttpError(503, 'Mobile money payments are not configured on the server yet. Please use Cash on Delivery.');
  }
  const order = await loadOwnedOrder(req, req.body?.orderId);
  if (order.paymentMethod !== method) {
    throw new HttpError(400, 'This order was not created with that payment method');
  }
  if (order.paymentStatus === 'paid') throw new HttpError(400, 'This order is already paid');

  const host = `${req.protocol}://${req.get('host')}`;
  const result = await initiatePaynowTransaction({
    order,
    email: req.user.email,
    method,
    returnUrl: process.env.PAYNOW_RETURN_URL || `${host}/api/payments/paynow/result`,
    resultUrl: process.env.PAYNOW_RESULT_URL || `${host}/api/payments/paynow/result`,
  });

  const txn = await PaymentTransaction.create({
    user: req.user.id,
    order: order._id,
    provider: 'paynow',
    method,
    amount: order.total,
    currency: paynowCurrency(),
    status: 'initiated',
    providerRef: result.paynowReference,
    pollUrl: result.pollUrl,
    meta: { orderId: String(order._id) },
  });

  res.json({
    orderId: String(order._id),
    transactionId: String(txn._id),
    method,
    paynowReference: result.paynowReference,
    browserUrl: result.browserUrl,
    pollUrl: result.pollUrl,
    instructions: result.instructions,
    currency: result.currency,
    amount: order.total,
  });
});

// POST /api/payments/paynow/poll (auth) { orderId }
export const pollPaynow = asyncHandler(async (req, res) => {
  if (!paynowOn()) throw new HttpError(503, 'Mobile money payments are not configured on the server yet.');
  const order = await loadOwnedOrder(req, req.body?.orderId);
  if (order.paymentStatus === 'paid') {
    return res.json({ status: 'Paid', paid: true, orderId: String(order._id) });
  }
  const txn = await PaymentTransaction.findOne({ order: order._id, provider: 'paynow', pollUrl: { $ne: null } })
    .sort({ createdAt: -1 });
  if (!txn) throw new HttpError(400, 'No Paynow transaction found for this order — initiate payment first');

  const polled = await pollPaynowTransaction(txn.pollUrl);
  txn.meta = { ...(txn.meta || {}), lastPollStatus: polled.status, lastPolledAt: new Date() };
  if (polled.status === 'Paid') {
    await txn.save();
    await markOrderPaid(order, { providerRef: polled.paynowReference || txn.providerRef, source: txn.method });
    return res.json({ status: 'Paid', paid: true, orderId: String(order._id) });
  }
  if (['Failed', 'Cancelled', 'Disputed'].includes(polled.status)) {
    txn.status = 'failed';
    order.paymentStatus = 'failed';
    await Promise.all([txn.save(), order.save()]);
    return res.json({ status: polled.status, paid: false, orderId: String(order._id) });
  }
  await txn.save();
  return res.json({ status: polled.status, paid: false, orderId: String(order._id) });
});

// GET|POST /api/payments/paynow/result — Paynow's result/return callback.
// Best-effort: polls the matching transaction and marks paid when confirmed.
export const paynowResult = asyncHandler(async (req, res) => {
  const reference = req.query.paynowreference || req.body?.paynowreference || req.query.reference || req.body?.reference;
  let status = 'Ignored';
  if (reference && paynowOn()) {
    const txn = await PaymentTransaction.findOne({ providerRef: String(reference) });
    if (txn?.pollUrl) {
      const polled = await pollPaynowTransaction(txn.pollUrl);
      status = polled.status;
      if (polled.status === 'Paid') {
        const order = await Order.findById(txn.order);
        if (order) await markOrderPaid(order, { providerRef: String(reference), source: txn.method });
      }
    }
  }
  res.json({ received: true, status });
});

// POST /api/payments/:orderId/refund (admin)
export const refundOrderPayment = asyncHandler(async (req, res) => {
  if (!mongoose.isValidObjectId(req.params.orderId)) throw new HttpError(404, 'Order not found');
  const order = await Order.findById(req.params.orderId);
  if (!order) throw new HttpError(404, 'Order not found');
  if (order.paymentStatus !== 'paid') {
    throw new HttpError(400, 'Only a paid order can be refunded');
  }

  // Stripe orders get a real provider refund when configured.
  const stripeTxn = await PaymentTransaction.findOne({ order: order._id, provider: 'stripe', providerRef: { $ne: null } })
    .sort({ createdAt: -1 });
  if (stripeTxn && stripeKey()) {
    const stripe = await loadStripe();
    await stripe.refunds.create({ payment_intent: stripeTxn.providerRef });
  }

  order.paymentStatus = 'refunded';
  await order.save();
  await PaymentTransaction.updateMany(
    { order: order._id, status: 'paid' },
    { status: 'refunded' },
  );
  // Reverse seller earnings for every slice of this order.
  const sellerOrders = await SellerOrder.find({ customerOrder: order._id });
  for (const so of sellerOrders) {
    // eslint-disable-next-line no-await-in-loop
    await reverseSellerEarnings(so);
  }
  await logAudit(req, 'payment.refund', 'order', order._id, { amount: order.total });
  await notifyUser(
    order.user,
    'payment',
    'Refund processed',
    `Order ${String(order._id).slice(-8)} was refunded (${order.total.toFixed(2)}).`,
    '/orders',
  );
  res.json({ message: 'Refund processed', orderId: String(order._id), paymentStatus: 'refunded' });
});
