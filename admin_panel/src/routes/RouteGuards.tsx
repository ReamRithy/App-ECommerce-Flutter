import { Navigate, Outlet, useLocation } from 'react-router-dom';
import { useAuth } from '../context/AuthContext';
import type { UserRole } from '../types';

function AuthLoadingScreen() {
  return (
    <div
      style={{
        minHeight: '100vh',
        display: 'grid',
        placeItems: 'center',
        background: 'var(--bg-canvas)',
        padding: 24,
      }}
    >
      <div className="card" style={{ width: 'min(380px, 100%)', display: 'grid', gap: 14 }}>
        <div style={{ display: 'flex', alignItems: 'center', gap: 12 }}>
          <div className="skeleton" style={{ width: 40, height: 40, borderRadius: 12 }} />
          <div style={{ flex: 1, display: 'grid', gap: 8 }}>
            <div className="skeleton" style={{ height: 14, width: '65%' }} />
            <div className="skeleton" style={{ height: 11, width: '42%' }} />
          </div>
        </div>
        <div className="skeleton" style={{ height: 10, width: '100%' }} />
        <div className="skeleton" style={{ height: 10, width: '78%' }} />
      </div>
    </div>
  );
}

/**
 * Protects private routes: redirects unauthenticated visitors to /login
 * while preserving the original destination in router state.
 */
export function ProtectedRoute() {
  const { isAuthenticated, isInitializing } = useAuth();
  const location = useLocation();

  if (isInitializing) {
    return <AuthLoadingScreen />;
  }

  if (!isAuthenticated) {
    return <Navigate to="/login" replace state={{ from: location }} />;
  }

  return <Outlet />;
}

/**
 * Prevents signed-in admins from opening guest-only routes like /login.
 */
export function PublicOnlyRoute() {
  const { isAuthenticated, isInitializing } = useAuth();
  const location = useLocation();

  if (isInitializing) {
    return <AuthLoadingScreen />;
  }

  if (isAuthenticated) {
    const redirectTo =
      (location.state as { from?: { pathname?: string } } | null)?.from?.pathname ||
      '/dashboard';
    return <Navigate to={redirectTo} replace />;
  }

  return <Outlet />;
}

/**
 * Enforces Role-Based Access Control (RBAC) per route branch.
 */
export function RoleGuard({ allowedRoles }: { allowedRoles: UserRole[] }) {
  const { hasRole } = useAuth();
  const location = useLocation();

  if (!hasRole(allowedRoles)) {
    return (
      <Navigate
        to="/unauthorized"
        replace
        state={{ attemptedPath: location.pathname, requiredRoles: allowedRoles }}
      />
    );
  }

  return <Outlet />;
}
