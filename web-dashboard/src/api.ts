// Typed-ish API client for the M2 backend (same API the Flutter app uses).
const TOKEN_KEY = 'm2_dashboard_token';
const USER_KEY = 'm2_dashboard_user';

export interface SessionUser {
  id: string;
  fullName: string;
  email: string;
  role: string;
  loyaltyPoints?: number;
  referralCode?: string | null;
}

export function getToken(): string | null {
  return localStorage.getItem(TOKEN_KEY);
}

export function getStoredUser(): SessionUser | null {
  try {
    const raw = localStorage.getItem(USER_KEY);
    return raw ? (JSON.parse(raw) as SessionUser) : null;
  } catch {
    return null;
  }
}

export function storeSession(token: string, user: SessionUser) {
  localStorage.setItem(TOKEN_KEY, token);
  localStorage.setItem(USER_KEY, JSON.stringify(user));
}

export function clearSession() {
  localStorage.removeItem(TOKEN_KEY);
  localStorage.removeItem(USER_KEY);
}

export class ApiError extends Error {
  status: number;
  constructor(message: string, status: number) {
    super(message);
    this.status = status;
  }
}

async function request<T>(method: string, path: string, body?: unknown): Promise<T> {
  const token = getToken();
  const res = await fetch(path, {
    method,
    headers: {
      'Content-Type': 'application/json',
      ...(token ? { Authorization: `Bearer ${token}` } : {}),
    },
    body: body !== undefined ? JSON.stringify(body) : undefined,
  });
  const data = (await res.json().catch(() => null)) as any;
  if (!res.ok) {
    throw new ApiError(data?.error || data?.message || `Request failed (${res.status})`, res.status);
  }
  return data as T;
}

export const api = {
  get: <T>(path: string) => request<T>('GET', path),
  post: <T>(path: string, body?: unknown) => request<T>('POST', path, body ?? {}),
  patch: <T>(path: string, body?: unknown) => request<T>('PATCH', path, body ?? {}),
  put: <T>(path: string, body?: unknown) => request<T>('PUT', path, body ?? {}),
  del: <T>(path: string) => request<T>('DELETE', path),

  async login(email: string, password: string): Promise<{ token: string; user: SessionUser }> {
    const data = await request<any>('POST', '/api/auth/login', { email, password });
    storeSession(data.token, data.user);
    return data;
  },

  async me(): Promise<SessionUser> {
    const user = await request<SessionUser>('GET', '/api/user');
    localStorage.setItem(USER_KEY, JSON.stringify(user));
    return user;
  },

  /** Multipart upload used for product images / store logos. */
  async upload(path: string, form: FormData): Promise<any> {
    const token = getToken();
    const res = await fetch(path, {
      method: 'POST',
      headers: token ? { Authorization: `Bearer ${token}` } : {},
      body: form,
    });
    const data = await res.json().catch(() => null);
    if (!res.ok) throw new ApiError(data?.error || `Upload failed (${res.status})`, res.status);
    return data;
  },
};

export const money = (v: number | undefined | null) =>
  `$${(v ?? 0).toLocaleString(undefined, { minimumFractionDigits: 2, maximumFractionDigits: 2 })}`;

export const shortId = (id: string) => `#${id.length > 8 ? id.slice(-8) : id}`;

export const fmtDate = (iso?: string | null) => {
  if (!iso) return '—';
  const d = new Date(iso);
  return Number.isNaN(d.getTime()) ? '—' : d.toLocaleDateString();
};
