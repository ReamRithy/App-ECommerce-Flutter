import { useEffect, useState, type FormEvent } from 'react';
import { Plus, Tag } from 'lucide-react';
import { Modal } from '../components/ui/Modal';
import { EmptyState, ErrorState, TableSkeleton } from '../components/ui/StateViews';
import { useToast } from '../context/ToastContext';
import {
  createAdminPromo,
  fetchAdminPromos,
  toggleAdminPromo,
} from '../services/api';
import type { PromoCode } from '../types';

export function PromosPage() {
  const [promos, setPromos] = useState<PromoCode[]>([]);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState('');
  const [modalOpen, setModalOpen] = useState(false);
  const [code, setCode] = useState('');
  const [rate, setRate] = useState('15');
  const [minSubtotal, setMinSubtotal] = useState('10');
  const [description, setDescription] = useState('');
  const [saving, setSaving] = useState(false);
  const { pushToast } = useToast();

  const load = async () => {
    setLoading(true);
    setError('');
    try {
      const items = await fetchAdminPromos();
      setPromos(items);
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Failed to load promos');
    } finally {
      setLoading(false);
    }
  };

  useEffect(() => {
    void load();
  }, []);

  const toggleActive = async (promo: PromoCode) => {
    const nextActive = !promo.active;
    try {
      await toggleAdminPromo(promo.code, nextActive);
      setPromos((prev) =>
        prev.map((p) => (p.code === promo.code ? { ...p, active: nextActive } : p)),
      );
      pushToast({
        variant: 'info',
        title: `Promo ${promo.code} ${nextActive ? 'activated' : 'paused'}`,
      });
    } catch (err) {
      pushToast({
        variant: 'error',
        title: 'Update failed',
        description: err instanceof Error ? err.message : 'Unable to toggle promo',
      });
    }
  };

  const handleCreate = async (e: FormEvent) => {
    e.preventDefault();
    const clean = code.trim().toUpperCase();
    if (!clean) return;
    setSaving(true);
    try {
      const created = await createAdminPromo({
        code: clean,
        discount_type: 'percent',
        rate: Math.max(1, Number(rate) || 10),
        minSubtotal: Math.max(0, Number(minSubtotal) || 0),
        description: description.trim() || `${rate}% discount coupon`,
      });
      setPromos((prev) => [created, ...prev.filter((p) => p.code !== created.code)]);
      pushToast({ variant: 'success', title: `Promo ${clean} saved to Firestore` });
      setCode('');
      setDescription('');
      setModalOpen(false);
    } catch (err) {
      pushToast({
        variant: 'error',
        title: 'Create failed',
        description: err instanceof Error ? err.message : 'Unable to create promo',
      });
    } finally {
      setSaving(false);
    }
  };

  return (
    <div style={{ display: 'grid', gap: 20 }}>
      <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', gap: 12 }}>
        <div>
          <h1 className="page-title">Promo Codes</h1>
          <p className="page-subtitle">
            Live Firestore promos enforced by /api/promos/validate (Manager &amp; Super Admin)
          </p>
        </div>
        <button type="button" className="btn btn-primary" onClick={() => setModalOpen(true)}>
          <Plus size={16} />
          Create Promo
        </button>
      </div>

      {loading ? (
        <TableSkeleton rows={3} />
      ) : error ? (
        <ErrorState message={error} onRetry={() => void load()} />
      ) : promos.length === 0 ? (
        <EmptyState
          title="No promo codes yet"
          description="Create a discount code to share with Phum Yeung customers."
          action={
            <button type="button" className="btn btn-primary" onClick={() => setModalOpen(true)}>
              <Plus size={16} />
              Create Promo
            </button>
          }
        />
      ) : (
        <div className="bento-grid">
          {promos.map((promo) => (
            <div key={promo.code} className="card col-span-4" style={{ display: 'grid', gap: 12 }}>
              <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center' }}>
                <span className="badge badge-accent" style={{ fontSize: '0.86rem', fontWeight: 700 }}>
                  <Tag size={13} />
                  {promo.code}
                </span>
                <span className={`badge ${promo.active ? 'badge-success' : 'badge-neutral'}`}>
                  {promo.active ? 'Active' : 'Paused'}
                </span>
              </div>

              <div className="tabular-nums" style={{ fontSize: '1.4rem', fontWeight: 700 }}>
                {promo.discount_type === 'percent' ? `${promo.rate}% OFF` : `$${promo.rate.toFixed(2)} OFF`}
              </div>

              <p style={{ margin: 0, fontSize: '0.86rem', color: 'var(--text-secondary)' }}>
                {promo.description}
              </p>

              <div
                style={{
                  display: 'flex',
                  justifyContent: 'space-between',
                  alignItems: 'center',
                  paddingTop: 10,
                  borderTop: '1px solid var(--border-subtle)',
                }}
              >
                <span className="tabular-nums" style={{ fontSize: '0.8rem', color: 'var(--text-muted)' }}>
                  Min ${promo.minSubtotal} &bull; {promo.usageCount} real uses
                </span>
                <button
                  type="button"
                  className="btn btn-secondary btn-sm"
                  onClick={() => void toggleActive(promo)}
                >
                  {promo.active ? 'Pause' : 'Activate'}
                </button>
              </div>
            </div>
          ))}
        </div>
      )}

      <Modal open={modalOpen} title="Create Promo Code" onClose={() => setModalOpen(false)}>
        <form onSubmit={(e) => void handleCreate(e)} style={{ display: 'grid', gap: 14 }}>
          <div className="field">
            <label className="field-label">Code</label>
            <input
              className="input"
              value={code}
              onChange={(e) => setCode(e.target.value)}
              placeholder="WATERFEST15"
              required
            />
          </div>
          <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr', gap: 12 }}>
            <div className="field">
              <label className="field-label">Discount (%)</label>
              <input
                type="number"
                className="input tabular-nums"
                value={rate}
                onChange={(e) => setRate(e.target.value)}
              />
            </div>
            <div className="field">
              <label className="field-label">Min Subtotal (USD)</label>
              <input
                type="number"
                className="input tabular-nums"
                value={minSubtotal}
                onChange={(e) => setMinSubtotal(e.target.value)}
              />
            </div>
          </div>
          <div className="field">
            <label className="field-label">Description</label>
            <input
              className="input"
              value={description}
              onChange={(e) => setDescription(e.target.value)}
              placeholder="Holiday promotion..."
            />
          </div>
          <div style={{ display: 'flex', justifyContent: 'flex-end', gap: 10 }}>
            <button type="button" className="btn btn-secondary" onClick={() => setModalOpen(false)}>
              Cancel
            </button>
            <button type="submit" className="btn btn-primary" disabled={saving}>
              {saving ? 'Saving...' : 'Save Promo'}
            </button>
          </div>
        </form>
      </Modal>
    </div>
  );
}
