// backend/tests/api.test.js — integration tests against an in-memory MongoDB.
// Run: npm test   (node --test, no extra test framework needed)
import { describe, it, before, after } from 'node:test';
import assert from 'node:assert/strict';

// Env must be set before importing the app (auth signs with JWT_SECRET).
process.env.NODE_ENV = 'development';
process.env.JWT_SECRET = 'test-secret-for-integration-tests-only';
process.env.JWT_EXPIRES_IN = '1d';

const { MongoMemoryServer } = await import('mongodb-memory-server');
const mongoose = (await import('mongoose')).default;

let server;
let base;
let mongod;

async function req(method, path, { body, token } = {}) {
  const res = await fetch(`${base}${path}`, {
    method,
    headers: {
      'Content-Type': 'application/json',
      ...(token ? { Authorization: `Bearer ${token}` } : {}),
    },
    body: body ? JSON.stringify(body) : undefined,
  });
  const text = await res.text();
  let json = null;
  try { json = JSON.parse(text); } catch { /* non-JSON */ }
  return { status: res.status, json, text };
}

const registerUser = (overrides = {}) => req('POST', '/api/auth/register', {
  body: {
    fullName: 'Test Buyer',
    email: `buyer${Date.now()}${Math.random().toString(36).slice(2, 7)}@test.local`,
    password: 'password123',
    confirmPassword: 'password123',
    ...overrides,
  },
});

before(async () => {
  mongod = await MongoMemoryServer.create();
  await mongoose.connect(mongod.getUri('m2_test'));
  const { app } = await import('../server.js');
  server = app.listen(0);
  await new Promise((r) => server.once('listening', r));
  base = `http://127.0.0.1:${server.address().port}`;
});

after(async () => {
  server?.close();
  await mongoose.disconnect();
  await mongod?.stop();
});

describe('auth', () => {
  it('rejects invalid email, weak password and mismatched confirmation', async () => {
    assert.equal((await registerUser({ email: 'not-an-email' })).status, 400);
    assert.equal((await registerUser({ password: 'short', confirmPassword: 'short' })).status, 400);
    assert.equal((await registerUser({ confirmPassword: 'different123' })).status, 400);
  });

  it('registers, rejects duplicates, and logs in', async () => {
    const creds = { email: 'dup@test.local' };
    const first = await registerUser(creds);
    assert.equal(first.status, 201);
    assert.ok(first.json.token);
    assert.equal(first.json.user.role, 'buyer');

    assert.equal((await registerUser(creds)).status, 409);

    const login = await req('POST', '/api/auth/login', {
      body: { email: creds.email, password: 'password123' },
    });
    assert.equal(login.status, 200);
    assert.equal((await req('POST', '/api/auth/login', {
      body: { email: creds.email, password: 'wrong-password' },
    })).status, 401);
  });

  it('forgot/reset password round-trip (dev token)', async () => {
    const reg = await registerUser({ email: 'reset@test.local' });
    assert.equal(reg.status, 201);
    const forgot = await req('POST', '/api/auth/forgot-password', { body: { email: 'reset@test.local' } });
    assert.equal(forgot.status, 200);
    assert.ok(forgot.json.devResetToken, 'dev reset token present');

    const reset = await req('POST', '/api/auth/reset-password', {
      body: { token: forgot.json.devResetToken, password: 'newpassword456', confirmPassword: 'newpassword456' },
    });
    assert.equal(reset.status, 200);

    const login = await req('POST', '/api/auth/login', {
      body: { email: 'reset@test.local', password: 'newpassword456' },
    });
    assert.equal(login.status, 200);
  });
});

