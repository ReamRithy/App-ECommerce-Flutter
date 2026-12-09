import { useEffect, useMemo, useState } from 'react';
import { useNavigate } from 'react-router-dom';
import {
  LayoutDashboard,
  Search,
  Settings,
  ShoppingBag,
  Tag,
  Users,
  UtensilsCrossed,
  FolderKanban,
  ArrowRight,
} from 'lucide-react';
import { useAuth } from '../../context/AuthContext';
import type { UserRole } from '../../types';

interface CommandItem {
  id: string;
  label: string;
  hint: string;
  path: string;
  roles: UserRole[];
  icon: typeof LayoutDashboard;
}

const COMMANDS: CommandItem[] = [
  {
    id: 'dashboard',
    label: 'Dashboard Overview',
    hint: 'KPIs, Revenue & Bento Analytics',
    path: '/dashboard',
    roles: ['super_admin', 'manager', 'staff'],
    icon: LayoutDashboard,
  },
  {
    id: 'orders',
    label: 'Orders Queue',
    hint: 'Manage delivery, pickup & Bakong KHQR',
    path: '/orders',
    roles: ['super_admin', 'manager', 'staff'],
    icon: ShoppingBag,
  },
  {
    id: 'dishes',
    label: 'Menu & Dishes',
    hint: 'Add, edit or toggle dish stock',
    path: '/dishes',
    roles: ['super_admin', 'manager', 'staff'],
    icon: UtensilsCrossed,
  },
  {
    id: 'categories',
    label: 'Categories',
    hint: 'Organize Khmer & English food groups',
    path: '/categories',
    roles: ['super_admin', 'manager', 'staff'],
    icon: FolderKanban,
  },
  {
    id: 'promos',
    label: 'Promo Codes',
    hint: 'PHUM10, KHMER20, FREESHIP',
    path: '/promos',
    roles: ['super_admin', 'manager'],
    icon: Tag,
  },
  {
    id: 'users',
    label: 'Team & RBAC Roles',
    hint: 'Manage staff & permissions',
    path: '/users',
    roles: ['super_admin', 'manager'],
    icon: Users,
  },
  {
    id: 'settings',
    label: 'System Settings',
    hint: 'Backend API, KHQR & Exchange Rate',
    path: '/settings',
    roles: ['super_admin'],
    icon: Settings,
  },
];

export function CommandPalette({
  open,
  onClose,
}: {
  open: boolean;
  onClose: () => void;
}) {
  const [query, setQuery] = useState('');
  const navigate = useNavigate();
  const { hasRole } = useAuth();

  useEffect(() => {
    if (!open) setQuery('');
  }, [open]);

  useEffect(() => {
    if (!open) return;
    const onKey = (e: KeyboardEvent) => {
      if (e.key === 'Escape') onClose();
    };
    window.addEventListener('keydown', onKey);
    return () => window.removeEventListener('keydown', onKey);
  }, [open, onClose]);

  const filtered = useMemo(() => {
    const q = query.trim().toLowerCase();
    return COMMANDS.filter((c) => hasRole(c.roles)).filter(
      (c) =>
        !q ||
        c.label.toLowerCase().includes(q) ||
        c.hint.toLowerCase().includes(q),
    );
  }, [query, hasRole]);

  if (!open) return null;

  return (
    <div
      className="overlay-backdrop"
      role="dialog"
      aria-modal="true"
      aria-label="Command Palette"
      onClick={(e) => {
        if (e.target === e.currentTarget) onClose();
      }}
    >
      <div className="modal-panel" style={{ padding: 0, overflow: 'hidden' }}>
        <div
          style={{
            display: 'flex',
            alignItems: 'center',
            gap: 10,
            padding: '14px 18px',
            borderBottom: '1px solid var(--border-subtle)',
          }}
        >
          <Search size={18} style={{ color: 'var(--text-muted)' }} />
          <input
            autoFocus
            type="text"
            value={query}
            onChange={(e) => setQuery(e.target.value)}
            placeholder="Jump to page or action... (Esc to close)"
            style={{
              flex: 1,
              border: 'none',
              background: 'transparent',
              color: 'var(--text-primary)',
              outline: 'none',
              fontSize: '0.95rem',
            }}
          />
          <span className="badge badge-neutral">ESC</span>
        </div>

        <div style={{ padding: 10, maxHeight: 360, overflowY: 'auto', display: 'grid', gap: 4 }}>
          {filtered.length === 0 ? (
            <div style={{ padding: 24, textAlign: 'center', color: 'var(--text-muted)' }}>
              No matching command for &ldquo;{query}&rdquo;
            </div>
          ) : (
            filtered.map((item) => {
              const Icon = item.icon;
              return (
                <button
                  key={item.id}
                  type="button"
                  onClick={() => {
                    navigate(item.path);
                    onClose();
                  }}
                  className="nav-link"
                  style={{
                    width: '100%',
                    textAlign: 'left',
                    background: 'transparent',
                    justifyContent: 'space-between',
                    cursor: 'pointer',
                  }}
                >
                  <span style={{ display: 'flex', alignItems: 'center', gap: 12 }}>
                    <Icon size={17} />
                    <span>
                      <span style={{ display: 'block', fontWeight: 600, color: 'var(--text-primary)' }}>
                        {item.label}
                      </span>
                      <span style={{ display: 'block', fontSize: '0.8rem', color: 'var(--text-muted)' }}>
                        {item.hint}
                      </span>
                    </span>
                  </span>
                  <ArrowRight size={15} style={{ color: 'var(--text-muted)' }} />
                </button>
              );
            })
          )}
        </div>
      </div>
    </div>
  );
}
