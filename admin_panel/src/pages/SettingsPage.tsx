import { useEffect, useState, type FormEvent } from 'react';
import { KeyRound, Save, Server } from 'lucide-react';
import { TableSkeleton } from '../components/ui/StateViews';
import { useTheme } from '../context/ThemeContext';
import { useToast } from '../context/ToastContext';
import {
  API_BASE_URL,
  checkBackendHealth,
  fetchAdminSettings,
  updateAdminSettings,
} from '../services/api';

export function SettingsPage() {
  const { theme, setTheme } = useTheme();
  const { pushToast } = useToast();
  const [storeName, setStoreName] = useState('ភោជនីយដ្ឋាន ភូមិយើង (Phum Yeung)');
  const [exchangeRate, setExchangeRate] = useState('4100');
  const [khqrAccount, setKhqrAccount] = useState('phum_yeung@aclb');
  const [merchantName, setMerchantName] = useState('Phum Yeung Restaurant');
  const [loading, setLoading] = useState(true);
  const [saving, setSaving] = useState(false);
  const [testing, setTesting] = useState(false);

  useEffect(() => {
    void (async () => {
      try {
        const s = await fetchAdminSettings();
        setStoreName(s.storeName);
        setExchangeRate(String(s.exchangeRateKhr));
        setKhqrAccount(s.khqrAccount);
        setMerchantName(s.merchantName);
      } finally {
        setLoading(false);
      }
    })();
  }, []);

  const handleSave = async (e: FormEvent) => {
    e.preventDefault();
    setSaving(true);
    try {
      await updateAdminSettings({
        storeName,
        exchangeRateKhr: Number(exchangeRate) || 4100,
        khqrAccount,
        merchantName,
      });
      pushToast({
        variant: 'success',
        title: 'Settings saved to Firestore',
        description: 'Store preferences & KHQR config updated.',
      });
    } catch (err) {
      pushToast({
        variant: 'error',
        title: 'Save failed',
        description: err instanceof Error ? err.message : 'Unable to save settings',
      });
    } finally {
      setSaving(false);
    }
  };

  const pingBackend = async () => {
    setTesting(true);
    const res = await checkBackendHealth();
    setTesting(false);
    pushToast({
      variant: res.online ? 'success' : 'error',
      title: res.online ? 'Backend reachable' : 'Backend offline',
      description: `${res.endpoint} (${res.db})`,
    });
  };

  if (loading) return <TableSkeleton rows={4} />;

  return (
    <div style={{ display: 'grid', gap: 20 }}>
      <div>
        <h1 className="page-title">System Settings</h1>
        <p className="page-subtitle">
          Super Admin exclusive route — persisted in Firestore settings/store
        </p>
      </div>

      <div className="bento-grid">
        <form className="card col-span-7" onSubmit={(e) => void handleSave(e)} style={{ display: 'grid', gap: 16 }}>
          <h2 className="section-heading">Restaurant &amp; Currency</h2>

          <div className="field">
            <label className="field-label">Restaurant Display Name</label>
            <input
              className="input"
              value={storeName}
              onChange={(e) => setStoreName(e.target.value)}
            />
          </div>

          <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr', gap: 12 }}>
            <div className="field">
              <label className="field-label">USD → KHR Rate</label>
              <input
                type="number"
                className="input tabular-nums"
                value={exchangeRate}
                onChange={(e) => setExchangeRate(e.target.value)}
              />
            </div>
            <div className="field">
              <label className="field-label">Bakong Merchant ID</label>
              <input
                className="input"
                value={khqrAccount}
                onChange={(e) => setKhqrAccount(e.target.value)}
              />
            </div>
          </div>

          <div className="field">
            <label className="field-label">Interface Theme</label>
            <div style={{ display: 'flex', gap: 10 }}>
              <button
                type="button"
                className={`btn btn-sm ${theme === 'light' ? 'btn-primary' : 'btn-secondary'}`}
                onClick={() => setTheme('light')}
              >
                Light Mode
              </button>
              <button
                type="button"
                className={`btn btn-sm ${theme === 'dark' ? 'btn-primary' : 'btn-secondary'}`}
                onClick={() => setTheme('dark')}
              >
                Dark Mode
              </button>
            </div>
          </div>

          <div>
            <button type="submit" className="btn btn-primary" disabled={saving}>
              <Save size={16} />
              {saving ? 'Saving...' : 'Save Configuration'}
            </button>
          </div>
        </form>

        <div className="card col-span-5" style={{ display: 'grid', gap: 14, alignContent: 'start' }}>
          <div style={{ display: 'flex', alignItems: 'center', gap: 10 }}>
            <Server size={18} style={{ color: 'var(--accent-primary)' }} />
            <h2 className="section-heading">Backend Connection</h2>
          </div>

          <div style={{ fontSize: '0.86rem', color: 'var(--text-secondary)' }}>
            API Base URL: <code>{API_BASE_URL}</code>
          </div>

          <button
            type="button"
            className="btn btn-secondary"
            onClick={() => void pingBackend()}
            disabled={testing}
          >
            {testing ? 'Checking /api/health...' : 'Test /api/health Endpoint'}
          </button>

          <div
            style={{
              marginTop: 8,
              padding: 12,
              borderRadius: 12,
              background: 'var(--bg-surface-subtle)',
              fontSize: '0.83rem',
              color: 'var(--text-secondary)',
              display: 'flex',
              gap: 10,
            }}
          >
            <KeyRound size={16} style={{ flexShrink: 0, marginTop: 2 }} />
            <span>
              All admin mutations require a signed JWT verified on the Express server and enforced by Firestore role rules.
            </span>
          </div>
        </div>
      </div>
    </div>
  );
}
