import { useEffect, useState, type FormEvent } from 'react';
import { FolderKanban, Plus, Trash2 } from 'lucide-react';
import { Modal } from '../components/ui/Modal';
import { ErrorState, TableSkeleton } from '../components/ui/StateViews';
import { useAuth } from '../context/AuthContext';
import { useToast } from '../context/ToastContext';
import { createCategory, deleteCategory, fetchCategories } from '../services/api';
import type { Category } from '../types';

export function CategoriesPage() {
  const { hasRole } = useAuth();
  const [categories, setCategories] = useState<Category[]>([]);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState('');
  const [modalOpen, setModalOpen] = useState(false);
  const [nameKm, setNameKm] = useState('');
  const [nameEn, setNameEn] = useState('');
  const [saving, setSaving] = useState(false);
  const { pushToast } = useToast();

  const load = async () => {
    setLoading(true);
    setError('');
    try {
      const items = await fetchCategories();
      setCategories(items);
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Failed to load categories');
    } finally {
      setLoading(false);
    }
  };

  useEffect(() => {
    void load();
  }, []);

  const handleAdd = async (e: FormEvent) => {
    e.preventDefault();
    if (!nameKm.trim() || !nameEn.trim()) return;
    setSaving(true);
    try {
      const created = await createCategory({
        name_km: nameKm.trim(),
        name_en: nameEn.trim(),
      });
      setCategories((prev) => [...prev, created]);
      pushToast({ variant: 'success', title: 'Category saved to Firestore', description: created.name_en });
      setNameKm('');
      setNameEn('');
      setModalOpen(false);
    } catch (err) {
      pushToast({
        variant: 'error',
        title: 'Create failed',
        description: err instanceof Error ? err.message : 'Unable to create category',
      });
    } finally {
      setSaving(false);
    }
  };

  const handleDelete = async (cat: Category) => {
    try {
      await deleteCategory(cat.id);
      setCategories((prev) => prev.filter((c) => c.id !== cat.id));
      pushToast({ variant: 'info', title: 'Category removed', description: cat.name_en });
    } catch (err) {
      pushToast({
        variant: 'error',
        title: 'Delete failed',
        description: err instanceof Error ? err.message : 'Unable to delete category',
      });
    }
  };

  return (
    <div style={{ display: 'grid', gap: 20 }}>
      <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', gap: 12 }}>
        <div>
          <h1 className="page-title">Categories</h1>
          <p className="page-subtitle">Live Firestore menu collections synced with the Flutter storefront</p>
        </div>
        <button type="button" className="btn btn-primary" onClick={() => setModalOpen(true)}>
          <Plus size={16} />
          New Category
        </button>
      </div>

      {loading ? (
        <TableSkeleton rows={5} />
      ) : error ? (
        <ErrorState message={error} onRetry={() => void load()} />
      ) : (
        <div className="bento-grid">
          {categories.map((cat) => (
            <div
              key={cat.id}
              className="card card-interactive col-span-4"
              style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between', gap: 12 }}
            >
              <div style={{ display: 'flex', alignItems: 'center', gap: 12, minWidth: 0 }}>
                <div
                  style={{
                    width: 42,
                    height: 42,
                    borderRadius: 12,
                    background: 'var(--accent-primary-subtle)',
                    color: 'var(--accent-primary)',
                    display: 'grid',
                    placeItems: 'center',
                    flexShrink: 0,
                  }}
                >
                  <FolderKanban size={18} />
                </div>
                <div style={{ minWidth: 0 }}>
                  <div style={{ fontWeight: 700 }}>{cat.name_km}</div>
                  <div style={{ fontSize: '0.84rem', color: 'var(--text-secondary)' }}>
                    {cat.name_en}
                  </div>
                </div>
              </div>
              <div style={{ display: 'flex', alignItems: 'center', gap: 6 }}>
                <span className="badge badge-neutral tabular-nums">
                  {cat.products_count ?? 0}
                </span>
                {hasRole(['super_admin', 'manager']) && (
                  <button
                    type="button"
                    className="btn btn-ghost btn-icon"
                    style={{ width: 32, height: 32, color: 'var(--text-muted)' }}
                    aria-label={`Delete ${cat.name_en}`}
                    onClick={() => void handleDelete(cat)}
                  >
                    <Trash2 size={14} />
                  </button>
                )}
              </div>
            </div>
          ))}
        </div>
      )}

      <Modal open={modalOpen} title="Add Category" onClose={() => setModalOpen(false)}>
        <form onSubmit={(e) => void handleAdd(e)} style={{ display: 'grid', gap: 14 }}>
          <div className="field">
            <label className="field-label">Khmer Name</label>
            <input
              className="input"
              value={nameKm}
              onChange={(e) => setNameKm(e.target.value)}
              placeholder="ឧ. បង្អែមខ្មែរ"
              required
            />
          </div>
          <div className="field">
            <label className="field-label">English Name</label>
            <input
              className="input"
              value={nameEn}
              onChange={(e) => setNameEn(e.target.value)}
              placeholder="e.g. Khmer Desserts"
              required
            />
          </div>
          <div style={{ display: 'flex', justifyContent: 'flex-end', gap: 10 }}>
            <button type="button" className="btn btn-secondary" onClick={() => setModalOpen(false)}>
              Cancel
            </button>
            <button type="submit" className="btn btn-primary" disabled={saving}>
              {saving ? 'Saving...' : 'Create Category'}
            </button>
          </div>
        </form>
      </Modal>
    </div>
  );
}
