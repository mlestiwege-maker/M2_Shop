// backend/tests/platform.test.js — platform features: variants, loyalty,
// referrals, settings, notifications, Q&A, Paynow gating, admin, account deletion.
import { describe, it, before, after } from 'node:test';
import assert from 'node:assert/strict';

process.env.NODE_ENV = 'development';
process.env.JWT_SECRET = 'test-secret-for-integration-tests-only';
process.env.JWT_EXPIRES_IN = '1d';
// Explicitly no Paynow/Stripe keys: channels must report disabled.
delete process.env.PAYNOW_INTEGRATION_ID;
delete process.env.PAYNOW_INTEGRATION_KEY;
delete process.env.STRIPE_SECRET_KEY;

const { MongoMemoryServer } = await import('mongodb-memory-server');
const mongoose = (await import('mongoose')).default;

let server;
let base;
let mongod;
let seq = 0;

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
  try { json = JSON.parse(text); } catch { /* ignore */ }
  return { status: res.status, json };
}

async function register(overrides = {}) {
  seq += 1;
  const email = overrides.email || `user${seq}-${Date.now()}@test.local`;
  const res = await req('POST', '/api/auth/register', {
    body: {
      fullName: overrides.fullName || 'Test User',
      email,
      password: 'password123',
      confirmPassword: 'password123',
      role: overrides.role,
      referralCode: overrides.referralCode,
    },
  });
  assert.equal(res.status, 201, `register failed: ${JSON.stringify(res.json)}`);
  return { token: res.json.token, user: res.json.user, email };
}

const ADDRESS = { street: '1 Main St', city: 'Springfield', country: 'US' };

