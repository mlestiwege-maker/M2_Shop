import { useCallback, useEffect, useMemo, useState } from 'react';
import {
  Bar,
  BarChart,
  CartesianGrid,
  ResponsiveContainer,
  Tooltip,
  XAxis,
  YAxis,
} from 'recharts';
import { api, clearSession, fmtDate, getStoredUser, money, shortId, type SessionUser } from './api';

// ---------------------------------------------------------------------------
// Small shared pieces
// ---------------------------------------------------------------------------

type ToastFn = (msg: string) => void;

function useFetch<T>(loader: () => Promise<T>, deps: unknown[] = []) {
  const [data, setData] = useState<T | null>(null);
  const [error, setError] = useState<string | null>(null);
  const [loading, setLoading] = useState(true);
  const reload = useCallback(() => {
    setLoading(true);
    loader()
      .then((d) => { setData(d); setError(null); })
      .catch((e) => setError(e.message || 'Failed to load'))
      .finally(() => setLoading(false));
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, deps);
  useEffect(reload, [reload]);
  return { data, error, loading, reload };
}

const StatusChip = ({ status }: { status: string }) => {
  const kind =
    status === 'paid' || status === 'delivered' || status === 'approved' || status === 'resolved' || status === 'released'
      ? 'green'
      : status === 'failed' || status === 'cancelled' || status === 'rejected' || status === 'suspended' || status === 'refunded'
        ? 'red'
        : status === 'pending' || status === 'requested' || status === 'open' || status === 'initiated'
          ? 'amber'
          : status === 'shipped' || status === 'confirmed'
            ? 'blue'
            : 'purple';
  return <span className={`chip ${kind}`}>{status.replaceAll('_', ' ')}</span>;
};

const StatCard = ({ label, value, sub }: { label: string; value: string; sub?: string }) => (
  <div className="card">
    <div className="stat-label">{label}</div>
    <div className="stat-value">{value}</div>
    {sub ? <div className="stat-label">{sub}</div> : null}
  </div>
);

const SalesChart = ({ data, dataKey, label }: { data: any[]; dataKey: string; label: string }) => (
  <div className="card">
    <h3>{label}</h3>
    {data.length === 0 ? (
      <div className="empty">No sales data yet</div>
    ) : (
      <div style={{ width: '100%', height: 230 }}>
        <ResponsiveContainer>
          <BarChart data={data} margin={{ top: 8, right: 8, left: -8, bottom: 0 }}>
            <CartesianGrid strokeDasharray="3 3" stroke="#2b2b3a" vertical={false} />
            <XAxis dataKey="date" tick={{ fill: '#9a9ab0', fontSize: 11 }} axisLine={{ stroke: '#2b2b3a' }} tickLine={false} />
            <YAxis tick={{ fill: '#9a9ab0', fontSize: 11 }} axisLine={false} tickLine={false} />
            <Tooltip
              contentStyle={{ background: '#191923', border: '1px solid #2b2b3a', borderRadius: 12, color: '#fff' }}
              formatter={(v: any) => [money(Number(v)), label]}
            />
            <Bar dataKey={dataKey} fill="#792bfa" radius={[6, 6, 0, 0]} />
          </BarChart>
        </ResponsiveContainer>
      </div>
    )}
  </div>
);

const Loading = () => <div className="empty">Loading…</div>;
const LoadError = ({ msg, onRetry }: { msg: string; onRetry: () => void }) => (
  <div>
    <div className="error-banner">{msg}</div>
    <div style={{ height: 12 }} />
    <button className="btn-ghost" onClick={onRetry}>Retry</button>
  </div>
);

// ---------------------------------------------------------------------------
// Login
// ---------------------------------------------------------------------------

function LoginView({ onLoggedIn }: { onLoggedIn: (u: SessionUser) => void }) {
  const [email, setEmail] = useState('');
  const [password, setPassword] = useState('');
  const [error, setError] = useState<string | null>(null);
  const [busy, setBusy] = useState(false);

  async function submit(e: React.FormEvent) {
    e.preventDefault();
    setBusy(true);
    setError(null);
    try {
      const { user } = await api.login(email.trim(), password);
      onLoggedIn(user);
    } catch (err: any) {
      setError(err.message || 'Login failed');
    } finally {
      setBusy(false);
    }
  }

  return (
    <div className="login-wrap">
      <form className="login-card" onSubmit={submit}>
        <div className="logo-tile">🛍️</div>
        <h1 style={{ textAlign: 'center', margin: '0 0 6px', fontSize: 26 }}>M2 Shop</h1>
        <p className="muted" style={{ textAlign: 'center', marginTop: 0 }}>
          Seller &amp; Admin Dashboard<br />
          <span className="small">Shop Smart · Live Better</span>
        </p>
        <div className="field">
          <label htmlFor="email">Email address</label>
          <input id="email" type="email" value={email} onChange={(e) => setEmail(e.target.value)} placeholder="you@store.local" required />
        </div>
        <div className="field">
          <label htmlFor="password">Password</label>
          <input id="password" type="password" value={password} onChange={(e) => setPassword(e.target.value)} placeholder="Your password" required />
        </div>
        {error ? <div className="error-banner" style={{ marginBottom: 14 }}>{error}</div> : null}
        <button className="btn-primary" type="submit" disabled={busy}>
          {busy ? 'Signing in…' : 'Sign in'}
        </button>
        <p className="small muted" style={{ textAlign: 'center', marginTop: 16 }}>
          Customers: use the M2 Shop mobile/web app.<br />
          Sellers and administrators sign in here.
        </p>
      </form>
    </div>
  );
}

// ---------------------------------------------------------------------------
// Seller pages
// ---------------------------------------------------------------------------

function SellerOverview({ toast }: { toast: ToastFn }) {
  const { data, error, loading, reload } = useFetch<any>(() => api.get('/api/seller/stats'));
  useEffect(() => { if (error) toast(error); }, [error, toast]);
  if (loading) return <Loading />;
  if (error || !data) return <LoadError msg={error ?? 'Failed'} onRetry={reload} />;
  const w = data.wallet || {};
  return (
    <div>
      <div className="grid grid-4">
        <StatCard label="Earnings (all time)" value={money(data.earnings)} />
        <StatCard label="Available balance" value={money(w.availableBalance)} sub={`Pending ${money(w.pendingBalance)}`} />
        <StatCard label="Orders" value={String(data.ordersTotal ?? 0)} />
        <StatCard label="Commission paid" value={money(data.commissionPaid)} />
      </div>
      <div style={{ height: 16 }} />
      <SalesChart data={data.last7Days ?? []} dataKey="earnings" label="Earnings — last 7 days" />
      <div style={{ height: 16 }} />
      <div className="grid grid-2">
        <div className="card">
          <h3>Low stock alerts</h3>
          {(data.lowStock ?? []).length === 0 ? (
            <div className="muted">Nothing low on stock. 🎉</div>
          ) : (
            <table><tbody>
              {data.lowStock.map((p: any) => (
                <tr key={p.id}><td>{p.name}</td><td style={{ textAlign: 'right' }}><StatusChip status={p.stock === 0 ? 'cancelled' : 'pending'} /> {p.stock} left</td></tr>
              ))}
            </tbody></table>
          )}
        </div>
        <div className="card">
          <h3>Store</h3>
          {data.store ? (
            <div>
              <div style={{ fontWeight: 800, fontSize: 18 }}>{data.store.name}</div>
              <div className="muted small">@{data.store.slug}</div>
              <div style={{ marginTop: 10 }}><StatusChip status={data.store.status} /></div>
            </div>
          ) : (
            <div className="muted">No store yet — create one from the My Store page.</div>
          )}
        </div>
      </div>
    </div>
  );
}

function SellerStore({ toast }: { toast: ToastFn }) {
  const [store, setStore] = useState<any>(null);
  const [loading, setLoading] = useState(true);
  const [name, setName] = useState('');
  const [description, setDescription] = useState('');
  const [email, setEmail] = useState('');
  const [phone, setPhone] = useState('');
  const [address, setAddress] = useState('');

  const load = useCallback(async () => {
    setLoading(true);
    try {
      const mine = await api.get<any>('/api/stores/mine');
      setStore(mine);
      if (mine) {
        setName(mine.name ?? ''); setDescription(mine.description ?? '');
        setEmail(mine.contactEmail ?? ''); setPhone(mine.contactPhone ?? '');
        setAddress(mine.address ?? '');
      }
    } catch (e: any) { toast(e.message); }
    finally { setLoading(false); }
  }, [toast]);

  useEffect(() => { load(); }, [load]);

  async function save() {
    try {
      const body = { name, description, contactEmail: email, contactPhone: phone, address };
      const saved = store ? await api.put<any>('/api/stores/mine', body) : await api.post<any>('/api/stores/mine', body);
      setStore(saved);
      toast(store ? 'Store saved.' : 'Store created — awaiting admin approval.');
    } catch (e: any) { toast(e.message); }
  }

  async function uploadLogo(file: File) {
    const form = new FormData();
    form.append('image', file);
    try {
      const saved = await api.upload('/api/stores/mine/logo', form);
      setStore(saved);
      toast('Logo updated.');
    } catch (e: any) { toast(e.message); }
  }

  if (loading) return <Loading />;
  return (
    <div className="card" style={{ maxWidth: 720 }}>
      <h3>{store ? 'Your store' : 'Create your store'}</h3>
      {store ? (
        <div className="row" style={{ marginBottom: 16 }}>
          {store.logoUrl ? <img className="thumb" src={store.logoUrl} alt="" /> : null}
          <div>
            <div style={{ fontWeight: 800 }}>{store.name}</div>
            <div className="small muted">@{store.slug}</div>
          </div>
          <StatusChip status={store.status} />
          <label className="btn-ghost" style={{ marginLeft: 'auto', marginBottom: 0 }}>
            Upload logo
            <input type="file" accept="image/*" hidden onChange={(e) => { const f = e.target.files?.[0]; if (f) uploadLogo(f); }} />
          </label>
        </div>
      ) : null}
      <div className="field"><label>Store name</label><input value={name} onChange={(e) => setName(e.target.value)} placeholder="e.g. Alpha Gadgets" /></div>
      <div className="field"><label>Description</label><textarea rows={3} value={description} onChange={(e) => setDescription(e.target.value)} /></div>
      <div className="form-grid">
        <div className="field"><label>Contact email</label><input value={email} onChange={(e) => setEmail(e.target.value)} /></div>
        <div className="field"><label>Contact phone</label><input value={phone} onChange={(e) => setPhone(e.target.value)} /></div>
      </div>
      <div className="field"><label>Store address</label><input value={address} onChange={(e) => setAddress(e.target.value)} /></div>
      <button className="btn-primary" style={{ width: 'auto', padding: '12px 22px' }} onClick={save}>
        {store ? 'Save changes' : 'Create store'}
      </button>
      {store?.status === 'pending' ? (
        <p className="small muted" style={{ marginTop: 12 }}>An administrator must approve your store before you can add products.</p>
      ) : null}
    </div>
  );
}

function SellerProducts({ toast }: { toast: ToastFn }) {
  const [products, setProducts] = useState<any[]>([]);
  const [categories, setCategories] = useState<any[]>([]);
  const [loading, setLoading] = useState(true);
  const [form, setForm] = useState({ name: '', price: '', originalPrice: '', category: 'General', stock: '10', description: '' });
  const [image, setImage] = useState<File | null>(null);
  const [creating, setCreating] = useState(false);

  const load = useCallback(async () => {
    setLoading(true);
    try {
      const [mine, cats] = await Promise.all([
        api.get<any>('/api/products?limit=50'),
        api.get<any[]>('/api/categories'),
      ]);
      const me = (JSON.parse(localStorage.getItem('m2_dashboard_user') || '{}') as any).id;
      setProducts((mine.products ?? []).filter((p: any) => p.seller?.id === me));
      setCategories(cats);
      if (cats.length && form.category === 'General') setForm((f) => ({ ...f, category: cats[0].name }));
    } catch (e: any) { toast(e.message); }
    finally { setLoading(false); }
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [toast]);

  useEffect(() => { load(); }, [load]);

  async function create(e: React.FormEvent) {
    e.preventDefault();
    setCreating(true);
    try {
      const fd = new FormData();
      fd.append('name', form.name);
      fd.append('price', form.price);
      if (form.originalPrice) fd.append('originalPrice', form.originalPrice);
      fd.append('category', form.category);
      fd.append('stock', form.stock);
      fd.append('description', form.description);
      if (image) fd.append('image', image);
      await api.upload('/api/products', fd);
      toast('Product created.');
      setForm({ name: '', price: '', originalPrice: '', category: categories[0]?.name ?? 'General', stock: '10', description: '' });
      setImage(null);
      load();
    } catch (err: any) { toast(err.message); }
    finally { setCreating(false); }
  }

  async function setStock(p: any, stock: number) {
    try {
      await api.put(`/api/products/${p.id}`, { stock: Math.max(0, stock) });
      setProducts((prev) => prev.map((x) => (x.id === p.id ? { ...x, stock: Math.max(0, stock) } : x)));
    } catch (e: any) { toast(e.message); }
  }

  async function remove(p: any) {
    if (!window.confirm(`Delete "${p.name}"?`)) return;
    try { await api.del(`/api/products/${p.id}`); load(); }
    catch (e: any) { toast(e.message); }
  }

  if (loading) return <Loading />;
  return (
    <div>
      <form className="card" onSubmit={create} style={{ marginBottom: 16 }}>
        <h3>Add product</h3>
        <div className="form-grid">
          <div className="field"><label>Name</label><input required value={form.name} onChange={(e) => setForm({ ...form, name: e.target.value })} /></div>
          <div className="field"><label>Category</label>
            <select value={form.category} onChange={(e) => setForm({ ...form, category: e.target.value })}>
              {categories.map((c: any) => <option key={c.id} value={c.name}>{c.name}</option>)}
            </select>
          </div>
          <div className="field"><label>Price ($)</label><input required type="number" step="0.01" min="0" value={form.price} onChange={(e) => setForm({ ...form, price: e.target.value })} /></div>
          <div className="field"><label>Original price ($, optional)</label><input type="number" step="0.01" min="0" value={form.originalPrice} onChange={(e) => setForm({ ...form, originalPrice: e.target.value })} /></div>
          <div className="field"><label>Stock</label><input type="number" min="0" value={form.stock} onChange={(e) => setForm({ ...form, stock: e.target.value })} /></div>
          <div className="field"><label>Photo</label><input type="file" accept="image/*" onChange={(e) => setImage(e.target.files?.[0] ?? null)} /></div>
        </div>
        <div className="field"><label>Description</label><textarea rows={2} value={form.description} onChange={(e) => setForm({ ...form, description: e.target.value })} /></div>
        <button className="btn-primary" style={{ width: 'auto', padding: '12px 22px' }} disabled={creating}>
          {creating ? 'Creating…' : 'Add product'}
        </button>
      </form>

      <div className="card">
        <h3>Your products ({products.length})</h3>
        {products.length === 0 ? (
          <div className="empty">No products yet. Add your first product above.</div>
        ) : (
          <div style={{ overflowX: 'auto' }}>
            <table>
              <thead><tr><th>Product</th><th>Price</th><th>Stock</th><th>Sold</th><th>Actions</th></tr></thead>
              <tbody>
                {products.map((p: any) => (
                  <tr key={p.id}>
                    <td><div className="row">{p.imageUrl ? <img className="thumb" src={p.imageUrl} alt="" /> : null}<span>{p.name}</span></div></td>
                    <td>{money(p.price)}</td>
                    <td>
                      <div className="row">
                        <button className="btn-ghost" onClick={() => setStock(p, p.stock - 1)}>−</button>
                        <strong>{p.stock}</strong>
                        <button className="btn-ghost" onClick={() => setStock(p, p.stock + 1)}>+</button>
                      </div>
                    </td>
                    <td>{p.soldCount ?? 0}</td>
                    <td><button className="btn-ghost btn-danger" onClick={() => remove(p)}>Delete</button></td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        )}
      </div>
    </div>
  );
}

function SellerOrders({ toast }: { toast: ToastFn }) {
  const [orders, setOrders] = useState<any[]>([]);
  const [loading, setLoading] = useState(true);

  const load = useCallback(async () => {
    setLoading(true);
    try { setOrders(await api.get<any[]>('/api/seller/orders')); }
    catch (e: any) { toast(e.message); }
    finally { setLoading(false); }
  }, [toast]);

  useEffect(() => { load(); }, [load]);

  async function advance(o: any) {
    const next = o.status === 'confirmed' ? 'packed' : o.status === 'packed' ? 'shipped' : o.status === 'shipped' ? 'delivered' : null;
    if (!next) return;
    let trackingNumber: string | undefined;
    if (next === 'shipped') {
      const entered = window.prompt('Tracking number', o.trackingNumber ?? '');
      if (entered === null) return;
      trackingNumber = entered;
    }
    try {
      await api.patch(`/api/seller/orders/${o.id}/status`, { status: next, trackingNumber });
      toast(`Order marked ${next}.`);
      load();
    } catch (e: any) { toast(e.message); }
  }

  if (loading) return <Loading />;
  return (
    <div className="card">
      <h3>Your orders ({orders.length})</h3>
      {orders.length === 0 ? (
        <div className="empty">No orders yet — they will appear here when customers buy from your store.</div>
      ) : (
        <div style={{ overflowX: 'auto' }}>
          <table>
            <thead><tr><th>Order</th><th>Buyer</th><th>Items</th><th>You earn</th><th>Status</th><th>Action</th></tr></thead>
            <tbody>
              {orders.map((o: any) => (
                <tr key={o.id}>
                  <td>{shortId(o.id)}<div className="small muted">{fmtDate(o.createdAt)}</div></td>
                  <td>{o.buyer?.fullName ?? '—'}</td>
                  <td>{(o.items ?? []).map((i: any) => `${i.name} ×${i.quantity}`).join(', ')}</td>
                  <td>{money(o.sellerEarnings)}</td>
                  <td><StatusChip status={o.status} /></td>
                  <td>
                    {o.status === 'confirmed' || o.status === 'packed' || o.status === 'shipped' ? (
                      <button className="btn-ghost" onClick={() => advance(o)}>
                        {o.status === 'confirmed' ? 'Mark packed' : o.status === 'packed' ? 'Ship' : 'Mark delivered'}
                      </button>
                    ) : <span className="muted small">—</span>}
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      )}
    </div>
  );
}

function SellerWallet({ toast }: { toast: ToastFn }) {
  const { data, error, loading, reload } = useFetch<any>(() => api.get('/api/seller/wallet'));
  const [amount, setAmount] = useState('');
  const [method, setMethod] = useState('bank_transfer');
  const payouts = useFetch<any[]>(() => api.get('/api/seller/payouts'));

  useEffect(() => { if (error) toast(error); }, [error, toast]);
  if (loading || !data) return <Loading />;

  async function request() {
    const value = Number(amount);
    if (!value || value <= 0) return toast('Enter a valid amount');
    try {
      await api.post('/api/seller/payouts', { amount: value, method });
      toast('Payout requested — an admin will process it.');
      setAmount('');
      reload(); payouts.reload();
    } catch (e: any) { toast(e.message); }
  }

  return (
    <div>
      <div className="grid grid-4">
        <StatCard label="Available" value={money(data.availableBalance)} />
        <StatCard label="Pending" value={money(data.pendingBalance)} />
        <StatCard label="Total earned" value={money(data.totalEarned)} />
        <StatCard label="Withdrawn" value={money(data.totalWithdrawn)} />
      </div>
      <div style={{ height: 16 }} />
      <div className="grid grid-2">
        <div className="card">
          <h3>Request payout</h3>
          <div className="field"><label>Amount ($)</label><input type="number" step="0.01" min="0" value={amount} onChange={(e) => setAmount(e.target.value)} /></div>
          <div className="field"><label>Method</label>
            <select value={method} onChange={(e) => setMethod(e.target.value)}>
              <option value="bank_transfer">Bank transfer</option>
              <option value="ecocash">EcoCash</option>
              <option value="onemoney">OneMoney</option>
              <option value="innbucks">InnBucks</option>
            </select>
          </div>
          <button className="btn-primary" style={{ width: 'auto', padding: '12px 20px' }} onClick={request}>Request payout</button>
        </div>
        <div className="card">
          <h3>Payout history</h3>
          {(payouts.data ?? []).length === 0 ? (
            <div className="muted">No payouts yet.</div>
          ) : (
            <table><tbody>
              {(payouts.data ?? []).map((p: any) => (
                <tr key={p.id}>
                  <td>{money(p.amount)}<div className="small muted">{p.method} · {fmtDate(p.createdAt)}</div></td>
                  <td style={{ textAlign: 'right' }}><StatusChip status={p.status} /></td>
                </tr>
              ))}
            </tbody></table>
          )}
        </div>
      </div>
    </div>
  );
}

function SellerReviews({ toast }: { toast: ToastFn }) {
  const [rows, setRows] = useState<any[]>([]);
  const [loading, setLoading] = useState(true);

  useEffect(() => {
    (async () => {
      try {
        const me = (JSON.parse(localStorage.getItem('m2_dashboard_user') || '{}') as any).id;
        const data = await api.get<any>('/api/products?limit=50');
        const mine = (data.products ?? []).filter((p: any) => p.seller?.id === me);
        const all: any[] = [];
        for (const p of mine) {
          // eslint-disable-next-line no-await-in-loop
          const reviews = await api.get<any[]>(`/api/products/${p.id}/reviews`).catch(() => []);
          for (const r of reviews) all.push({ ...r, productName: p.name });
        }
        setRows(all);
      } catch (e: any) { toast(e.message); }
      finally { setLoading(false); }
    })();
  }, [toast]);

  if (loading) return <Loading />;
  return (
    <div className="card">
      <h3>Reviews on your products ({rows.length})</h3>
      {rows.length === 0 ? <div className="empty">No reviews yet.</div> : (
        <table><thead><tr><th>Product</th><th>Customer</th><th>Rating</th><th>Comment</th></tr></thead>
          <tbody>{rows.map((r: any) => (
            <tr key={r.id}><td>{r.productName}</td><td>{r.user?.fullName ?? 'Customer'}</td><td>{'★'.repeat(Math.round(r.rating))}</td><td>{r.comment}</td></tr>
          ))}</tbody>
        </table>
      )}
    </div>
  );
}

// ---------------------------------------------------------------------------
// Admin pages
// ---------------------------------------------------------------------------

function AdminOverview({ toast }: { toast: ToastFn }) {
  const { data, error, loading, reload } = useFetch<any>(() => api.get('/api/admin/stats'));
  useEffect(() => { if (error) toast(error); }, [error, toast]);
  if (loading) return <Loading />;
  if (error || !data) return <LoadError msg={error ?? 'Failed'} onRetry={reload} />;
  return (
    <div>
      <div className="grid grid-4">
        <StatCard label="Revenue (all time)" value={money(data.revenueAllTime)} sub={`Today ${money(data.revenueToday)}`} />
        <StatCard label="Commission earned" value={money(data.commissionTotal)} sub={`Pending stores ${data.pendingStores ?? 0}`} />
        <StatCard label="Orders" value={String(data.ordersTotal ?? 0)} sub={`Pending payouts ${data.pendingPayouts ?? 0}`} />
        <StatCard label="Customers" value={String(data.customers ?? 0)} sub={`Products ${data.products ?? 0}`} />
      </div>
      <div style={{ height: 16 }} />
      <SalesChart data={data.last7Days ?? []} dataKey="revenue" label="Sales — last 7 days" />
      <div style={{ height: 16 }} />
      <div className="grid grid-2">
        <div className="card">
          <h3>Low stock</h3>
          {(data.lowStock ?? []).length === 0 ? <div className="muted">Nothing low. 🎉</div> : (
            <table><tbody>{data.lowStock.map((p: any) => (
              <tr key={p.id}><td>{p.name}</td><td style={{ textAlign: 'right' }}>{p.stock} left</td></tr>
            ))}</tbody></table>
          )}
        </div>
        <div className="card">
          <h3>Best sellers</h3>
          {(data.bestSellers ?? []).length === 0 ? <div className="muted">No sales yet.</div> : (
            <table><tbody>{data.bestSellers.map((p: any, i: number) => (
              <tr key={p.id}><td>#{i + 1} {p.name}</td><td style={{ textAlign: 'right' }}>{p.soldCount} sold</td></tr>
            ))}</tbody></table>
          )}
        </div>
      </div>
      <div style={{ height: 16 }} />
      <div className="card">
        <h3>Recent orders</h3>
        {(data.recentOrders ?? []).length === 0 ? <div className="muted">No orders yet.</div> : (
          <div style={{ overflowX: 'auto' }}>
            <table>
              <thead><tr><th>Order</th><th>Items</th><th>Total</th><th>Payment</th><th>Status</th></tr></thead>
              <tbody>{data.recentOrders.map((o: any) => (
                <tr key={o.id}>
                  <td>{shortId(o.id)}<div className="small muted">{fmtDate(o.createdAt)}</div></td>
                  <td>{(o.items ?? []).reduce((s: number, i: any) => s + i.quantity, 0)}</td>
                  <td>{money(o.total)}</td>
                  <td>{o.paymentMethod} · {o.paymentStatus}</td>
                  <td><StatusChip status={o.status} /></td>
                </tr>
              ))}</tbody>
            </table>
          </div>
        )}
      </div>
    </div>
  );
}

function AdminStores({ toast }: { toast: ToastFn }) {
  const { data, error, loading, reload } = useFetch<any[]>(() => api.get('/api/admin/stores'));
  useEffect(() => { if (error) toast(error); }, [error, toast]);

  async function setStatus(id: string, status: string) {
    try { await api.patch(`/api/admin/stores/${id}`, { status }); toast(`Store ${status}.`); reload(); }
    catch (e: any) { toast(e.message); }
  }
  async function setRate(id: string) {
    const entered = window.prompt('Commission rate (%)', '5');
    if (entered === null) return;
    try { await api.patch(`/api/admin/stores/${id}`, { commissionRate: Number(entered) }); toast('Commission updated.'); reload(); }
    catch (e: any) { toast(e.message); }
  }

  if (loading) return <Loading />;
  return (
    <div className="card">
      <h3>All stores ({data?.length ?? 0})</h3>
      {(data ?? []).length === 0 ? <div className="empty">No stores yet.</div> : (
        <div style={{ overflowX: 'auto' }}>
          <table>
            <thead><tr><th>Store</th><th>Owner</th><th>Commission</th><th>Status</th><th>Actions</th></tr></thead>
            <tbody>{(data ?? []).map((s: any) => (
              <tr key={s.id}>
                <td><strong>{s.name}</strong><div className="small muted">@{s.slug}</div></td>
                <td>{s.ownerName ?? s.ownerEmail ?? '—'}</td>
                <td>{s.commissionRate ?? 'default'}%</td>
                <td><StatusChip status={s.status} /></td>
                <td>
                  <div className="row">
                    {s.status !== 'approved' ? <button className="btn-ghost" onClick={() => setStatus(s.id, 'approved')}>Approve</button> : null}
                    {s.status === 'approved' ? <button className="btn-ghost btn-danger" onClick={() => setStatus(s.id, 'suspended')}>Suspend</button> : null}
                    {s.status === 'suspended' ? <button className="btn-ghost" onClick={() => setStatus(s.id, 'approved')}>Reinstate</button> : null}
                    <button className="btn-ghost" onClick={() => setRate(s.id)}>Rate %</button>
                  </div>
                </td>
              </tr>
            ))}</tbody>
          </table>
        </div>
      )}
    </div>
  );
}

function AdminUsers({ toast, currentUserId }: { toast: ToastFn; currentUserId: string }) {
  const [roleFilter, setRoleFilter] = useState('');
  const { data, error, loading, reload } = useFetch<any>(() =>
    api.get(`/api/admin/users?limit=100${roleFilter ? `&role=${roleFilter}` : ''}`), [roleFilter]);
  useEffect(() => { if (error) toast(error); }, [error, toast]);

  async function setRole(id: string, role: string) {
    try { await api.patch(`/api/admin/users/${id}/role`, { role }); toast('Role updated.'); reload(); }
    catch (e: any) { toast(e.message); }
  }

  if (loading) return <Loading />;
  const users = data?.users ?? [];
  return (
    <div className="card">
      <div className="row" style={{ marginBottom: 14 }}>
        <h3 style={{ margin: 0 }}>Users ({data?.total ?? users.length})</h3>
        <span style={{ flex: 1 }} />
        <select style={{ width: 180 }} value={roleFilter} onChange={(e) => setRoleFilter(e.target.value)}>
          <option value="">All roles</option><option value="buyer">Customers</option>
          <option value="supplier">Sellers</option><option value="delivery">Delivery</option><option value="admin">Admins</option>
        </select>
      </div>
      <div style={{ overflowX: 'auto' }}>
        <table>
          <thead><tr><th>Name</th><th>Email</th><th>Role</th><th>Loyalty</th><th>Change role</th></tr></thead>
          <tbody>{users.map((u: any) => (
            <tr key={u.id}>
              <td>{u.fullName}</td><td>{u.email}</td>
              <td><StatusChip status={u.role} /></td>
              <td>{u.loyaltyPoints ?? 0} pts</td>
              <td>
                {u.id === currentUserId ? <span className="muted small">You</span> : (
                  <select style={{ width: 150 }} value={u.role} onChange={(e) => setRole(u.id, e.target.value)}>
                    <option value="buyer">Customer</option><option value="supplier">Seller</option>
                    <option value="delivery">Delivery</option><option value="admin">Admin</option>
                  </select>
                )}
              </td>
            </tr>
          ))}</tbody>
        </table>
      </div>
    </div>
  );
}

function AdminLedger({ toast }: { toast: ToastFn }) {
  const commissions = useFetch<any[]>(() => api.get('/api/admin/commissions'));
  const payouts = useFetch<any[]>(() => api.get('/api/admin/payouts'));
  useEffect(() => { if (commissions.error) toast(commissions.error); }, [commissions.error, toast]);

  async function processPayout(id: string, status: string) {
    try { await api.patch(`/api/admin/payouts/${id}`, { status }); toast(`Payout ${status}.`); payouts.reload(); }
    catch (e: any) { toast(e.message); }
  }

  if (commissions.loading) return <Loading />;
  return (
    <div className="grid grid-2" style={{ alignItems: 'start' }}>
      <div className="card">
        <h3>Commissions ledger</h3>
        {(commissions.data ?? []).length === 0 ? <div className="muted">No commissions yet.</div> : (
          <div style={{ overflowX: 'auto' }}>
            <table>
              <thead><tr><th>Seller</th><th>Gross</th><th>Fee</th><th>Earns</th><th>Status</th></tr></thead>
              <tbody>{(commissions.data ?? []).slice(0, 30).map((c: any) => (
                <tr key={c.id}>
                  <td>{c.sellerName ?? '—'}<div className="small muted">{c.storeName}</div></td>
                  <td>{money(c.gross)}</td><td>{money(c.commissionAmount)} ({c.commissionRate}%)</td>
                  <td>{money(c.sellerEarnings)}</td><td><StatusChip status={c.status} /></td>
                </tr>
              ))}</tbody>
            </table>
          </div>
        )}
      </div>
      <div className="card">
        <h3>Payouts</h3>
        {(payouts.data ?? []).length === 0 ? <div className="muted">No payout requests.</div> : (
          <table>
            <thead><tr><th>Seller</th><th>Amount</th><th>Status</th><th>Action</th></tr></thead>
            <tbody>{(payouts.data ?? []).map((p: any) => (
              <tr key={p.id}>
                <td>{p.sellerName ?? p.sellerEmail ?? '—'}<div className="small muted">{p.method}</div></td>
                <td>{money(p.amount)}</td>
                <td><StatusChip status={p.status} /></td>
                <td>
                  {p.status === 'requested' || p.status === 'approved' ? (
                    <div className="row">
                      <button className="btn-ghost" onClick={() => processPayout(p.id, 'paid')}>Pay</button>
                      <button className="btn-ghost btn-danger" onClick={() => processPayout(p.id, 'rejected')}>Reject</button>
                    </div>
                  ) : <span className="muted small">—</span>}
                </td>
              </tr>
            ))}</tbody>
          </table>
        )}
      </div>
    </div>
  );
}

function AdminDeliveries({ toast }: { toast: ToastFn }) {
  const deliveries = useFetch<any[]>(() => api.get('/api/deliveries'));
  const couriers = useFetch<any>(() => api.get('/api/admin/users?role=delivery&limit=100'));
  useEffect(() => { if (deliveries.error) toast(deliveries.error); }, [deliveries.error, toast]);

  async function assign(id: string, courierId: string) {
    try { await api.patch(`/api/deliveries/${id}/assign`, { courierId }); toast('Courier assigned.'); deliveries.reload(); }
    catch (e: any) { toast(e.message); }
  }

  if (deliveries.loading) return <Loading />;
  const courierList = couriers.data?.users ?? [];
  return (
    <div className="card">
      <h3>Deliveries ({deliveries.data?.length ?? 0})</h3>
      {(deliveries.data ?? []).length === 0 ? <div className="muted">No deliveries yet.</div> : (
        <div style={{ overflowX: 'auto' }}>
          <table>
            <thead><tr><th>Seller order</th><th>Seller</th><th>Courier</th><th>Status</th><th>Assign</th></tr></thead>
            <tbody>{(deliveries.data ?? []).map((d: any) => (
              <tr key={d.id}>
                <td>{shortId(d.sellerOrder)}</td>
                <td>{d.seller?.fullName ?? '—'}</td>
                <td>{d.courier?.fullName ?? 'Unassigned'}</td>
                <td><StatusChip status={d.status} /></td>
                <td>
                  <select style={{ width: 190 }} defaultValue="" onChange={(e) => { if (e.target.value) assign(d.id, e.target.value); }}>
                    <option value="">Select courier…</option>
                    {courierList.map((c: any) => <option key={c.id} value={c.id}>{c.fullName} ({c.email})</option>)}
                  </select>
                </td>
              </tr>
            ))}</tbody>
          </table>
          {courierList.length === 0 ? <p className="small muted" style={{ marginTop: 10 }}>No delivery-role users yet — create one (register, then set role to Delivery in Users).</p> : null}
        </div>
      )}
    </div>
  );
}

function AdminSupport({ toast }: { toast: ToastFn }) {
  const { data, error, loading, reload } = useFetch<any[]>(() => api.get('/api/support'));
  const [selected, setSelected] = useState<any>(null);
  const [reply, setReply] = useState('');
  useEffect(() => { if (error) toast(error); }, [error, toast]);

  async function sendReply() {
    if (!selected || !reply.trim()) return;
    try {
      const updated = await api.post<any>(`/api/support/${selected.id}/replies`, { message: reply });
      setSelected(updated); setReply(''); reload();
    } catch (e: any) { toast(e.message); }
  }

  async function setStatus(status: string) {
    try {
      const updated = await api.patch<any>(`/api/support/${selected.id}/status`, { status });
      setSelected(updated); reload();
    } catch (e: any) { toast(e.message); }
  }

  if (loading) return <Loading />;
  return (
    <div className="grid grid-2" style={{ alignItems: 'start' }}>
      <div className="card">
        <h3>Tickets ({data?.length ?? 0})</h3>
        {(data ?? []).length === 0 ? <div className="muted">No tickets.</div> : (
          <table><tbody>
            {(data ?? []).map((t: any) => (
              <tr key={t.id} onClick={() => setSelected(t)} style={{ cursor: 'pointer' }}>
                <td><strong>{t.subject}</strong><div className="small muted">{t.category} · {t.user?.fullName ?? ''}</div></td>
                <td style={{ textAlign: 'right' }}><StatusChip status={t.status} /></td>
              </tr>
            ))}
          </tbody></table>
        )}
      </div>
      <div className="card">
        {selected ? (
          <div>
            <div className="row" style={{ marginBottom: 12 }}>
              <strong style={{ flex: 1 }}>{selected.subject}</strong>
              <select style={{ width: 160 }} value={selected.status} onChange={(e) => setStatus(e.target.value)}>
                <option value="open">Open</option><option value="in_progress">In progress</option>
                <option value="resolved">Resolved</option><option value="closed">Closed</option>
              </select>
            </div>
            {(selected.replies ?? []).map((r: any, i: number) => (
              <div key={i} style={{ marginBottom: 10, padding: 12, borderRadius: 12, background: r.authorRole === 'customer' ? '#191923' : 'rgba(121,43,250,.14)', border: '1px solid #2b2b3a' }}>
                <div className="small" style={{ color: r.authorRole === 'customer' ? '#9a9ab0' : '#9b5cff', fontWeight: 700 }}>{r.authorName || r.authorRole}</div>
                <div style={{ marginTop: 4 }}>{r.message}</div>
              </div>
            ))}
            <div className="row">
              <input style={{ flex: 1 }} value={reply} onChange={(e) => setReply(e.target.value)} placeholder="Reply to customer…" />
              <button className="btn-primary" style={{ width: 'auto', padding: '11px 18px' }} onClick={sendReply}>Send</button>
            </div>
          </div>
        ) : <div className="muted">Select a ticket to view the conversation.</div>}
      </div>
    </div>
  );
}

function AdminSettings({ toast }: { toast: ToastFn }) {
  const { data, error, loading, reload } = useFetch<any>(() => api.get('/api/settings'));
  const [form, setForm] = useState<any>(null);
  useEffect(() => { if (error) toast(error); if (data) setForm(data); }, [data, error, toast]);
  if (loading || !form) return <Loading />;

  async function save() {
    try {
      const saved = await api.patch<any>('/api/settings', {
        storeName: form.storeName, supportEmail: form.supportEmail, supportPhone: form.supportPhone,
        whatsappNumber: form.whatsappNumber, deliveryFee: Number(form.deliveryFee),
        freeDeliveryThreshold: Number(form.freeDeliveryThreshold),
        commissionPercent: Number(form.commissionPercent), payoutHoldDays: Number(form.payoutHoldDays),
        bankTransferInstructions: form.bankTransferInstructions,
      });
      setForm(saved);
      toast('Settings saved.');
    } catch (e: any) { toast(e.message); }
  }

  const field = (label: string, key: string, type: string = 'text') => (
    <div className="field">
      <label>{label}</label>
      <input type={type} value={form[key] ?? ''} onChange={(e) => setForm({ ...form, [key]: e.target.value })} />
    </div>
  );

  return (
    <div className="card" style={{ maxWidth: 760 }}>
      <h3>Marketplace settings</h3>
      <div className="form-grid">
        {field('Store name', 'storeName')}
        {field('Marketplace commission %', 'commissionPercent', 'number')}
        {field('Delivery fee ($)', 'deliveryFee', 'number')}
        {field('Free delivery above ($)', 'freeDeliveryThreshold', 'number')}
        {field('Payout hold (days)', 'payoutHoldDays', 'number')}
        {field('Support email', 'supportEmail')}
        {field('Support phone', 'supportPhone')}
        {field('WhatsApp number', 'whatsappNumber')}
      </div>
      <div className="field">
        <label>Bank transfer instructions</label>
        <textarea rows={3} value={form.bankTransferInstructions ?? ''} onChange={(e) => setForm({ ...form, bankTransferInstructions: e.target.value })} />
      </div>
      <button className="btn-primary" style={{ width: 'auto', padding: '12px 22px' }} onClick={save}>Save settings</button>
      <button className="btn-ghost" style={{ marginLeft: 10 }} onClick={reload}>Reload</button>
    </div>
  );
}

function AdminAudit({ toast }: { toast: ToastFn }) {
  const { data, error, loading, reload } = useFetch<any[]>(() => api.get('/api/admin/audit'));
  useEffect(() => { if (error) toast(error); }, [error, toast]);
  if (loading) return <Loading />;
  return (
    <div className="card">
      <h3>Audit log ({data?.length ?? 0})</h3>
      {(data ?? []).length === 0 ? <div className="muted">No administrative activity recorded yet.</div> : (
        <table>
          <thead><tr><th>When</th><th>Actor</th><th>Action</th><th>Entity</th></tr></thead>
          <tbody>{(data ?? []).map((e: any) => (
            <tr key={e.id}><td>{fmtDate(e.createdAt)}</td><td>{e.actorName || '—'}</td><td>{e.action}</td><td>{e.entity}</td></tr>
          ))}</tbody>
        </table>
      )}
      <button className="btn-ghost" style={{ marginTop: 12 }} onClick={reload}>Refresh</button>
    </div>
  );
}

// ---------------------------------------------------------------------------
// App shell
// ---------------------------------------------------------------------------

export default function App() {
  const [user, setUser] = useState<SessionUser | null>(() => getStoredUser());
  const [page, setPage] = useState('overview');
  const [toastMsg, setToastMsg] = useState<string | null>(null);

  const toast = useCallback((msg: string) => {
    setToastMsg(msg);
    window.setTimeout(() => setToastMsg((cur) => (cur === msg ? null : cur)), 3600);
  }, []);

  useEffect(() => {
    if (user) {
      api.me().then(setUser).catch(() => { clearSession(); setUser(null); });
    }
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, []);

  useEffect(() => { setPage('overview'); }, [user?.role]);

  const nav = useMemo(() => {
    if (!user) return [];
    const isAdmin = user.role === 'admin';
    const isSeller = user.role === 'supplier' || isAdmin;
    const items: { id: string; label: string; icon: string; badge?: number }[] = [];
    if (isAdmin) {
      items.push(
        { id: 'overview', label: 'Dashboard', icon: '▣' },
        { id: 'stores', label: 'Stores', icon: '🏪' },
        { id: 'users', label: 'Users & Staff', icon: '👥' },
        { id: 'ledger', label: 'Commissions & Payouts', icon: '💳' },
        { id: 'deliveries', label: 'Deliveries', icon: '🚚' },
        { id: 'support', label: 'Support tickets', icon: '🎧' },
        { id: 'settings', label: 'Settings', icon: '⚙️' },
        { id: 'audit', label: 'Audit log', icon: '📜' },
      );
    } else if (isSeller) {
      items.push(
        { id: 'overview', label: 'Overview', icon: '▣' },
        { id: 'store', label: 'My Store', icon: '🏪' },
        { id: 'products', label: 'Products', icon: '📦' },
        { id: 'orders', label: 'Orders', icon: '🧾' },
        { id: 'wallet', label: 'Wallet & Payouts', icon: '💰' },
        { id: 'reviews', label: 'Reviews', icon: '★' },
      );
    }
    return items;
  }, [user]);

  if (!user) {
    return (
      <>
        <LoginView onLoggedIn={setUser} />
        {toastMsg ? <div className="toast">{toastMsg}</div> : null}
      </>
    );
  }

  const isAdmin = user.role === 'admin';
  const isSeller = user.role === 'supplier' || isAdmin;
  const title = nav.find((n) => n.id === page)?.label ?? 'Dashboard';

  return (
    <div className="shell">
      <aside className="sidebar">
        <div className="brand">
          <div className="brand-tile">🛍️</div>
          <div className="brand-text">
            <div style={{ fontWeight: 800, fontSize: 17 }}>M2 Shop</div>
            <div className="small muted">{isAdmin ? 'Hub Admin' : 'Seller Dashboard'}</div>
          </div>
        </div>
        {nav.map((item) => (
          <button
            key={item.id}
            className={`nav-item ${page === item.id ? 'active' : ''}`}
            onClick={() => setPage(item.id)}
          >
            <span aria-hidden>{item.icon}</span>
            <span className="nav-label">{item.label}</span>
            {item.badge ? <span className="badge">{item.badge}</span> : null}
          </button>
        ))}
        <div style={{ flex: 1 }} />
        <button
          className="nav-item"
          onClick={() => { clearSession(); setUser(null); }}
        >
          <span aria-hidden>⎋</span>
          <span className="nav-label">Logout</span>
        </button>
      </aside>

      <main className="main">
        <div className="topbar">
          <h1>{title}</h1>
          <span className="spacer" />
          <div style={{ textAlign: 'right' }}>
            <div style={{ fontWeight: 700, fontSize: 14 }}>{user.fullName}</div>
            <div className="small muted" style={{ textTransform: 'capitalize' }}>{user.role}</div>
          </div>
          <div className="avatar">{user.fullName?.[0]?.toUpperCase() ?? 'M'}</div>
        </div>

        {!isSeller ? (
          <div className="card">
            <h3>Dashboard access restricted</h3>
            <p className="muted">
              The web dashboard is for sellers and administrators. Customers shop in the
              M2 Shop app. Delivery couriers use the deliveries view in the mobile app.
            </p>
            <button className="btn-ghost" onClick={() => { clearSession(); setUser(null); }}>Sign out</button>
          </div>
        ) : isAdmin ? (
          <>
            {page === 'overview' && <AdminOverview toast={toast} />}
            {page === 'stores' && <AdminStores toast={toast} />}
            {page === 'users' && <AdminUsers toast={toast} currentUserId={user.id} />}
            {page === 'ledger' && <AdminLedger toast={toast} />}
            {page === 'deliveries' && <AdminDeliveries toast={toast} />}
            {page === 'support' && <AdminSupport toast={toast} />}
            {page === 'settings' && <AdminSettings toast={toast} />}
            {page === 'audit' && <AdminAudit toast={toast} />}
          </>
        ) : (
          <>
            {page === 'overview' && <SellerOverview toast={toast} />}
            {page === 'store' && <SellerStore toast={toast} />}
            {page === 'products' && <SellerProducts toast={toast} />}
            {page === 'orders' && <SellerOrders toast={toast} />}
            {page === 'wallet' && <SellerWallet toast={toast} />}
            {page === 'reviews' && <SellerReviews toast={toast} />}
          </>
        )}
      </main>
      {toastMsg ? <div className="toast">{toastMsg}</div> : null}
    </div>
  );
}
