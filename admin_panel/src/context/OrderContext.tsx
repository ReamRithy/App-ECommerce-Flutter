import {
  createContext,
  useCallback,
  useContext,
  useEffect,
  useState,
  type ReactNode,
} from 'react';
import {
  fetchAdminOrders,
  patchOrderPayment,
  patchOrderStatus,
} from '../services/api';
import type { Order, OrderStatus } from '../types';
import { useAuth } from './AuthContext';

export const ORDER_STATUS_OPTIONS: Array<{ value: OrderStatus; label: string }> = [
  { value: 'pending', label: 'Pending' },
  { value: 'preparing', label: 'Preparing' },
  { value: 'delivering', label: 'Delivering' },
  { value: 'completed', label: 'Completed' },
  { value: 'cancelled', label: 'Cancelled' },
];

interface OrderContextValue {
  orders: Order[];
  loading: boolean;
  error: string;
  refreshOrders: () => Promise<void>;
  updateOrderStatus: (orderId: string, nextStatus: OrderStatus) => Promise<void>;
  markOrderPaid: (orderId: string) => Promise<void>;
}

const OrderContext = createContext<OrderContextValue | null>(null);

export function OrderProvider({ children }: { children: ReactNode }) {
  const { isAuthenticated } = useAuth();
  const [orders, setOrders] = useState<Order[]>([]);
  const [loading, setLoading] = useState(false);
  const [error, setError] = useState('');

  const refreshOrders = useCallback(async () => {
    if (!isAuthenticated) {
      setOrders([]);
      return;
    }
    setLoading(true);
    setError('');
    try {
      const data = await fetchAdminOrders();
      setOrders(data);
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Failed to load orders');
    } finally {
      setLoading(false);
    }
  }, [isAuthenticated]);

  useEffect(() => {
    void refreshOrders();
  }, [refreshOrders]);

  const updateOrderStatus = useCallback(
    async (orderId: string, nextStatus: OrderStatus) => {
      const updated = await patchOrderStatus(orderId, nextStatus);
      setOrders((prev) => prev.map((o) => (o.id === orderId ? updated : o)));
    },
    [],
  );

  const markOrderPaid = useCallback(async (orderId: string) => {
    const updated = await patchOrderPayment(orderId, true);
    setOrders((prev) => prev.map((o) => (o.id === orderId ? updated : o)));
  }, []);

  return (
    <OrderContext.Provider
      value={{
        orders,
        loading,
        error,
        refreshOrders,
        updateOrderStatus,
        markOrderPaid,
      }}
    >
      {children}
    </OrderContext.Provider>
  );
}

export function useOrders() {
  const ctx = useContext(OrderContext);
  if (!ctx) throw new Error('useOrders must be used inside OrderProvider');
  return ctx;
}
