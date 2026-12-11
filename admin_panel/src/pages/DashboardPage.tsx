import { useCallback, useEffect, useState } from 'react';
import { Link } from 'react-router-dom';
import {
  ArrowUpRight,
  CheckCircle2,
  Database,
  DollarSign,
  QrCode,
  RefreshCw,
  ShoppingBag,
  UtensilsCrossed,
} from 'lucide-react';
import { OrderStatusSelect } from '../components/ui/OrderStatusControl';
import { EmptyState, ErrorState, TableSkeleton } from '../components/ui/StateViews';
import { useOrders } from '../context/OrderContext';
import { useToast } from '../context/ToastContext';
import { formatKHR, formatUSD } from '../data/mockData';
import {
  checkBackendHealth,
  fetchAnalytics,
  type AnalyticsData,
} from '../services/api';
import type { OrderStatus } from '../types';

export function DashboardPage() {
  const { orders, loading: ordersLoading, refreshOrders, updateOrderStatus } =
    useOrders();
  const { pushToast } = useToast();
  const [range, setRange] = useState<'7d' | '30d'>('7d');
  const [hoveredIdx, setHoveredIdx] = useState<number | null>(null);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState('');
  const [analytics, setAnalytics] = useState<AnalyticsData | null>(null);
  const [apiInfo, setApiInfo] = useState<{ online: boolean; db: string }>({
    online: false,
    db: 'checking...',
  });

  const loadOverview = useCallback(async () => {
    setLoading(true);
    setError('');
    try {
      const [health, stats] = await Promise.all([
        checkBackendHealth(),
        fetchAnalytics(),
        refreshOrders(),
      ]);
      setApiInfo({ online: health.online, db: health.db });
      setAnalytics(stats);
    } catch (err) {
      setError(
        err instanceof Error ? err.message : 'Unable to fetch Firestore analytics',
      );
    } finally {
      setLoading(false);
    }
  }, [refreshOrders]);

  useEffect(() => {
    void loadOverview();
  }, [loadOverview]);

  const series =
    range === '7d'
      ? analytics?.series7d || []
      : analytics?.series30d || [];
  const maxRevenue = Math.max(1, ...series.map((s) => s.revenue));

  const handleStatusChange = async (orderId: string, nextStatus: OrderStatus) => {
    try {
      await updateOrderStatus(orderId, nextStatus);
      // Refresh the queue and received revenue after order status changes.
      const freshStats = await fetchAnalytics();
      setAnalytics(freshStats);
      pushToast({
        variant: nextStatus === 'cancelled' ? 'info' : 'success',
        title: `Order ${orderId} updated`,
        description: `Saved to Firestore as "${nextStatus}".`,
      });
    } catch (err) {
      pushToast({
        variant: 'error',
        title: 'Update failed',
        description: err instanceof Error ? err.message : 'Could not update status',
      });
    }
  };

  if (error && !analytics) {
    return <ErrorState message={error} onRetry={() => void loadOverview()} />;
  }

  const totalRevenue = analytics?.totalRevenue ?? 0;
  const totalOrders = analytics?.totalOrders ?? 0;
  const activeOrdersCount = analytics?.activeOrdersCount ?? 0;
  const dishesCount = analytics?.dishesCount ?? 0;
  const categoriesCount = analytics?.categoriesCount ?? 0;
  const khqrShare = analytics?.khqrShare ?? 0;

  return (
    <div style={{ display: 'grid', gap: 24 }}>
      {/* Page Header */}
      <div
        style={{
          display: 'flex',
          flexWrap: 'wrap',
          alignItems: 'center',
          justifyContent: 'space-between',
          gap: 16,
        }}
      >
        <div>
          <h1 className="page-title">Executive Overview</h1>
          <p className="page-subtitle">
            ភោជនីយដ្ឋាន ភូមិយើង &bull; Real-time Cloud Firestore analytics &amp; Bakong KHQR
          </p>
        </div>

        <div style={{ display: 'flex', alignItems: 'center', gap: 10 }}>
          <span
            className={`badge ${apiInfo.online ? 'badge-success' : 'badge-error'}`}
          >
            <Database size={13} />
            {apiInfo.online ? `Firestore Live (${apiInfo.db})` : 'Backend Offline'}
          </span>
          <button
            type="button"
            className="btn btn-secondary btn-sm"
            onClick={() => void loadOverview()}
            disabled={loading}
          >
            <RefreshCw size={14} />
            Refresh
          </button>
        </div>
      </div>

      {/* Bento Row 1: 4 Real KPI Cards */}
      <section className="bento-grid" aria-label="Key metrics">
        <div className="card card-interactive col-span-3">
          <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center' }}>
            <span className="meta-label">Total Revenue</span>
            <span
              style={{
                width: 34,
                height: 34,
                borderRadius: 10,
                background: 'var(--accent-primary-subtle)',
                color: 'var(--accent-primary)',
                display: 'grid',
                placeItems: 'center',
              }}
            >
              <DollarSign size={17} />
            </span>
          </div>
          <div className="tabular-nums" style={{ fontSize: '1.65rem', fontWeight: 700, marginTop: 10 }}>
            {loading ? '—' : formatUSD(totalRevenue)}
          </div>
          <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginTop: 6 }}>
            <span className="tabular-nums" style={{ fontSize: '0.82rem', color: 'var(--text-secondary)' }}>
              {loading ? 'Loading...' : formatKHR(totalRevenue)}
            </span>
            <span className="badge badge-neutral">Paid · excl. cancelled</span>
          </div>
          <div style={{ marginTop: 8, fontSize: '0.76rem', color: 'var(--text-muted)' }}>
            Order value (excl. cancelled): {loading ? 'Loading...' : formatUSD(analytics?.totalOrderValue ?? 0)}
          </div>
        </div>

        <div className="card card-interactive col-span-3">
          <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center' }}>
            <span className="meta-label">Total Orders</span>
            <span
              style={{
                width: 34,
                height: 34,
                borderRadius: 10,
                background: 'var(--status-info-bg)',
                color: 'var(--status-info)',
                display: 'grid',
                placeItems: 'center',
              }}
            >
              <ShoppingBag size={17} />
            </span>
          </div>
          <div className="tabular-nums" style={{ fontSize: '1.65rem', fontWeight: 700, marginTop: 10 }}>
            {loading ? '—' : totalOrders}
          </div>
          <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginTop: 6 }}>
            <span style={{ fontSize: '0.82rem', color: 'var(--text-secondary)' }}>
              {activeOrdersCount} active in kitchen
            </span>
            <span className="badge badge-info">Firestore</span>
          </div>
        </div>

        <div className="card card-interactive col-span-3">
          <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center' }}>
            <span className="meta-label">Menu Catalog</span>
            <span
              style={{
                width: 34,
                height: 34,
                borderRadius: 10,
                background: 'var(--status-warning-bg)',
                color: 'var(--status-warning)',
                display: 'grid',
                placeItems: 'center',
              }}
            >
              <UtensilsCrossed size={17} />
            </span>
          </div>
          <div className="tabular-nums" style={{ fontSize: '1.65rem', fontWeight: 700, marginTop: 10 }}>
            {loading ? '—' : dishesCount}
          </div>
          <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginTop: 6 }}>
            <span style={{ fontSize: '0.82rem', color: 'var(--text-secondary)' }}>
              Across {categoriesCount} categories
            </span>
            <span className="badge badge-neutral">Live</span>
          </div>
        </div>

        <div className="card card-interactive col-span-3">
          <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center' }}>
            <span className="meta-label">Bakong KHQR</span>
            <span
              style={{
                width: 34,
                height: 34,
                borderRadius: 10,
                background: 'var(--status-success-bg)',
                color: 'var(--status-success)',
                display: 'grid',
                placeItems: 'center',
              }}
            >
              <QrCode size={17} />
            </span>
          </div>
          <div className="tabular-nums" style={{ fontSize: '1.65rem', fontWeight: 700, marginTop: 10 }}>
            {loading ? '—' : `${khqrShare}%`}
          </div>
          <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginTop: 6 }}>
            <span style={{ fontSize: '0.82rem', color: 'var(--text-secondary)' }}>
              Digital checkout share
            </span>
            <span className="badge badge-success">
              <CheckCircle2 size={12} /> Live Rate
            </span>
          </div>
        </div>
      </section>

      {/* Bento Row 2: Real Revenue Chart + Category Mix */}
      <section className="bento-grid">
        <div className="card col-span-8" style={{ display: 'flex', flexDirection: 'column', gap: 18 }}>
          <div style={{ display: 'flex', flexWrap: 'wrap', justifyContent: 'space-between', alignItems: 'center', gap: 12 }}>
            <div>
              <h2 className="section-heading">Revenue Trend (USD)</h2>
              <p style={{ margin: '2px 0 0', fontSize: '0.84rem', color: 'var(--text-secondary)' }}>
                Aggregated directly from Firestore orders ({range === '7d' ? 'Last 7 days' : 'Last 4 weeks'})
              </p>
            </div>
            <div
              style={{
                display: 'inline-flex',
                padding: 4,
                borderRadius: 10,
                background: 'var(--bg-surface-subtle)',
                gap: 4,
              }}
            >
              {(['7d', '30d'] as const).map((r) => (
                <button
                  key={r}
                  type="button"
                  onClick={() => setRange(r)}
                  className="btn btn-sm"
                  style={{
                    height: 30,
                    background: range === r ? 'var(--bg-surface)' : 'transparent',
                    color: range === r ? 'var(--text-primary)' : 'var(--text-secondary)',
                    boxShadow: range === r ? 'var(--shadow-sm)' : 'none',
                  }}
                >
                  {r === '7d' ? '7 Days' : '30 Days'}
                </button>
              ))}
            </div>
          </div>

          <div
            style={{
              height: 220,
              display: 'grid',
              gridTemplateColumns: `repeat(${Math.max(1, series.length)}, minmax(0, 1fr))`,
              alignItems: 'end',
              gap: 14,
              padding: '20px 8px 4px',
              borderTop: '1px dashed var(--border-subtle)',
              position: 'relative',
            }}
          >
            {series.map((point, idx) => {
              const heightPct =
                point.revenue === 0
                  ? 8
                  : Math.max(16, Math.round((point.revenue / maxRevenue) * 100));
              const isHovered = hoveredIdx === idx;
              return (
                <div
                  key={point.label}
                  onMouseEnter={() => setHoveredIdx(idx)}
                  onMouseLeave={() => setHoveredIdx(null)}
                  style={{
                    height: '100%',
                    display: 'flex',
                    flexDirection: 'column',
                    justifyContent: 'flex-end',
                    alignItems: 'center',
                    gap: 8,
                    position: 'relative',
                    cursor: 'pointer',
                  }}
                >
                  {isHovered && (
                    <div
                      style={{
                        position: 'absolute',
                        top: -10,
                        background: 'var(--bg-surface-elevated)',
                        border: '1px solid var(--border-default)',
                        borderRadius: 10,
                        padding: '6px 10px',
                        boxShadow: 'var(--shadow-md)',
                        fontSize: '0.78rem',
                        whiteSpace: 'nowrap',
                        zIndex: 5,
                        textAlign: 'center',
                      }}
                    >
                      <strong className="tabular-nums">{formatUSD(point.revenue)}</strong>
                      <div style={{ color: 'var(--text-muted)' }}>
                        {point.orders} orders
                      </div>
                    </div>
                  )}

                  <div
                    style={{
                      width: '100%',
                      maxWidth: 46,
                      height: `${heightPct}%`,
                      borderRadius: '10px 10px 6px 6px',
                      background: isHovered
                        ? 'var(--accent-primary)'
                        : 'var(--accent-primary-subtle)',
                      border: '1px solid var(--accent-primary-border)',
                      opacity: point.revenue === 0 ? 0.45 : 1,
                      transition: 'height 280ms var(--ease-out-expo), background-color 150ms',
                    }}
                  />
                  <span style={{ fontSize: '0.78rem', color: 'var(--text-muted)', fontWeight: 500 }}>
                    {point.label}
                  </span>
                </div>
              );
            })}
          </div>
        </div>

        {/* Category Mix */}
        <div className="card col-span-4" style={{ display: 'flex', flexDirection: 'column', gap: 14 }}>
          <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center' }}>
            <h2 className="section-heading">Category Mix</h2>
            <Link to="/categories" style={{ fontSize: '0.82rem', color: 'var(--accent-primary)', fontWeight: 600 }}>
              View all
            </Link>
          </div>
          <div style={{ display: 'grid', gap: 12 }}>
            {(analytics?.categoryMix || []).slice(0, 5).map((cat) => {
              const maxCount = Math.max(
                1,
                ...(analytics?.categoryMix || []).map((c) => c.products_count),
              );
              const pct = Math.max(8, Math.round((cat.products_count / maxCount) * 100));
              return (
                <div key={cat.id} style={{ display: 'grid', gap: 5 }}>
                  <div style={{ display: 'flex', justifyContent: 'space-between', fontSize: '0.86rem' }}>
                    <span style={{ fontWeight: 500 }}>
                      {cat.name_km} <span style={{ color: 'var(--text-muted)' }}>({cat.name_en})</span>
                    </span>
                    <span className="tabular-nums" style={{ fontWeight: 600 }}>
                      {cat.products_count}
                    </span>
                  </div>
                  <div
                    style={{
                      height: 7,
                      borderRadius: 9999,
                      background: 'var(--bg-surface-subtle)',
                      overflow: 'hidden',
                    }}
                  >
                    <div
                      style={{
                        width: `${pct}%`,
                        height: '100%',
                        borderRadius: 9999,
                        background: 'var(--accent-primary)',
                      }}
                    />
                  </div>
                </div>
              );
            })}
          </div>
        </div>
      </section>

      {/* Bento Row 3: Real Recent Orders */}
      {ordersLoading && orders.length === 0 ? (
        <TableSkeleton rows={4} />
      ) : orders.length === 0 ? (
        <EmptyState
          title="No orders in Firestore yet"
          description="Orders placed from the Flutter app or /api/orders will appear here in real time."
        />
      ) : (
        <section className="card" style={{ padding: 0, overflow: 'hidden' }}>
          <div
            style={{
              padding: '18px 20px',
              display: 'flex',
              justifyContent: 'space-between',
              alignItems: 'center',
              borderBottom: '1px solid var(--border-subtle)',
            }}
          >
            <div>
              <h2 className="section-heading">Recent Orders</h2>
              <p style={{ margin: '2px 0 0', fontSize: '0.84rem', color: 'var(--text-secondary)' }}>
                Live Firestore orders synced with Phum Yeung Flutter &amp; KHQR checkout
              </p>
            </div>
            <Link to="/orders" className="btn btn-secondary btn-sm">
              Manage Orders
              <ArrowUpRight size={14} />
            </Link>
          </div>

          <div style={{ overflowX: 'auto' }}>
            <table className="data-table">
              <thead>
                <tr>
                  <th>Order ID</th>
                  <th>Customer</th>
                  <th>Type</th>
                  <th>Payment</th>
                  <th>Total (USD / KHR)</th>
                  <th>Status</th>
                </tr>
              </thead>
              <tbody>
                {orders.slice(0, 6).map((order) => (
                  <tr key={order.id}>
                    <td className="tabular-nums" style={{ fontWeight: 600 }}>
                      {order.id}
                    </td>
                    <td>
                      <div style={{ fontWeight: 500 }}>{order.customerName}</div>
                      <div style={{ fontSize: '0.78rem', color: 'var(--text-muted)' }}>
                        {order.customerPhone || '—'}
                      </div>
                    </td>
                    <td style={{ textTransform: 'capitalize' }}>{order.orderType}</td>
                    <td>
                      <span className={`badge ${order.isPaid ? 'badge-success' : 'badge-warning'}`}>
                        {order.paymentMethod === 'cash' ? 'Cash' : 'Bakong KHQR'} &bull;{' '}
                        {order.isPaid ? 'Paid' : 'Unpaid'}
                      </span>
                    </td>
                    <td className="tabular-nums">
                      <div style={{ fontWeight: 600 }}>{formatUSD(order.total)}</div>
                      <div style={{ fontSize: '0.78rem', color: 'var(--text-muted)' }}>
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
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        </section>
      )}
    </div>
  );
}

export function OrderStatusBadge({ status }: { status: string }) {
  const map: Record<string, { label: string; cls: string }> = {
    pending: { label: 'Pending', cls: 'badge-warning' },
    preparing: { label: 'Preparing', cls: 'badge-info' },
    delivering: { label: 'Delivering', cls: 'badge-accent' },
    completed: { label: 'Completed', cls: 'badge-success' },
    cancelled: { label: 'Cancelled', cls: 'badge-error' },
  };
  const cfg = map[status] || { label: status, cls: 'badge-neutral' };
  return <span className={`badge ${cfg.cls}`}>{cfg.label}</span>;
}
