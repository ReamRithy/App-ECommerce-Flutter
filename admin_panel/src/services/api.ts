import type {
  AdminUser,
  AuditLogEntry,
  AuthSession,
  Category,
  Dish,
  Order,
  OrderStatus,
  PromoCode,
  UserRole,
} from '../types';

export const API_BASE_URL =
  (import.meta.env.VITE_API_URL || '/api').replace(/\/+$/, '');

let inMemoryCsrfToken = '';
let unauthorizedHandler: (() => void) | null = null;

export function setUnauthorizedHandler(fn: (() => void) | null) {
  unauthorizedHandler = fn;
}

function readCsrfCookie(): string {
  if (inMemoryCsrfToken) return inMemoryCsrfToken;
  try {
    const match = document.cookie
      .split(';')
      .map((s) => s.trim())
      .find((s) => s.startsWith('phum_yeung_admin_csrf='));
    return match ? decodeURIComponent(match.split('=')[1] || '') : '';
  } catch {
    return '';
  }
}

async function apiRequest<T>(
  path: string,
  options: RequestInit = {},
  { auth = true }: { auth?: boolean } = {},
): Promise<T> {
  const method = (options.method || 'GET').toUpperCase();
  const headers = new Headers(options.headers || {});
  if (!headers.has('Content-Type') && options.body) {
    headers.set('Content-Type', 'application/json');
  }

  if (auth && !['GET', 'HEAD', 'OPTIONS'].includes(method)) {
    const csrf = readCsrfCookie();
    if (csrf) {
      headers.set('X-CSRF-Token', csrf);
    }
  }

  let res: Response;
  try {
    res = await fetch(`${API_BASE_URL}${path}`, {
      ...options,
      headers,
      credentials: 'include',
    });
  } catch {
    throw new Error('Cannot connect to the server. Please check your connection and try again.');
  }

  const payload = await res.json().catch(() => ({}));
  if (!res.ok) {
    if (res.status === 401 && auth && path !== '/admin/auth/me') {
      unauthorizedHandler?.();
    }
    const msg =
      (payload as { message?: string })?.message ||
      `Request failed (${res.status})`;
    throw new Error(msg);
  }
  return payload as T;
}

export async function checkBackendHealth(): Promise<{
  online: boolean;
  db: string;
  endpoint: string;
}> {
  try {
    const data = await apiRequest<{ ok: boolean; db?: string }>(
      '/health',
      {},
      { auth: false },
    );
    return {
      online: Boolean(data.ok),
      db: data.db || 'firestore',
      endpoint: API_BASE_URL,
    };
  } catch {
    return {
      online: false,
      db: 'offline',
      endpoint: API_BASE_URL,
    };
  }
}

// ============================================================================
// REAL ADMIN AUTH (HttpOnly Cookie + CSRF)
// ============================================================================

export async function loginAdmin(input: {
  email: string;
  password: string;
  rememberMe: boolean;
}): Promise<AuthSession> {
  const res = await apiRequest<{ data: AuthSession }>(
    '/admin/auth/login',
    {
      method: 'POST',
      body: JSON.stringify(input),
    },
    { auth: false },
  );
  if (res.data?.csrfToken) {
    inMemoryCsrfToken = res.data.csrfToken;
  }
  return res.data;
}

export async function logoutAdmin(): Promise<void> {
  try {
    await apiRequest('/admin/auth/logout', { method: 'POST' });
  } finally {
    inMemoryCsrfToken = '';
  }
}

export async function fetchAdminMe(): Promise<AdminUser> {
  const res = await apiRequest<{ data: AdminUser }>('/admin/auth/me');
  return res.data;
}

export async function fetchAdminSession(): Promise<{
  authenticated: boolean;
  user: AdminUser | null;
}> {
  const res = await apiRequest<{
    data: { authenticated: boolean; user: AdminUser | null };
  }>('/admin/auth/session', {}, { auth: false });
  return res.data;
}

// ============================================================================
// REAL ANALYTICS
// ============================================================================

export interface AnalyticsData {
  totalRevenue: number;
  totalOrderValue: number;
  totalOrders: number;
  activeOrdersCount: number;
  dishesCount: number;
  categoriesCount: number;
  khqrShare: number;
  series7d: Array<{ label: string; revenue: number; orders: number }>;
  series30d: Array<{ label: string; revenue: number; orders: number }>;
  categoryMix: Array<{
    id: string;
    name_km: string;
    name_en: string;
    products_count: number;
  }>;
}

export async function fetchAnalytics(): Promise<AnalyticsData> {
  const res = await apiRequest<{ data: AnalyticsData }>('/admin/analytics');
  return res.data;
}

// ============================================================================
// REAL ORDERS
// ============================================================================

export async function fetchAdminOrders(): Promise<Order[]> {
  const res = await apiRequest<{ data: Order[] }>('/admin/orders');
  return res.data;
}

export async function patchOrderStatus(
  id: string,
  status: OrderStatus,
): Promise<Order> {
  const res = await apiRequest<{ data: Order }>(`/admin/orders/${id}/status`, {
    method: 'PATCH',
    body: JSON.stringify({ status }),
  });
  return res.data;
}

