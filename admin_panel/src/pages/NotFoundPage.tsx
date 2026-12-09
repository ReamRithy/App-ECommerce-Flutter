import { Link } from 'react-router-dom';
import { ArrowLeft, Compass } from 'lucide-react';

export function NotFoundPage() {
  return (
    <div
      style={{
        minHeight: '100vh',
        display: 'grid',
        placeItems: 'center',
        padding: 24,
        background: 'var(--bg-canvas)',
      }}
    >
      <div
        className="card"
        style={{
          maxWidth: 440,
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
            background: 'var(--bg-surface-subtle)',
            color: 'var(--text-secondary)',
            display: 'grid',
            placeItems: 'center',
          }}
        >
          <Compass size={26} />
        </div>
        <span className="badge badge-neutral">404 &bull; Page Not Found</span>
        <h1 className="page-title" style={{ fontSize: '1.45rem' }}>
          រកមិនឃើញទំព័រនេះទេ
        </h1>
        <p style={{ margin: 0, color: 'var(--text-secondary)' }}>
          The route you requested does not exist in Phum Yeung Admin.
        </p>
        <Link to="/dashboard" className="btn btn-primary" style={{ marginTop: 6 }}>
          <ArrowLeft size={16} />
          Return to Dashboard
        </Link>
      </div>
    </div>
  );
}