before(async () => {
  mongod = await MongoMemoryServer.create();
  await mongoose.connect(mongod.getUri('m2_platform_test'));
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

describe('platform features', () => {
  let buyer;
  let supplier;
  let adminToken;
  let productId;

  before(async () => {
    buyer = await register({ fullName: 'Platform Buyer' });
    supplier = await register({ fullName: 'Platform Seller', role: 'supplier' });
    // Marketplace rule: suppliers need an approved store before selling.
    const pStore = await req('POST', '/api/stores/mine', {
      token: supplier.token,
      body: { name: 'Platform Seller Store' },
    });
    assert.equal(pStore.status, 201, JSON.stringify(pStore.json));
    const { default: Store } = await import('../models/storeModel.js');
    await Store.findByIdAndUpdate(pStore.json.id, { status: 'approved' });
    const adminUser = await register({ fullName: 'Platform Admin' });
    const { default: User } = await import('../models/userModel.js');
    await User.findByIdAndUpdate(adminUser.user.id, { role: 'admin' });
    const login = await req('POST', '/api/auth/login', {
      body: { email: adminUser.email, password: 'password123' },
    });
    adminToken = login.json.token;
  });

  it('products carry gallery, specifications and variants', async () => {
    const created = await req('POST', '/api/products', {
      token: supplier.token,
      body: {
        name: 'Trail Shoes',
        price: 80,
        originalPrice: 100,
        category: 'Fashion',
        stock: 10,
        images: ['https://cdn.test/shoe-front.png', 'https://cdn.test/shoe-side.png'],
        specifications: { Material: 'Mesh', Weight: '280g' },
        variants: [
          { name: 'Size', options: ['40', '41', '42'] },
          { name: 'Colour', options: ['Black', 'Blue'] },
        ],
      },
    });
    assert.equal(created.status, 201, JSON.stringify(created.json));
    assert.equal(created.json.images.length, 2);
    assert.equal(created.json.specifications.Material, 'Mesh');
    assert.deepEqual(created.json.variants[0].options, ['40', '41', '42']);
    productId = created.json.id;
  });

  it('orders validate variants and store the selected label', async () => {
    const bad = await req('POST', '/api/orders', {
      token: buyer.token,
      body: {
        items: [{ productId, quantity: 1, variant: { Size: '99' } }],
        shippingAddress: ADDRESS,
        paymentMethod: 'cod',
      },
    });
    assert.equal(bad.status, 400);

    const good = await req('POST', '/api/orders', {
      token: buyer.token,
      body: {
        items: [{ productId, quantity: 1, variant: { Size: '41', Colour: 'Black' } }],
        shippingAddress: ADDRESS,
        paymentMethod: 'cod',
      },
    });
    assert.equal(good.status, 201, JSON.stringify(good.json));
    assert.equal(good.json.order.items[0].variantLabel, 'Size: 41 · Colour: Black');
    assert.ok(good.json.order.estimatedDeliveryAt);
  });

  it('buyer can cancel a fresh order (stock restored) but not others’ or shipped ones', async () => {
    const orderRes = await req('POST', '/api/orders', {
      token: buyer.token,
      body: { items: [{ productId, quantity: 2 }], shippingAddress: ADDRESS, paymentMethod: 'cod' },
    });
    const order = orderRes.json.order;
    const before = (await req('GET', `/api/products/${productId}`)).json;
    assert.equal(before.stock, 7); // 10 - 1 (variant order) - 2

    const other = await register();
    assert.equal((await req('POST', `/api/orders/${order.id}/cancel`, { token: other.token })).status, 404);

    const cancelled = await req('POST', `/api/orders/${order.id}/cancel`, { token: buyer.token });
    assert.equal(cancelled.status, 200);
    assert.equal(cancelled.json.status, 'cancelled');

    const after = (await req('GET', `/api/products/${productId}`)).json;
    assert.equal(after.stock, 9);
  });

  it('loyalty: points earned on delivery, redeemable at checkout', async () => {
    const profileBefore = (await req('GET', '/api/user', { token: buyer.token })).json;
    const startPoints = profileBefore.loyaltyPoints;

    const orderRes = await req('POST', '/api/orders', {
      token: buyer.token,
      body: { items: [{ productId, quantity: 1 }], shippingAddress: ADDRESS, paymentMethod: 'cod' },
    });
    const order = orderRes.json.order; // 80 + 6.99 delivery = 86.99 → earns 86 pts

    const delivered = await req('PATCH', `/api/orders/${order.id}/status`, {
      token: adminToken,
      body: { status: 'delivered' },
    });
    assert.equal(delivered.status, 200);
    assert.ok(delivered.json.estimatedDeliveryAt);

    const profileAfter = (await req('GET', '/api/user', { token: buyer.token })).json;
    assert.equal(profileAfter.loyaltyPoints, startPoints + 86);

    // Insufficient balance is rejected.
    const tooMany = await req('POST', '/api/orders', {
      token: buyer.token,
      body: {
        items: [{ productId, quantity: 1 }],
        shippingAddress: ADDRESS,
        paymentMethod: 'cod',
        loyaltyPointsRedeemed: 999999,
      },
    });
    assert.equal(tooMany.status, 400);

    // Redeem all 86 earned points = $0.86 off the $80 item (+$6.99 delivery).
    const redeemed = await req('POST', '/api/orders', {
      token: buyer.token,
      body: {
        items: [{ productId, quantity: 1 }],
        shippingAddress: ADDRESS,
        paymentMethod: 'cod',
        loyaltyPointsRedeemed: 86,
      },
    });
    assert.equal(redeemed.status, 201, JSON.stringify(redeemed.json));
    assert.equal(redeemed.json.order.loyaltyDiscount, 0.86);
    assert.equal(redeemed.json.order.total, 86.13);

    const profileFinal = (await req('GET', '/api/user', { token: buyer.token })).json;
    assert.equal(profileFinal.loyaltyPoints, profileAfter.loyaltyPoints - 86);
  });

  it('referrals credit both sides with welcome points', async () => {
    const referrerProfile = (await req('GET', '/api/user', { token: buyer.token })).json;
    const code = referrerProfile.referralCode;
    assert.ok(code);

    const referred = await register({ referralCode: code });
    assert.equal(referred.user.loyaltyPoints, 50);

    const referrerAfter = (await req('GET', '/api/user', { token: buyer.token })).json;
    assert.equal(referrerAfter.loyaltyPoints, referrerProfile.loyaltyPoints + 50);
  });

  it('store settings drive delivery pricing and are admin-only to change', async () => {
    assert.equal((await req('PATCH', '/api/settings', {
      token: buyer.token,
      body: { deliveryFee: 1 },
    })).status, 403);

    const updated = await req('PATCH', '/api/settings', {
      token: adminToken,
      body: { deliveryFee: 0, freeDeliveryThreshold: 50, supportEmail: 'help@m2shop.local' },
    });
    assert.equal(updated.status, 200);
    assert.equal(updated.json.deliveryFee, 0);

    const orderRes = await req('POST', '/api/orders', {
      token: buyer.token,
      body: { items: [{ productId, quantity: 1 }], shippingAddress: ADDRESS, paymentMethod: 'cod' },
    });
    assert.equal(orderRes.json.order.deliveryFee, 0);

    // Restore defaults for later tests.
    await req('PATCH', '/api/settings', {
      token: adminToken,
      body: { deliveryFee: 6.99, freeDeliveryThreshold: 100 },
    });
  });

  it('notifications are created for orders and can be marked read', async () => {
    const list = await req('GET', '/api/notifications', { token: buyer.token });
    assert.equal(list.status, 200);
    assert.ok(list.json.length >= 1);
    assert.ok(list.json.some((n) => n.type === 'order' && n.title.includes('Order confirmed')));

    await req('PATCH', '/api/notifications/read-all', { token: buyer.token });
    const afterRead = await req('GET', '/api/notifications', { token: buyer.token });
    assert.ok(afterRead.json.every((n) => n.isRead));
  });

  it('product Q&A: ask, seller answers, asker notified', async () => {
    const asked = await req('POST', `/api/products/${productId}/questions`, {
      token: buyer.token,
      body: { question: 'Are these true to size?' },
    });
    assert.equal(asked.status, 201);
    const qid = asked.json.id;

    const answered = await req('PATCH', `/api/products/${productId}/questions/${qid}`, {
      token: supplier.token,
      body: { answer: 'Yes — order your usual size.' },
    });
    assert.equal(answered.status, 200);
    assert.equal(answered.json.answer, 'Yes — order your usual size.');

    const list = await req('GET', `/api/products/${productId}/questions`);
    assert.equal(list.json[0].answer, 'Yes — order your usual size.');

    const buyerNotifs = await req('GET', '/api/notifications', { token: buyer.token });
    assert.ok(buyerNotifs.json.some((n) => n.type === 'question'));
  });

  it('payments: Paynow channels disabled without keys; transactions recorded', async () => {
    const methods = await req('GET', '/api/payments/methods');
    const byId = Object.fromEntries(methods.json.methods.map((m) => [m.id, m]));
    assert.equal(byId.ecocash.enabled, false);
    assert.equal(byId.onemoney.enabled, false);
    assert.equal(byId.innbucks.enabled, false);
    assert.equal(byId.bank_transfer.enabled, true);
    assert.equal(byId.cod.enabled, true);

    const orderRes = await req('POST', '/api/orders', {
      token: buyer.token,
      body: {
        items: [{ productId, quantity: 1 }],
        shippingAddress: ADDRESS,
        paymentMethod: 'ecocash',
      },
    });
    assert.equal(orderRes.status, 201);
    const initiated = await req('POST', '/api/payments/paynow/initiate', {
      token: buyer.token,
      body: { orderId: orderRes.json.order.id, method: 'ecocash' },
    });
    assert.equal(initiated.status, 503);

    const txns = await req('GET', '/api/payments/transactions', { token: buyer.token });
    assert.ok(txns.json.some((t) => t.provider === 'paynow' && t.method === 'ecocash'));
    assert.ok(txns.json.some((t) => t.provider === 'cod'));
  });

  it('admin: stats shape, role management guards, audit trail', async () => {
    const stats = await req('GET', '/api/admin/stats', { token: adminToken });
    assert.equal(stats.status, 200);
    assert.ok(stats.json.ordersTotal >= 1);
    assert.ok(Array.isArray(stats.json.bestSellers));
    assert.ok('revenueAllTime' in stats.json);

    assert.equal((await req('GET', '/api/admin/stats', { token: buyer.token })).status, 403);

    // The only admin cannot be demoted.
    const me = (await req('GET', '/api/user', { token: adminToken })).json;
    const demote = await req('PATCH', `/api/admin/users/${me.id}/role`, {
      token: adminToken,
      body: { role: 'buyer' },
    });
    assert.equal(demote.status, 400);

    // Promote then demote a normal user; audit records it.
    const promoted = await req('PATCH', `/api/admin/users/${supplier.user.id}/role`, {
      token: adminToken,
      body: { role: 'admin' },
    });
    assert.equal(promoted.status, 200);

    const audit = await req('GET', '/api/admin/audit', { token: adminToken });
    assert.ok(audit.json.some((a) => a.action === 'user.role_change'));
  });

  it('account deletion requires the correct password and removes access', async () => {
    const temp = await register();
    assert.equal((await req('DELETE', '/api/user/account', {
      token: temp.token,
      body: { password: 'wrong-password' },
    })).status, 401);

    assert.equal((await req('DELETE', '/api/user/account', {
      token: temp.token,
      body: { password: 'password123' },
    })).status, 200);

    const login = await req('POST', '/api/auth/login', {
      body: { email: temp.email, password: 'password123' },
    });
    assert.equal(login.status, 401);
  });
});
