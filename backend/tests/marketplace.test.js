// backend/tests/marketplace.test.js — multi-vendor: stores, split orders,
// commissions, wallets/payouts, delivery assignment, support tickets.
import { describe, it, before, after } from 'node:test';
import assert from 'node:assert/strict';

process.env.NODE_ENV = 'development';
process.env.JWT_SECRET = 'test-secret-for-integration-tests-only';
process.env.JWT_EXPIRES_IN = '1d';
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
  const email = overrides.email || `mk${seq}-${Date.now()}@test.local`;
  const res = await req('POST', '/api/auth/register', {
    body: {
      fullName: overrides.fullName || 'Market User',
      email,
      password: 'password123',
      confirmPassword: 'password123',
      role: overrides.role,
    },
  });
  assert.equal(res.status, 201, `register failed: ${JSON.stringify(res.json)}`);
  return { token: res.json.token, user: res.json.user, email };
}

const ADDRESS = { street: '1 Main St', city: 'Springfield', country: 'US' };

before(async () => {
  mongod = await MongoMemoryServer.create();
  await mongoose.connect(mongod.getUri('m2_marketplace_test'));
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

describe('multi-vendor marketplace', () => {
  let buyer;
  let sellerA;
  let sellerB;
  let courier;
  let adminToken;
  let storeA;
  let productA;
  let productB;

  before(async () => {
    buyer = await register({ fullName: 'Market Buyer' });
    sellerA = await register({ fullName: 'Seller A', role: 'supplier' });
    sellerB = await register({ fullName: 'Seller B', role: 'supplier' });
    courier = await register({ fullName: 'Courier One' });
    const { default: User } = await import('../models/userModel.js');
    await User.findByIdAndUpdate(courier.user.id, { role: 'delivery' });
    courier.token = (await req('POST', '/api/auth/login', {
      body: { email: courier.email, password: 'password123' },
    })).json.token;

    const adminUser = await register({ fullName: 'Market Admin' });
    await User.findByIdAndUpdate(adminUser.user.id, { role: 'admin' });
    adminToken = (await req('POST', '/api/auth/login', {
      body: { email: adminUser.email, password: 'password123' },
    })).json.token;
  });

  it('seller store starts pending, blocks selling, then admin approves', async () => {
    // No store yet → product creation rejected.
    const noStore = await req('POST', '/api/products', {
      token: sellerA.token,
      body: { name: 'Early', price: 10, category: 'Books', stock: 1 },
    });
    assert.equal(noStore.status, 403);

    const created = await req('POST', '/api/stores/mine', {
      token: sellerA.token,
      body: { name: 'Alpha Gadgets', description: 'Gadgets by A' },
    });
    assert.equal(created.status, 201, JSON.stringify(created.json));
    assert.equal(created.json.status, 'pending');
    storeA = created.json;

    // Pending store cannot sell yet.
    const pending = await req('POST', '/api/products', {
      token: sellerA.token,
      body: { name: 'Early', price: 10, category: 'Books', stock: 1 },
    });
    assert.equal(pending.status, 403);

    // Public list hides pending stores.
    const pub = await req('GET', '/api/stores');
    assert.ok(!pub.json.some((s) => s.id === storeA.id));

    const approved = await req('PATCH', `/api/admin/stores/${storeA.id}`, {
      token: adminToken,
      body: { status: 'approved' },
    });
    assert.equal(approved.status, 200);
    assert.equal(approved.json.status, 'approved');

    const pub2 = await req('GET', '/api/stores');
    assert.ok(pub2.json.some((s) => s.id === storeA.id));
  });

  it('approved sellers create store products; second seller sets up too', async () => {
    const a = await req('POST', '/api/products', {
      token: sellerA.token,
      body: { name: 'Alpha Headphones', price: 100, category: 'Electronics', stock: 10 },
    });
    assert.equal(a.status, 201, JSON.stringify(a.json));
    assert.equal(a.json.store.id, storeA.id);
    productA = a.json.id;

    const storeBRes = await req('POST', '/api/stores/mine', {
      token: sellerB.token,
      body: { name: 'Beta Books' },
    });
    const storeB = storeBRes.json;
    await req('PATCH', `/api/admin/stores/${storeB.id}`, {
      token: adminToken,
      body: { status: 'approved', commissionRate: 10 },
    });
    const b = await req('POST', '/api/products', {
      token: sellerB.token,
      body: { name: 'Beta Novel', price: 50, category: 'Books', stock: 20 },
    });
    assert.equal(b.status, 201, JSON.stringify(b.json));
    productB = b.json.id;
  });

  it('one checkout splits into per-seller orders with commissions', async () => {
    const orderRes = await req('POST', '/api/orders', {
      token: buyer.token,
      body: {
        items: [
          { productId: productA, quantity: 2 }, // $200 @5% (default)
          { productId: productB, quantity: 1 }, // $50 @10% (store override)
        ],
        shippingAddress: ADDRESS,
        paymentMethod: 'cod',
      },
    });
    assert.equal(orderRes.status, 201, JSON.stringify(orderRes.json));
    const order = orderRes.json.order;
    // subtotal 250, delivery 0? 250 >= 100 free → total 250
    assert.equal(order.total, 250);

    const sellerOrdersA = await req('GET', '/api/seller/orders', { token: sellerA.token });
    const soA = sellerOrdersA.json.find((o) => o.customerOrder === order.id);
    assert.ok(soA, 'seller A order exists');
    assert.equal(soA.grossSubtotal, 200);
    assert.equal(soA.commissionAmount, 10);
    assert.equal(soA.sellerEarnings, 190);
    assert.equal(soA.storeName, 'Alpha Gadgets');

    const sellerOrdersB = await req('GET', '/api/seller/orders', { token: sellerB.token });
    const soB = sellerOrdersB.json.find((o) => o.customerOrder === order.id);
    assert.ok(soB);
    assert.equal(soB.commissionRate, 10);
    assert.equal(soB.commissionAmount, 5);
    assert.equal(soB.sellerEarnings, 45);

    // Isolation: B cannot read or update A's seller order.
    assert.equal((await req('GET', `/api/seller/orders/${soA.id}`, { token: sellerB.token })).status, 404);
    assert.equal((await req('PATCH', `/api/seller/orders/${soA.id}/status`, {
      token: sellerB.token,
      body: { status: 'shipped' },
    })).status, 404);

    // Wallets hold pending earnings.
    const walletA = await req('GET', '/api/seller/wallet', { token: sellerA.token });
    assert.equal(walletA.json.pendingBalance, 190);
    assert.equal(walletA.json.availableBalance, 0);

    // Stash ids for the delivery test via closure on the test context.
    globalThis.__mk = { orderId: order.id, soAId: soA.id, soBId: soB.id };
  });

  it('seller ships, courier delivers, earnings release and payout pays out', async () => {
    const { soAId, orderId } = globalThis.__mk;

    const shipped = await req('PATCH', `/api/seller/orders/${soAId}/status`, {
      token: sellerA.token,
      body: { status: 'shipped', trackingNumber: 'TRK-A1' },
    });
    assert.equal(shipped.status, 200);
    assert.equal(shipped.json.status, 'shipped');

    // Master order stays confirmed while B has not shipped (min stage).
    const master1 = await req('GET', `/api/orders/${orderId}`, { token: buyer.token });
    assert.equal(master1.json.status, 'confirmed');

    const deliveries = await req('GET', '/api/deliveries', { token: courier.token });
    assert.equal(deliveries.status, 200);
    assert.equal(deliveries.json.length, 0); // nothing assigned to this courier yet

    const allDeliveries = await req('GET', '/api/deliveries', { token: adminToken });
    const delivery = allDeliveries.json.find((d) => d.sellerOrder === soAId);
    assert.ok(delivery);

    const assigned = await req('PATCH', `/api/deliveries/${delivery.id}/assign`, {
      token: adminToken,
      body: { courierId: courier.user.id },
    });
    assert.equal(assigned.status, 200);
    assert.equal(assigned.json.status, 'assigned');

    const picked = await req('PATCH', `/api/deliveries/${delivery.id}/status`, {
      token: courier.token,
      body: { status: 'picked_up' },
    });
    assert.equal(picked.status, 200);

    const delivered = await req('PATCH', `/api/deliveries/${delivery.id}/status`, {
      token: courier.token,
      body: { status: 'delivered' },
    });
    assert.equal(delivered.status, 200);

    const walletA = await req('GET', '/api/seller/wallet', { token: sellerA.token });
    assert.equal(walletA.json.availableBalance, 190);
    assert.equal(walletA.json.pendingBalance, 0);

    // Payout above balance rejected; valid request then admin pays it.
    assert.equal((await req('POST', '/api/seller/payouts', {
      token: sellerA.token,
      body: { amount: 9999 },
    })).status, 400);

    const payoutRes = await req('POST', '/api/seller/payouts', {
      token: sellerA.token,
      body: { amount: 100, method: 'bank_transfer' },
    });
    assert.equal(payoutRes.status, 201, JSON.stringify(payoutRes.json));
    const payoutId = payoutRes.json.id;

    const walletMid = await req('GET', '/api/seller/wallet', { token: sellerA.token });
    assert.equal(walletMid.json.availableBalance, 90);

    const paid = await req('PATCH', `/api/admin/payouts/${payoutId}`, {
      token: adminToken,
      body: { status: 'paid' },
    });
    assert.equal(paid.status, 200);
    const walletAfter = await req('GET', '/api/seller/wallet', { token: sellerA.token });
    assert.equal(walletAfter.json.totalWithdrawn, 100);
    assert.equal(walletAfter.json.availableBalance, 90);
  });

  it('cancelling a customer order reverses seller earnings', async () => {
    const walletBBefore = (await req('GET', '/api/seller/wallet', { token: sellerB.token })).json;
    const orderRes = await req('POST', '/api/orders', {
      token: buyer.token,
      body: {
        items: [{ productId: productB, quantity: 1 }],
        shippingAddress: ADDRESS,
        paymentMethod: 'cod',
      },
    });
    const orderId = orderRes.json.order.id;
    const walletBMid = (await req('GET', '/api/seller/wallet', { token: sellerB.token })).json;
    assert.equal(walletBMid.pendingBalance, walletBBefore.pendingBalance + 45);

    const cancelled = await req('POST', `/api/orders/${orderId}/cancel`, { token: buyer.token });
    assert.equal(cancelled.status, 200);

    const walletBAfter = (await req('GET', '/api/seller/wallet', { token: sellerB.token })).json;
    assert.equal(walletBAfter.pendingBalance, walletBBefore.pendingBalance);
  });

  it('support tickets: buyer opens, admin replies and resolves', async () => {
    const created = await req('POST', '/api/support', {
      token: buyer.token,
      body: { subject: 'Where is my parcel?', category: 'order', message: 'Tracking has not moved.' },
    });
    assert.equal(created.status, 201, JSON.stringify(created.json));
    const ticketId = created.json.id;

    const replied = await req('POST', `/api/support/${ticketId}/replies`, {
      token: adminToken,
      body: { message: 'It ships today — tracking will update tonight.' },
    });
    assert.equal(replied.status, 200);
    assert.equal(replied.json.replies.length, 2);
    assert.equal(replied.json.status, 'in_progress');

    const resolved = await req('PATCH', `/api/support/${ticketId}/status`, {
      token: adminToken,
      body: { status: 'resolved' },
    });
    assert.equal(resolved.status, 200);

    const mine = await req('GET', '/api/support', { token: buyer.token });
    assert.ok(mine.json.some((t) => t.id === ticketId && t.status === 'resolved'));
  });

  it('admin sees commission ledger totals consistent with seller earnings', async () => {
    const commissions = await req('GET', '/api/admin/commissions', { token: adminToken });
    assert.equal(commissions.status, 200);
    const released = commissions.json.filter((c) => c.status === 'released');
    assert.ok(released.length >= 1);
    assert.ok(released.every((c) => Math.abs(c.gross - c.commissionAmount - c.sellerEarnings) < 0.01));

    const stats = await req('GET', '/api/admin/stats', { token: adminToken });
    assert.ok(stats.json.commissionTotal >= 10);
  });
});