describe('products, orders, reviews, coupons', () => {
  let buyerToken;
  let supplierToken;
  let productId;

  before(async () => {
    buyerToken = (await registerUser()).json.token;
    supplierToken = (await registerUser({ role: 'supplier' })).json.token;
    assert.ok(supplierToken);
    // Marketplace rule: suppliers need an approved store before selling.
    const storeRes = await req('POST', '/api/stores/mine', {
      token: supplierToken,
      body: { name: 'Test Supplier Store' },
    });
    assert.equal(storeRes.status, 201, JSON.stringify(storeRes.json));
    const { default: Store } = await import('../models/storeModel.js');
    await Store.findByIdAndUpdate(storeRes.json.id, { status: 'approved' });
  });

  it('only suppliers/admins can create products', async () => {
    const asBuyer = await req('POST', '/api/products', {
      token: buyerToken,
      body: { name: 'Nope', price: 10, category: 'Books' },
    });
    assert.equal(asBuyer.status, 403);

    const created = await req('POST', '/api/products', {
      token: supplierToken,
      body: { name: 'Test Book', price: 20, originalPrice: 25, category: 'Books', stock: 5, description: 'A test product' },
    });
    assert.equal(created.status, 201);
    assert.equal(created.json.discountPercent, 20);
    productId = created.json.id || created.json._id;
    assert.ok(productId);
  });

  it('lists products with pagination and literal search', async () => {
    const list = await req('GET', '/api/products?page=1&limit=10');
    assert.equal(list.status, 200);
    assert.ok(Array.isArray(list.json.products));
    assert.ok('totalPages' in list.json);

    const found = await req('GET', '/api/products?search=Test%20Book');
    assert.equal(found.json.products.length, 1);

    // Regex metacharacters are treated literally (no ReDoS / match-all).
    const injection = await req('GET', '/api/products?search=.%2A');
    assert.equal(injection.json.products.length, 0);
  });

  it('creates an order priced entirely by the server and reserves stock', async () => {
    // Client tries to smuggle its own price — must be ignored.
    const orderRes = await req('POST', '/api/orders', {
      token: buyerToken,
      body: {
        items: [{ productId, quantity: 2, price: 0.01 }],
        shippingAddress: { street: '1 Main St', city: 'Springfield', country: 'US' },
        paymentMethod: 'cod',
      },
    });
    assert.equal(orderRes.status, 201);
    const order = orderRes.json.order;
    assert.equal(order.subtotal, 40);
    assert.equal(order.deliveryFee, 6.99);
    assert.equal(order.total, 46.99);
    assert.equal(order.paymentStatus, 'pending');

    const product = await req('GET', `/api/products/${productId}`);
    assert.equal(product.json.stock, 3);

    // Buyers see only their own orders; anonymous requests are rejected.
    const mine = await req('GET', '/api/orders', { token: buyerToken });
    assert.equal(mine.json.length, 1);
    assert.equal((await req('GET', '/api/orders')).status, 401);
  });

  it('applies coupons server-side and rejects bad codes', async () => {
    const { default: Coupon } = await import('../models/couponModel.js');
    await Coupon.create({ code: 'TEST10', discountPercent: 10, isActive: true });

    const quote = await req('POST', '/api/coupons/quote', {
      token: buyerToken,
      body: { code: 'TEST10', subtotal: 100 },
    });
    assert.equal(quote.status, 200);
    assert.equal(quote.json.discountAmount, 10);

    const bad = await req('POST', '/api/orders', {
      token: buyerToken,
      body: {
        items: [{ productId, quantity: 1 }],
        shippingAddress: { street: '1 Main St', city: 'Springfield' },
        paymentMethod: 'cod',
        couponCode: 'NOPE',
      },
    });
    assert.equal(bad.status, 400);
  });

  it('reviews update the product rating', async () => {
    const review = await req('POST', `/api/products/${productId}/reviews`, {
      token: buyerToken,
      body: { rating: 5, comment: 'Loved it' },
    });
    assert.equal(review.status, 201);

    const product = await req('GET', `/api/products/${productId}`);
    assert.equal(product.json.ratingAverage, 5);
    assert.equal(product.json.ratingCount, 1);

    const list = await req('GET', `/api/products/${productId}/reviews`);
    assert.equal(list.json.length, 1);
  });

  it('reports card payments as not configured when Stripe keys are absent', async () => {
    const methods = await req('GET', '/api/payments/methods');
    const card = methods.json.methods.find((m) => m.id === 'card');
    assert.equal(card.enabled, false);
    const cod = methods.json.methods.find((m) => m.id === 'cod');
    assert.equal(cod.enabled, true);
  });

  it('does not leak contact inquiries to anonymous or non-admin users', async () => {
    assert.equal((await req('GET', '/api/contact')).status, 401);
    assert.equal((await req('GET', '/api/contact', { token: buyerToken })).status, 403);
  });
});
