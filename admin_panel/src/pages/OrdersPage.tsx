import { useMemo, useState } from 'react';
import { CheckCircle2, Eye, MapPin, Phone, RefreshCw, Search, X } from 'lucide-react';
import { OrderStatusSelect } from '../components/ui/OrderStatusControl';
import { EmptyState, ErrorState, TableSkeleton } from '../components/ui/StateViews';
import { useAuth } from '../context/AuthContext';
import { ORDER_STATUS_OPTIONS, useOrders } from '../context/OrderContext';
import { useToast } from '../context/ToastContext';
import { formatKHR, formatUSD } from '../data/mockData';
import type { OrderStatus } from '../types';
import { OrderStatusBadge } from './DashboardPage';

const STATUS_FILTERS: Array<{ value: 'all' | OrderStatus; label: string }> = [
  { value: 'all', label: 'All Orders' },
  ...ORDER_STATUS_OPTIONS,
];

export function OrdersPage() {
  const { hasRole } = useAuth();
  const {
    orders,
    loading,
    error,
    refreshOrders,
    updateOrderStatus,
    markOrderPaid,
  } = useOrders();
  const [statusFilter, setStatusFilter] = useState<'all' | OrderStatus>('all');
  const [search, setSearch] = useState('');
  const [selectedOrderId, setSelectedOrderId] = useState<string | null>(null);
  const { pushToast } = useToast();

  const selectedOrder = useMemo(
    () => orders.find((o) => o.id === selectedOrderId) ?? null,
    [orders, selectedOrderId],
  );

  const filtered = useMemo(() => {
    const q = search.trim().toLowerCase();
    return orders.filter((o) => {
      if (statusFilter !== 'all' && o.status !== statusFilter) return false;
      if (!q) return true;
      return (
        o.id.toLowerCase().includes(q) ||
        o.customerName.toLowerCase().includes(q) ||
        o.customerPhone.toLowerCase().includes(q)
      );
    });
  }, [orders, statusFilter, search]);

  const handleStatusChange = async (orderId: string, nextStatus: OrderStatus) => {
    try {
      await updateOrderStatus(orderId, nextStatus);
      pushToast({
        variant: nextStatus === 'cancelled' ? 'info' : 'success',
        title: `Order ${orderId} updated`,
        description: `Saved to Firestore as "${nextStatus}".`,
      });
    } catch (err) {
      pushToast({
        variant: 'error',
        title: 'Status update failed',
        description: err instanceof Error ? err.message : 'Unable to update order',
      });
    }
  };

  const handleMarkPaid = async (orderId: string) => {
    try {
      await markOrderPaid(orderId);
      pushToast({
        variant: 'success',
        title: 'Payment confirmed',
        description: `Order ${orderId} marked as Paid in Firestore.`,
      });
    } catch (err) {
      pushToast({
        variant: 'error',
        title: 'Update failed',
        description: err instanceof Error ? err.message : 'Unable to confirm payment',
      });
    }
  };

  return (
    <div style={{ display: 'grid', gap: 20 }}>
      <div
        style={{
          display: 'flex',
          flexWrap: 'wrap',
          justifyContent: 'space-between',
          alignItems: 'center',
          gap: 12,
        }}
      >
        <div>
          <h1 className="page-title">Orders &amp; Kitchen Queue</h1>
          <p className="page-subtitle">
            Live Firestore orders — update status (Pending, Preparing, Delivering, Completed, Cancelled)
          </p>
        </div>

        <button
          type="button"
          className="btn btn-secondary btn-sm"
          onClick={() => void refreshOrders()}
          disabled={loading}
        >
          <RefreshCw size={14} />
          Sync Orders
        </button>
      </div>

      {/* Filter Bar */}
      <div
        className="card"
        style={{
          padding: 14,
          display: 'flex',
          flexWrap: 'wrap',
          alignItems: 'center',
          justifyContent: 'space-between',
          gap: 12,
        }}
      >
        <div style={{ display: 'flex', flexWrap: 'wrap', gap: 6 }}>
          {STATUS_FILTERS.map((f) => {
            const active = statusFilter === f.value;
            const count =
              f.value === 'all'
                ? orders.length
                : orders.filter((o) => o.status === f.value).length;
            return (
              <button
                key={f.value}
                type="button"
                onClick={() => setStatusFilter(f.value)}
                className={`btn btn-sm ${active ? 'btn-primary' : 'btn-secondary'}`}
                style={{ borderRadius: 9999 }}
              >
                {f.label}
                <span className="tabular-nums" style={{ opacity: 0.78 }}>
                  ({count})
                </span>
              </button>
            );
          })}
        </div>

        <div style={{ position: 'relative', minWidth: 250, flex: '0 1 300px' }}>
          <Search
            size={16}
            style={{
              position: 'absolute',
              left: 12,
              top: '50%',
              transform: 'translateY(-50%)',
              color: 'var(--text-muted)',
            }}
          />
          <input
            type="text"
            className="input"
            style={{ paddingLeft: 36, minHeight: 38 }}
            placeholder="Search order ID, customer, phone..."
            value={search}
            onChange={(e) => setSearch(e.target.value)}
          />
        </div>
      </div>

      {loading && orders.length === 0 ? (
        <TableSkeleton rows={5} />
      ) : error ? (
        <ErrorState message={error} onRetry={() => void refreshOrders()} />
      ) : filtered.length === 0 ? (
        <EmptyState
          title="No orders found"
          description={
            orders.length === 0
              ? 'No orders have been created in Firestore yet.'
              : 'Try clearing your search text or switching the status filter chip.'
          }
          action={
            orders.length > 0 ? (
              <button
                type="button"
                className="btn btn-secondary"
                onClick={() => {
                  setSearch('');
                  setStatusFilter('all');
                }}
              >
                Reset filters
              </button>
            ) : undefined
          }
        />
      ) : (
        <div className="table-wrapper">
          <table className="data-table">
            <thead>
              <tr>
                <th>Order</th>
                <th>Customer</th>
                <th>Items</th>
                <th>Payment</th>
                <th>Total</th>
                <th>Status</th>
                <th style={{ textAlign: 'right' }}>Actions</th>
              </tr>
            </thead>
            <tbody>
              {filtered.map((order) => (
                <tr key={order.id}>
                  <td>
                    <div className="tabular-nums" style={{ fontWeight: 700 }}>
                      {order.id}
                    </div>
                    <div style={{ fontSize: '0.78rem', color: 'var(--text-muted)' }}>
                      {order.orderType === 'pickup' ? 'Store Pickup' : 'Delivery'}
                    </div>
                  </td>
                  <td>
                    <div style={{ fontWeight: 500 }}>{order.customerName}</div>
                    <div style={{ fontSize: '0.78rem', color: 'var(--text-muted)' }}>
                      {order.customerPhone || '—'}
                    </div>
                  </td>
                  <td className="tabular-nums">
                    {order.items.reduce((s, i) => s + i.quantity, 0)} items
                  </td>
                  <td>
                    <span className={`badge ${order.isPaid ? 'badge-success' : 'badge-warning'}`}>
                      {order.paymentMethod === 'cash' ? 'Cash' : 'KHQR'} &bull;{' '}
                      {order.isPaid ? 'Paid' : 'Pending'}
                    </span>
                  </td>
                  <td className="tabular-nums">
                    <div style={{ fontWeight: 600 }}>{formatUSD(order.total)}</div>
                    <div style={{ fontSize: '0.76rem', color: 'var(--text-muted)' }}>
                      {formatKHR(order.total)}
                    </div>
                  </td>
                  <td>
                    <OrderStatusSelect
                      orderId={order.id}
                      value={order.status}
                      onChange={(next) => void handleStatusChange(order.id, next)}
                    />
                  </td>
                  <td style={{ textAlign: 'right' }}>
                    <button
                      type="button"
                      className="btn btn-secondary btn-sm"
                      onClick={() => setSelectedOrderId(order.id)}
                    >
                      <Eye size={14} />
                      Details
                    </button>
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      )}

      {/* Slide-Over Detail Drawer */}
      {selectedOrder && (
        <div
          className="drawer-backdrop"
          role="dialog"
          aria-modal="true"
          aria-label={`Order ${selectedOrder.id} details`}
          onClick={(e) => {
            if (e.target === e.currentTarget) setSelectedOrderId(null);
          }}
        >
          <div className="drawer-panel" style={{ display: 'flex', flexDirection: 'column', gap: 20 }}>
            <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center' }}>
              <div>
                <span className="meta-label">Order Detail</span>
                <h2 className="section-heading tabular-nums" style={{ fontSize: '1.25rem', marginTop: 2 }}>
                  {selectedOrder.id}
                </h2>
              </div>
              <button
                type="button"
                className="btn btn-ghost btn-icon"
                aria-label="Close order drawer"
                onClick={() => setSelectedOrderId(null)}
              >
                <X size={18} />
              </button>
            </div>

            <div style={{ display: 'flex', gap: 8, alignItems: 'center', flexWrap: 'wrap' }}>
              <OrderStatusBadge status={selectedOrder.status} />
              <span className={`badge ${selectedOrder.isPaid ? 'badge-success' : 'badge-warning'}`}>
                {selectedOrder.paymentMethod === 'cash' ? 'Cash' : 'Bakong KHQR'} &bull;{' '}
                {selectedOrder.isPaid ? 'Paid' : 'Unpaid'}
              </span>
            </div>

            <div className="card" style={{ padding: 14, display: 'grid', gap: 10 }}>
              <div className="meta-label">Change Order Status</div>
              <div style={{ display: 'flex', flexWrap: 'wrap', gap: 6 }}>
                {ORDER_STATUS_OPTIONS.map((opt) => {
                  const active = selectedOrder.status === opt.value;
                  return (
                    <button
                      key={opt.value}
                      type="button"
                      className={`btn btn-sm ${
                        active
                          ? 'btn-primary'
                          : opt.value === 'cancelled'
                            ? 'btn-danger'
                            : 'btn-secondary'
                      }`}
                      style={{ borderRadius: 9999 }}
                      disabled={active}
                      onClick={() => void handleStatusChange(selectedOrder.id, opt.value)}
                    >
                      {opt.label}
                    </button>
                  );
                })}
              </div>
            </div>

            <div className="card" style={{ padding: 14, display: 'grid', gap: 8 }}>
              <div style={{ fontWeight: 600 }}>{selectedOrder.customerName}</div>
              <div style={{ display: 'flex', alignItems: 'center', gap: 8, fontSize: '0.86rem', color: 'var(--text-secondary)' }}>
                <Phone size={14} /> {selectedOrder.customerPhone || '—'}
              </div>
              <div style={{ display: 'flex', alignItems: 'flex-start', gap: 8, fontSize: '0.86rem', color: 'var(--text-secondary)' }}>
                <MapPin size={14} style={{ marginTop: 3, flexShrink: 0 }} /> {selectedOrder.address || '—'}
              </div>
            </div>

            <div>
              <div className="meta-label" style={{ marginBottom: 8 }}>
                Ordered Dishes
              </div>
              <div className="card" style={{ padding: 0, overflow: 'hidden' }}>
                {selectedOrder.items.map((item, idx) => (
                  <div
                    key={`${item.dishId}-${idx}`}
                    style={{
                      padding: '12px 14px',
                      display: 'flex',
                      justifyContent: 'space-between',
                      alignItems: 'center',
                      borderBottom:
                        idx < selectedOrder.items.length - 1
                          ? '1px solid var(--border-subtle)'
                          : 'none',
                    }}
                  >
                    <div>
                      <div style={{ fontWeight: 600, fontSize: '0.9rem' }}>
                        {item.quantity}x {item.name_km}
                      </div>
                      <div style={{ fontSize: '0.8rem', color: 'var(--text-muted)' }}>
                        {item.name_en}
                      </div>
                    </div>
                    <div className="tabular-nums" style={{ fontWeight: 600 }}>
                      {formatUSD(item.price * item.quantity)}
                    </div>
                  </div>
                ))}
              </div>
            </div>

            <div className="card" style={{ padding: 14, display: 'grid', gap: 8 }}>
              <div style={{ display: 'flex', justifyContent: 'space-between', fontSize: '0.88rem' }}>
                <span style={{ color: 'var(--text-secondary)' }}>Subtotal</span>
                <span className="tabular-nums">{formatUSD(selectedOrder.subtotal)}</span>
              </div>
              {selectedOrder.discount > 0 && (
                <div style={{ display: 'flex', justifyContent: 'space-between', fontSize: '0.88rem', color: 'var(--status-success)' }}>
                  <span>Promo ({selectedOrder.promoCode})</span>
                  <span className="tabular-nums">-{formatUSD(selectedOrder.discount)}</span>
                </div>
              )}
              <div style={{ display: 'flex', justifyContent: 'space-between', fontSize: '0.88rem' }}>
                <span style={{ color: 'var(--text-secondary)' }}>Delivery Fee</span>
                <span className="tabular-nums">{formatUSD(selectedOrder.deliveryFee)}</span>
              </div>
              <div
                style={{
                  borderTop: '1px solid var(--border-subtle)',
                  paddingTop: 8,
                  display: 'flex',
                  justifyContent: 'space-between',
                  alignItems: 'baseline',
                }}
              >
                <span style={{ fontWeight: 700 }}>Grand Total</span>
                <div style={{ textAlign: 'right' }}>
                  <div className="tabular-nums" style={{ fontWeight: 700, fontSize: '1.1rem' }}>
                    {formatUSD(selectedOrder.total)}
                  </div>
                  <div className="tabular-nums" style={{ fontSize: '0.82rem', color: 'var(--text-muted)' }}>
                    {formatKHR(selectedOrder.total)}
                  </div>
                </div>
              </div>
            </div>

            {hasRole(['super_admin', 'manager']) &&
              !selectedOrder.isPaid &&
              selectedOrder.status !== 'cancelled' && (
                <button
                  type="button"
                  className="btn btn-primary"
                  onClick={() => void handleMarkPaid(selectedOrder.id)}
                >
                  <CheckCircle2 size={16} />
                  Confirm Payment Received
                </button>
              )}
          </div>
        </div>
      )}
    </div>
  );
}