export async function patchOrderPayment(
  id: string,
  isPaid: boolean,
): Promise<Order> {
  const res = await apiRequest<{ data: Order }>(`/admin/orders/${id}/payment`, {
    method: 'PATCH',
    body: JSON.stringify({ isPaid }),
  });
  return res.data;
}

// ============================================================================
// REAL CATALOG (DISHES & CATEGORIES)
// ============================================================================

export async function fetchCategories(): Promise<Category[]> {
  const res = await apiRequest<{ data: Category[] }>(
    '/categories',
    {},
    { auth: false },
  );
  return res.data;
}

export async function createCategory(payload: {
  name_km: string;
  name_en: string;
}): Promise<Category> {
  const res = await apiRequest<{ data: Category }>('/admin/categories', {
    method: 'POST',
    body: JSON.stringify(payload),
  });
  return res.data;
}

export async function deleteCategory(id: string): Promise<void> {
  await apiRequest(`/admin/categories/${id}`, { method: 'DELETE' });
}

export async function fetchDishes(): Promise<Dish[]> {
  const res = await apiRequest<{ data: Dish[] }>(
    '/dishes?limit=100',
    {},
    { auth: false },
  );
  return res.data;
}

export function resolveDishImageUrl(image: string): string {
  return new URL(image, new URL(`${API_BASE_URL}/`, window.location.origin)).href;
}

export async function uploadDishImage(file: File): Promise<string> {
  const res = await apiRequest<{ data: { url: string } }>('/admin/dish-images', {
    method: 'POST',
    headers: { 'Content-Type': file.type },
    body: file,
  });
  return res.data.url;
}

export async function createDish(payload: {
  name_km: string;
  name_en: string;
  desc_km?: string;
  desc_en?: string;
  price: number;
  category_id: string;
  images: string[];
  featured: boolean;
}): Promise<Dish> {
  const res = await apiRequest<{ data: Dish }>('/admin/dishes', {
    method: 'POST',
    body: JSON.stringify(payload),
  });
  return res.data;
}

export async function updateDish(
  id: string,
  payload: Partial<Dish>,
): Promise<Dish> {
  const res = await apiRequest<{ data: Dish }>(`/admin/dishes/${id}`, {
    method: 'PUT',
    body: JSON.stringify(payload),
  });
  return res.data;
}

export async function deleteDish(id: string): Promise<void> {
  await apiRequest(`/admin/dishes/${id}`, { method: 'DELETE' });
}

// ============================================================================
// REAL PROMOS
// ============================================================================

export async function fetchAdminPromos(): Promise<PromoCode[]> {
  const res = await apiRequest<{ data: PromoCode[] }>('/admin/promos');
  return res.data;
}

export async function createAdminPromo(payload: {
  code: string;
  discount_type: 'percent' | 'fixed';
  rate: number;
  minSubtotal: number;
  description?: string;
}): Promise<PromoCode> {
  const res = await apiRequest<{ data: PromoCode }>('/admin/promos', {
    method: 'POST',
    body: JSON.stringify({
      ...payload,
      discount_type: payload.discount_type === 'fixed' ? 'fixed' : 'percentage',
    }),
  });
  return res.data;
}

export async function toggleAdminPromo(
  code: string,
  active: boolean,
): Promise<void> {
  await apiRequest(`/admin/promos/${code}`, {
    method: 'PATCH',
    body: JSON.stringify({ active }),
  });
}

// ============================================================================
// REAL TEAM & RBAC USERS
// ============================================================================

export async function fetchAdminUsers(): Promise<AdminUser[]> {
  const res = await apiRequest<{ data: AdminUser[] }>('/admin/users');
  return res.data;
}

export async function createAdminUser(payload: {
  name: string;
  email: string;
  role: UserRole;
  password: string;
}): Promise<AdminUser> {
  const res = await apiRequest<{ data: AdminUser }>('/admin/users', {
    method: 'POST',
    body: JSON.stringify(payload),
  });
  return res.data;
}

export async function updateAdminUserRole(
  id: string,
  role: UserRole,
): Promise<AdminUser> {
  const res = await apiRequest<{ data: AdminUser }>(`/admin/users/${id}/role`, {
    method: 'PATCH',
    body: JSON.stringify({ role }),
  });
  return res.data;
}

// ============================================================================
// REAL SETTINGS & AUDIT LOGS
// ============================================================================

export interface StoreSettings {
  storeName: string;
  exchangeRateKhr: number;
  khqrAccount: string;
  merchantName: string;
}

export async function fetchAdminSettings(): Promise<StoreSettings> {
  const res = await apiRequest<{ data: StoreSettings }>('/admin/settings');
  return res.data;
}

export async function updateAdminSettings(
  payload: StoreSettings,
): Promise<StoreSettings> {
  const res = await apiRequest<{ data: StoreSettings }>('/admin/settings', {
    method: 'PUT',
    body: JSON.stringify(payload),
  });
  return res.data;
}

export async function fetchAuditLogs(): Promise<AuditLogEntry[]> {
  const res = await apiRequest<{ data: AuditLogEntry[] }>('/admin/audit-logs');
  return res.data;
}
