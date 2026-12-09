import { ORDER_STATUS_OPTIONS } from '../../context/OrderContext';
import type { OrderStatus } from '../../types';

const STATUS_STYLE: Record<
  OrderStatus,
  { color: string; bg: string; border: string }
> = {
  pending: {
    color: 'var(--status-warning)',
    bg: 'var(--status-warning-bg)',
    border: 'rgba(180, 83, 9, 0.25)',
  },
  preparing: {
    color: 'var(--status-info)',
    bg: 'var(--status-info-bg)',
    border: 'rgba(29, 78, 216, 0.25)',
  },
  delivering: {
    color: 'var(--accent-primary)',
    bg: 'var(--accent-primary-subtle)',
    border: 'var(--accent-primary-border)',
  },
  completed: {
    color: 'var(--status-success)',
    bg: 'var(--status-success-bg)',
    border: 'rgba(21, 128, 61, 0.25)',
  },
  cancelled: {
    color: 'var(--status-error)',
    bg: 'var(--status-error-bg)',
    border: 'rgba(185, 28, 28, 0.25)',
  },
};

export function OrderStatusSelect({
  orderId,
  value,
  onChange,
}: {
  orderId: string;
  value: OrderStatus;
  onChange: (next: OrderStatus) => void;
}) {
  const s = STATUS_STYLE[value];
  return (
    <select
      className="select"
      aria-label={`Update status for order ${orderId}`}
      value={value}
      onChange={(e) => onChange(e.target.value as OrderStatus)}
      style={{
        width: 'auto',
        minHeight: 32,
        padding: '4px 10px',
        borderRadius: 9999,
        fontSize: '0.8rem',
        fontWeight: 600,
        color: s.color,
        backgroundColor: s.bg,
        borderColor: s.border,
        cursor: 'pointer',
      }}
    >
      {ORDER_STATUS_OPTIONS.map((opt) => (
        <option
          key={opt.value}
          value={opt.value}
          style={{
            color: 'var(--text-primary)',
            background: 'var(--bg-surface)',
          }}
        >
          {opt.label}
        </option>
      ))}
    </select>
  );
}
