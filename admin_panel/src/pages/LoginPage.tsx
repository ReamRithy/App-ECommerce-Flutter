import { useState, type FormEvent } from 'react';
import { useLocation, useNavigate } from 'react-router-dom';
import { Eye, EyeOff, Lock, Mail, Moon, ShieldCheck, Sun } from 'lucide-react';
import { useAuth } from '../context/AuthContext';
import { useTheme } from '../context/ThemeContext';
import { useToast } from '../context/ToastContext';

const DEV_ROLE_EMAILS = import.meta.env.DEV
  ? [
      { email: 'admin@phumyeung.kh', label: 'Super Admin' },
      { email: 'manager@phumyeung.kh', label: 'Manager' },
      { email: 'staff@phumyeung.kh', label: 'Staff' },
    ]
  : [];

export function LoginPage() {
  const { login } = useAuth();
  const { theme, toggleTheme } = useTheme();
  const { pushToast } = useToast();
  const navigate = useNavigate();
  const location = useLocation();

  const [email, setEmail] = useState('');
  const [password, setPassword] = useState('');
  const [rememberMe, setRememberMe] = useState(false);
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
        description: `Signed in securely via HttpOnly session`,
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

      <div style={{ width: 'min(440px, 100%)', display: 'grid', gap: 18 }}>
        <div style={{ textAlign: 'center', display: 'grid', gap: 8, justifyItems: 'center' }}>
          <div className="brand-mark" style={{ width: 48, height: 48, borderRadius: 15, fontSize: '1.35rem' }}>
            ភ
          </div>
          <div>
            <h1 className="page-title">ភោជនីយដ្ឋាន ភូមិយើង</h1>
            <p className="page-subtitle">
              Admin Console &bull; HttpOnly Session &amp; Role-Based Access
            </p>
          </div>
        </div>

        <form className="card" onSubmit={(e) => void handleSubmit(e)} style={{ padding: 28, display: 'grid', gap: 16 }}>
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
                placeholder="name@phumyeung.kh"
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
                placeholder="Enter your password"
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
            {password !== password.trim() && (
              <span className="field-hint" style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between', gap: 8 }}>
                <span>Note: Password contains leading or trailing spaces.</span>
                <button
                  type="button"
                  onClick={() => setPassword((p) => p.trim())}
                  style={{
                    border: 'none',
                    background: 'transparent',
                    color: 'var(--accent-primary)',
                    fontWeight: 600,
                    cursor: 'pointer',
                    padding: 0,
                  }}
                >
                  Remove spaces
                </button>
              </span>
            )}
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
            Keep signed in for 24 hours (HttpOnly Cookie)
          </label>

          <button type="submit" className="btn btn-primary" disabled={submitting} style={{ height: 44 }}>
            {submitting ? 'Verifying credentials...' : 'Sign in to Admin Panel'}
          </button>

          {DEV_ROLE_EMAILS.length > 0 && (
            <div style={{ display: 'flex', flexWrap: 'wrap', gap: 6, paddingTop: 4 }}>
              <span style={{ fontSize: '0.76rem', color: 'var(--text-muted)', width: '100%' }}>
                Dev email shortcuts:
              </span>
              {DEV_ROLE_EMAILS.map((item) => (
                <button
                  key={item.email}
                  type="button"
                  className="btn btn-secondary btn-sm"
                  style={{ height: 28, fontSize: '0.76rem' }}
                  onClick={() => {
                    setEmail(item.email);
                    setError('');
                  }}
                >
                  {item.label}
                </button>
              ))}
            </div>
          )}
        </form>
      </div>
    </div>
  );
}
