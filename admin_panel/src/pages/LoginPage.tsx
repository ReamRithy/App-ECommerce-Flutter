import { useState, type FormEvent } from 'react';
import { useLocation, useNavigate } from 'react-router-dom';
import { Eye, EyeOff, Lock, Mail, Moon, ShieldCheck, Sun } from 'lucide-react';
import { useAuth } from '../context/AuthContext';
import { useTheme } from '../context/ThemeContext';
import { useToast } from '../context/ToastContext';
import { DEMO_ACCOUNTS } from '../data/mockData';

export function LoginPage() {
  const { login } = useAuth();
  const { theme, toggleTheme } = useTheme();
  const { pushToast } = useToast();
  const navigate = useNavigate();
  const location = useLocation();

  const [email, setEmail] = useState('admin@phumyeung.kh');
  const [password, setPassword] = useState('Password123!');
  const [rememberMe, setRememberMe] = useState(true);
  const [showPassword, setShowPassword] = useState(false);
  const [error, setError] = useState('');
  const [submitting, setSubmitting] = useState(false);

  const intendedPath =
    (location.state as { from?: { pathname?: string } } | null)?.from?.pathname ||
    '/dashboard';

  const handleSubmit = async (e: FormEvent) => {
    e.preventDefault();
    setError('');

    if (!email.trim() || !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email.trim())) {
      setError('សូមបញ្ចូលអ៊ីមែលឱ្យបានត្រឹមត្រូវ (Please enter a valid email)');
      return;
    }
    if (password.length < 6) {
      setError('ពាក្យសម្ងាត់ត្រូវមានយ៉ាងតិច ៦ តួអក្សរ (Minimum 6 characters)');
      return;
    }

    setSubmitting(true);
    try {
      await login({ email, password, rememberMe });
      pushToast({
        variant: 'success',
        title: 'Welcome back',
        description: `Signed in and redirected to ${intendedPath}`,
      });
      navigate(intendedPath, { replace: true });
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Login failed');
    } finally {
      setSubmitting(false);
    }
  };

  return (
    <div
      style={{
        minHeight: '100vh',
        display: 'grid',
        placeItems: 'center',
        padding: '24px 16px',
        background: 'var(--bg-canvas)',
        position: 'relative',
      }}
    >
      <button
        type="button"
        className="btn btn-secondary btn-icon"
        aria-label="Toggle color theme"
        onClick={toggleTheme}
        style={{ position: 'fixed', top: 20, right: 20 }}
      >
        {theme === 'light' ? <Moon size={17} /> : <Sun size={17} />}
      </button>

      <div style={{ width: 'min(460px, 100%)', display: 'grid', gap: 18 }}>
        {/* Brand Header */}
        <div style={{ textAlign: 'center', display: 'grid', gap: 8, justifyItems: 'center' }}>
          <div className="brand-mark" style={{ width: 48, height: 48, borderRadius: 15, fontSize: '1.35rem' }}>
            ភ
          </div>
          <div>
            <h1 className="page-title">ភោជនីយដ្ឋាន ភូមិយើង</h1>
            <p className="page-subtitle">
              Admin Console &bull; Route Auth &amp; Role-Based Access
            </p>
          </div>
        </div>

        {/* Sign In Card */}
        <form className="card" onSubmit={handleSubmit} style={{ padding: 28, display: 'grid', gap: 16 }}>
          {intendedPath !== '/dashboard' && (
            <div
              style={{
                padding: '10px 12px',
                borderRadius: 10,
                background: 'var(--accent-primary-subtle)',
                color: 'var(--accent-primary)',
                fontSize: '0.84rem',
                display: 'flex',
                alignItems: 'center',
                gap: 8,
              }}
            >
              <ShieldCheck size={16} />
              <span>
                Sign in to continue to <strong>{intendedPath}</strong>
              </span>
            </div>
          )}

          {error && (
            <div
              role="alert"
              style={{
                padding: '10px 12px',
                borderRadius: 10,
                background: 'var(--status-error-bg)',
                color: 'var(--status-error)',
                fontSize: '0.85rem',
                fontWeight: 500,
              }}
            >
              {error}
            </div>
          )}

          <div className="field">
            <label htmlFor="email" className="field-label">
              Email Address
            </label>
            <div style={{ position: 'relative' }}>
              <Mail
                size={16}
                style={{
                  position: 'absolute',
                  left: 13,
                  top: '50%',
                  transform: 'translateY(-50%)',
                  color: 'var(--text-muted)',
                }}
              />
              <input
                id="email"
                type="email"
                className="input"
                style={{ paddingLeft: 38 }}
                value={email}
                onChange={(e) => setEmail(e.target.value)}
                placeholder="admin@phumyeung.kh"
                autoComplete="email"
              />
            </div>
          </div>

          <div className="field">
            <label htmlFor="password" className="field-label">
              Password
            </label>
            <div style={{ position: 'relative' }}>
              <Lock
                size={16}
                style={{
                  position: 'absolute',
                  left: 13,
                  top: '50%',
                  transform: 'translateY(-50%)',
                  color: 'var(--text-muted)',
                }}
              />
              <input
                id="password"
                type={showPassword ? 'text' : 'password'}
                className="input"
                style={{ paddingLeft: 38, paddingRight: 42 }}
                value={password}
                onChange={(e) => setPassword(e.target.value)}
                placeholder="••••••••"
                autoComplete="current-password"
              />
              <button
                type="button"
                className="btn btn-ghost btn-icon"
                aria-label={showPassword ? 'Hide password' : 'Show password'}
                onClick={() => setShowPassword((s) => !s)}
                style={{
                  position: 'absolute',
                  right: 4,
                  top: '50%',
                  transform: 'translateY(-50%)',
                  width: 34,
                  height: 34,
                }}
              >
                {showPassword ? <EyeOff size={16} /> : <Eye size={16} />}
              </button>
            </div>
          </div>

          <label
            style={{
              display: 'flex',
              alignItems: 'center',
              gap: 8,
              fontSize: '0.86rem',
              color: 'var(--text-secondary)',
              cursor: 'pointer',
            }}
          >
            <input
              type="checkbox"
              checked={rememberMe}
              onChange={(e) => setRememberMe(e.target.checked)}
            />
            Remember session for 7 days (localStorage vs sessionStorage)
          </label>

          <button type="submit" className="btn btn-primary" disabled={submitting} style={{ height: 44 }}>
            {submitting ? 'Verifying JWT session...' : 'Sign in to Admin Panel'}
          </button>
        </form>

        {/* RBAC Quick-Fill Accounts */}
        <div className="card" style={{ padding: 18, display: 'grid', gap: 10 }}>
          <div className="meta-label">Quick Test Accounts (RBAC Demo)</div>
          <div style={{ display: 'grid', gap: 8 }}>
            {DEMO_ACCOUNTS.map((acc) => (
              <button
                key={acc.email}
                type="button"
                className="btn btn-secondary"
                style={{
                  height: 'auto',
                  padding: '9px 12px',
                  justifyContent: 'space-between',
                  textAlign: 'left',
                }}
                onClick={() => {
                  setEmail(acc.email);
                  setPassword(acc.password);
                  setError('');
                }}
              >
                <span>
                  <span style={{ display: 'block', fontWeight: 600, fontSize: '0.86rem' }}>
                    {acc.label} &bull; {acc.email}
                  </span>
                  <span style={{ display: 'block', fontSize: '0.76rem', color: 'var(--text-muted)', fontWeight: 400 }}>
                    {acc.roleTitle}
                  </span>
                </span>
                <span className="badge badge-neutral">Use</span>
              </button>
            ))}
          </div>
        </div>
      </div>
    </div>
  );
}
