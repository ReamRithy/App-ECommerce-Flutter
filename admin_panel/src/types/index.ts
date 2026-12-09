export type UserRole = 'super_admin' | 'manager' | 'staff';

export interface AdminUser {
  id: string;
  name: string;
  email: string;
  role: UserRole;
  avatar?: string;
  phone?: string;
  lastActiveAt: string;
  status: 'active' | 'invited' | 'suspended';
}

export interface AuthSession {
  expiresAt: number;
  csrfToken?: string;
  user: AdminUser;
}

export interface AuditLogEntry {
  id: string;
  actorId: string;
  actorEmail: string;
  actorRole: string;
  action: string;
  targetId: string;
  details?: Record<string, unknown>;
  ip: string;
  createdAt: string;
}

export interface Category {
  id: string;
  name_km: string;
  name_en: string;
  icon: string;
  products_count: number;
  sortOrder: number;
}

export interface Dish {
  id: string;
  name_km: string;
  name_en: string;
  desc_km: string;
  desc_en: string;
  price: number;
  stock: number;
  images: string[];
  category_id: string;
  featured: boolean;
  rating: number;
  review_count: number;
}

export type OrderStatus =
  | 'pending'
  | 'preparing'
  | 'delivering'
  | 'completed'
  | 'cancelled';

export interface OrderItem {
  dishId: string;
  name_km: string;
  name_en: string;
  price: number;
  quantity: number;
}

export interface Order {
  id: string;
  customerName: string;
  customerPhone: string;
  orderType: 'delivery' | 'pickup';
  address: string;
  items: OrderItem[];
  subtotal: number;
  discount: number;
  deliveryFee: number;
  total: number;
  promoCode?: string | null;
  paymentMethod: 'bakong_khqr' | 'cash';
  isPaid: boolean;
  status: OrderStatus;
  createdAt: string;
}

export interface PromoCode {
  code: string;
  discount_type: 'percent' | 'fixed';
  rate: number;
  minSubtotal: number;
  active: boolean;
  usageCount: number;
  description: string;
}
