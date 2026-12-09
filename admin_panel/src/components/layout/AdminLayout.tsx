import { useEffect, useState } from 'react';
import { NavLink, Outlet, useLocation, useNavigate } from 'react-router-dom';
import {
  ChevronLeft,
  ChevronRight,
  Command,
  FolderKanban,
  LayoutDashboard,
  Lock,
  LogOut,
  Menu,
  Moon,
  Settings,
  ShoppingBag,
  Sun,
  Tag,
  Users,
  UtensilsCrossed,
  X,
} from 'lucide-react';
import { useAuth } from '../../context/AuthContext';
import { useTheme } from '../../context/ThemeContext';
import { useToast } from '../../context/ToastContext';
import type { UserRole } from '../../types';
import { CommandPalette } from '../ui/CommandPalette';

interface NavItem {
  to: string;
  label: string;
  icon: typeof LayoutDashboard;
  roles: UserRole[];
}

const NAV_GROUPS: Array<{ title: string; items: NavItem[] }> = [
  {
    title: 'Overview',
    items: [
      {
        to: '/dashboard',
        label: 'Dashboard',
        icon: LayoutDashboard,
        roles: ['super_admin', 'manager', 'staff'],
      },
      {
        to: '/orders',
        label: 'Orders',
        icon: ShoppingBag,
        roles: ['super_admin', 'manager', 'staff'],
      },
    ],
  },
  {
    title: 'Catalog & Growth',
    items: [
      {
        to: '/dishes',
        label: 'Dishes & Menu',
        icon: UtensilsCrossed,
        roles: ['super_admin', 'manager', 'staff'],
      },
      {
        to: '/categories',
        label: 'Categories',
        icon: FolderKanban,
        roles: ['super_admin', 'manager', 'staff'],
      },
      {
        to: '/promos',
        label: 'Promo Codes',
        icon: Tag,
        roles: ['super_admin', 'manager'],
      },
    ],
  },
  {
    title: 'Administration',
    items: [
      {
        to: '/users',
        label: 'Team & Roles',
        icon: Users,
        roles: ['super_admin', 'manager'],
      },
      {
        to: '/settings',
        label: 'Settings',
        icon: Settings,
        roles: ['super_admin'],
      },
    ],
  },
];

const ROLE_LABELS: Record<UserRole, string> = {
  super_admin: 'Super Admin',
  manager: 'Manager',
  staff: 'Staff',
};

