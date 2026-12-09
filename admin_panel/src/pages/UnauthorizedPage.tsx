import { Link, useLocation } from 'react-router-dom';
import { ArrowLeft, ShieldAlert } from 'lucide-react';
import { useAuth } from '../context/AuthContext';

export function UnauthorizedPage() {
  const { user } = useAuth();
  const location = useLocation();
  const state = location.state as {
    attemptedPath?: string;
    requiredRoles?: string[];
  } | null;

  return (
    <div
      style={{
        minHeight: '72vh',
        display: 'grid',
        placeItems: 'center',
        padding: 24,
      }}
    >
      <div
        className="card"
        style={{
          maxWidth: 480,
          width: '100%',
          textAlign: 'center',
          padding: 32,
          display: 'grid',
          gap: 14,
          justifyItems: 'center',
        }}
      >
        <div
          style={{
            width: 56,
            height: 56,
            borderRadius: 16,
            background: 'var(--status-error-bg)',
            color: 'var(--status-error)',
            display: 'grid',
            placeItems: 'center',
          }}
        >
          <ShieldAlert size={26} />
        </div>
        <span className="badge badge-error">403 &bull; Access Denied</span>
        <h1 className="page-title" style={{ fontSize: '1.45rem' }}>
          អ្នកមិនមានសិទ្ធិចូលទំព័រនេះទេ
        </h1>
        <p style={{ margin: 0, color: 'var(--text-secondary)' }}>
          Your current role (<strong>{user?.role || 'guest'}</strong>) does not have
          permission to access{' '}
          <code>{state?.attemptedPath || 'this restricted route'}</code>.
          {state?.requiredRoles && (
            <>
              {' '}
              Required role: <strong>{state.requiredRoles.join(' or ')}</strong>.
            </>
          )}
        </p>
        <Link to="/dashboard" className="btn btn-primary" style={{ marginTop: 6 }}>
          <ArrowLeft size={16} />
          Back to Dashboard
        </Link>
      </div>
    </div>
  );
}