export function AdminLayout() {
  const { user, logout, hasRole } = useAuth();
  const { theme, toggleTheme } = useTheme();
  const { pushToast } = useToast();
  const navigate = useNavigate();
  const location = useLocation();

  const [collapsed, setCollapsed] = useState(false);
  const [mobileOpen, setMobileOpen] = useState(false);
  const [paletteOpen, setPaletteOpen] = useState(false);

  // Close mobile drawer on route change
  useEffect(() => {
    setMobileOpen(false);
  }, [location.pathname]);

  // Global Cmd/Ctrl + K shortcut
  useEffect(() => {
    const onKeyDown = (e: KeyboardEvent) => {
      if ((e.metaKey || e.ctrlKey) && e.key.toLowerCase() === 'k') {
        e.preventDefault();
        setPaletteOpen((prev) => !prev);
      }
    };
    window.addEventListener('keydown', onKeyDown);
    return () => window.removeEventListener('keydown', onKeyDown);
  }, []);

  const handleLogout = async () => {
    await logout();
    pushToast({
      variant: 'info',
      title: 'Signed out safely',
      description: 'Your server session has been revoked.',
    });
    navigate('/login', { replace: true });
  };

  return (
    <div className="admin-shell">
      {/* Mobile Backdrop */}
      {mobileOpen && (
        <div
          className="overlay-backdrop mobile-only"
          style={{ zIndex: 35, justifyContent: 'flex-start', padding: 0 }}
          onClick={() => setMobileOpen(false)}
        />
      )}

      {/* Sidebar */}
      <aside
        className={`admin-sidebar ${collapsed ? 'is-collapsed' : ''} ${
          mobileOpen ? 'is-mobile-open' : ''
        }`}
        aria-label="Primary navigation"
      >
        <div className="sidebar-brand" style={{ justifyContent: collapsed ? 'center' : 'space-between' }}>
          <div style={{ display: 'flex', alignItems: 'center', gap: 12, minWidth: 0 }}>
            <div className="brand-mark">ភ</div>
            {!collapsed && (
              <div style={{ minWidth: 0 }}>
                <div
                  style={{
                    fontWeight: 700,
                    fontSize: '0.96rem',
                    letterSpacing: '-0.02em',
                    whiteSpace: 'nowrap',
                    overflow: 'hidden',
                    textOverflow: 'ellipsis',
                  }}
                >
                  ភូមិយើង Admin
                </div>
                <div style={{ fontSize: '0.74rem', color: 'var(--text-muted)' }}>
                  Restaurant Console
                </div>
              </div>
            )}
          </div>

          <button
            type="button"
            className="btn btn-ghost btn-icon mobile-only"
            aria-label="Close navigation menu"
            onClick={() => setMobileOpen(false)}
          >
            <X size={18} />
          </button>
        </div>

        <nav className="sidebar-nav">
          {NAV_GROUPS.map((group) => (
            <div key={group.title} className="nav-group">
              {!collapsed && <div className="nav-group-label">{group.title}</div>}
              {group.items.map((item) => {
                const Icon = item.icon;
                const allowed = hasRole(item.roles);
                return (
                  <NavLink
                    key={item.to}
                    to={item.to}
                    title={collapsed ? item.label : undefined}
                    className={({ isActive }) =>
                      `nav-link ${isActive ? 'is-active' : ''}`
                    }
                    style={{
                      justifyContent: collapsed ? 'center' : 'space-between',
                      opacity: allowed ? 1 : 0.6,
                    }}
                  >
                    <span style={{ display: 'flex', alignItems: 'center', gap: 12 }}>
                      <Icon size={18} />
                      {!collapsed && <span>{item.label}</span>}
                    </span>
                    {!collapsed && !allowed && (
                      <Lock size={13} aria-label="Restricted role" style={{ color: 'var(--text-muted)' }} />
                    )}
                  </NavLink>
                );
              })}
            </div>
          ))}
        </nav>

        {/* Sidebar Footer */}
        <div
          style={{
            padding: '12px',
            borderTop: '1px solid var(--border-subtle)',
            display: 'flex',
            flexDirection: 'column',
            gap: 8,
          }}
        >
          {!collapsed && user && (
            <div
              style={{
                padding: '10px 12px',
                borderRadius: 12,
                background: 'var(--bg-surface-subtle)',
                display: 'flex',
                alignItems: 'center',
                gap: 10,
              }}
            >
              <div
                style={{
                  width: 34,
                  height: 34,
                  borderRadius: 9999,
                  background: 'var(--accent-primary-subtle)',
                  color: 'var(--accent-primary)',
                  fontWeight: 700,
                  fontSize: '0.85rem',
                  display: 'grid',
                  placeItems: 'center',
                  flexShrink: 0,
                }}
              >
                {user.name.slice(0, 2).toUpperCase()}
              </div>
              <div style={{ minWidth: 0, flex: 1 }}>
                <div
                  style={{
                    fontWeight: 600,
                    fontSize: '0.86rem',
                    whiteSpace: 'nowrap',
                    overflow: 'hidden',
                    textOverflow: 'ellipsis',
                  }}
                >
                  {user.name}
                </div>
                <div style={{ fontSize: '0.75rem', color: 'var(--text-muted)' }}>
                  {ROLE_LABELS[user.role]}
                </div>
              </div>
            </div>
          )}

          <button
            type="button"
            className="btn btn-ghost desktop-only"
            style={{ width: '100%', justifyContent: collapsed ? 'center' : 'space-between' }}
            onClick={() => setCollapsed((c) => !c)}
            aria-label={collapsed ? 'Expand sidebar' : 'Collapse sidebar'}
          >
            {!collapsed && <span style={{ fontSize: '0.84rem' }}>Collapse sidebar</span>}
            {collapsed ? <ChevronRight size={17} /> : <ChevronLeft size={17} />}
          </button>
        </div>
      </aside>

      {/* Main Content Area */}
      <div className={`admin-main ${collapsed ? 'is-collapsed' : ''}`}>
        <header className="admin-topbar">
          <div style={{ display: 'flex', alignItems: 'center', gap: 12 }}>
            <button
              type="button"
              className="btn btn-secondary btn-icon mobile-only"
              aria-label="Open navigation menu"
              onClick={() => setMobileOpen(true)}
            >
              <Menu size={18} />
            </button>

            <button
              type="button"
              className="btn btn-secondary"
              style={{
                height: 38,
                padding: '0 12px',
                color: 'var(--text-secondary)',
                fontWeight: 500,
                gap: 10,
              }}
              onClick={() => setPaletteOpen(true)}
            >
              <Command size={15} />
              <span>Quick jump...</span>
              <span
                className="badge badge-neutral desktop-only"
                style={{ fontSize: '0.72rem', padding: '1px 7px' }}
              >
                Ctrl K
              </span>
            </button>
          </div>

          <div style={{ display: 'flex', alignItems: 'center', gap: 8 }}>
            {user && (
              <span className="badge badge-accent desktop-only">
                {ROLE_LABELS[user.role]}
              </span>
            )}

            <button
              type="button"
              className="btn btn-secondary btn-icon"
              aria-label={`Switch to ${theme === 'light' ? 'dark' : 'light'} theme`}
              onClick={toggleTheme}
            >
              {theme === 'light' ? <Moon size={17} /> : <Sun size={17} />}
            </button>

            <button
              type="button"
              className="btn btn-secondary btn-sm"
              onClick={() => void handleLogout()}
            >
              <LogOut size={15} />
              <span className="desktop-only">Sign out</span>
            </button>
          </div>
        </header>

        <main className="admin-content">
          <Outlet />
        </main>
      </div>

      <CommandPalette open={paletteOpen} onClose={() => setPaletteOpen(false)} />
    </div>
  );
}
