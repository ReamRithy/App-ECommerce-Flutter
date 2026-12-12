import { useEffect, useMemo, useRef, useState, type ChangeEvent, type FormEvent } from 'react';
import { Edit3, Plus, Search, Star, Trash2, Upload } from 'lucide-react';
import { Modal } from '../components/ui/Modal';
import { EmptyState, ErrorState, TableSkeleton } from '../components/ui/StateViews';
import { useAuth } from '../context/AuthContext';
import { useToast } from '../context/ToastContext';
import { formatKHR, formatUSD } from '../data/mockData';
import {
  createDish,
  deleteDish,
  fetchCategories,
  fetchDishes,
  resolveDishImageUrl,
  updateDish,
  uploadDishImage,
} from '../services/api';
import type { Category, Dish } from '../types';

const EMPTY_FORM = {
  name_km: '',
  name_en: '',
  desc_km: '',
  desc_en: '',
  price: '4.50',
  category_id: 'specials',
  image: '',
  featured: true,
};

export function DishesPage() {
  const { hasRole } = useAuth();
  const [dishes, setDishes] = useState<Dish[]>([]);
  const [categories, setCategories] = useState<Category[]>([]);
  const [loading, setLoading] = useState(true);
  const [saving, setSaving] = useState(false);
  const [error, setError] = useState('');

  const [search, setSearch] = useState('');
  const [catFilter, setCatFilter] = useState('all');

  const [modalOpen, setModalOpen] = useState(false);
  const [editingDish, setEditingDish] = useState<Dish | null>(null);
  const [form, setForm] = useState(EMPTY_FORM);
  const [imageFile, setImageFile] = useState<File | null>(null);
  const [imagePreview, setImagePreview] = useState('');
  const [imageError, setImageError] = useState('');
  const imageInputRef = useRef<HTMLInputElement>(null);
  const [deleteTarget, setDeleteTarget] = useState<Dish | null>(null);

  const { pushToast } = useToast();

  const loadData = async () => {
    setLoading(true);
    setError('');
    try {
      const [dishItems, catItems] = await Promise.all([
        fetchDishes(),
        fetchCategories(),
      ]);
      setDishes(dishItems);
      setCategories(catItems);
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Failed to fetch menu catalog.');
    } finally {
      setLoading(false);
    }
  };

  useEffect(() => {
    void loadData();
  }, []);

  useEffect(() => {
    if (!imageFile) {
      setImagePreview('');
      return;
    }
    const url = URL.createObjectURL(imageFile);
    setImagePreview(url);
    return () => URL.revokeObjectURL(url);
  }, [imageFile]);

  const handleImageChange = (event: ChangeEvent<HTMLInputElement>) => {
    const file = event.target.files?.[0];
    event.target.value = '';
    if (!file) return;
    if (!['image/jpeg', 'image/png', 'image/webp', 'image/gif'].includes(file.type) || file.size === 0 || file.size > 5 * 1024 * 1024) {
      setImageError('Choose a JPG, PNG, WebP or GIF image up to 5 MB.');
      return;
    }
    setImageError('');
    setImageFile(file);
  };

  const categoryNameMap = useMemo(
    () => new Map(categories.map((c) => [c.id, c.name_en])),
    [categories],
  );

  const filtered = useMemo(() => {
    const q = search.trim().toLowerCase();
    return dishes.filter((d) => {
      if (catFilter !== 'all' && d.category_id !== catFilter) return false;
      if (!q) return true;
      return (
        d.name_km.toLowerCase().includes(q) ||
        d.name_en.toLowerCase().includes(q)
      );
    });
  }, [dishes, catFilter, search]);

  const openCreate = () => {
    setImageFile(null);
    setImageError('');
    setEditingDish(null);
    setForm({
      ...EMPTY_FORM,
      category_id: categories[0]?.id || 'specials',
    });
    setModalOpen(true);
  };

  const openEdit = (dish: Dish) => {
    setImageFile(null);
    setImageError('');
    setEditingDish(dish);
    setForm({
      name_km: dish.name_km,
      name_en: dish.name_en,
      desc_km: dish.desc_km || '',
      desc_en: dish.desc_en || '',
      price: String(dish.price),
      category_id: dish.category_id,
      image: dish.images?.[0] || EMPTY_FORM.image,
      featured: dish.featured,
    });
    setModalOpen(true);
  };

  const handleSave = async (e: FormEvent) => {
    e.preventDefault();
    const price = Math.max(0.5, Number(form.price) || 0);

    if (!form.name_km.trim() || !form.name_en.trim()) {
      pushToast({
        variant: 'error',
        title: 'Missing dish title',
        description: 'Please fill both Khmer and English dish names.',
      });
      return;
    }

    if (!imageFile && !form.image.trim()) {
      setImageError('Please choose an image from your device or enter an image URL.');
      return;
    }

    setSaving(true);
    try {
      const image = imageFile ? await uploadDishImage(imageFile) : form.image.trim();
      setForm((current) => ({ ...current, image }));
      setImageFile(null);
      if (editingDish) {
        const updated = await updateDish(editingDish.id, {
          name_km: form.name_km.trim(),
          name_en: form.name_en.trim(),
          desc_km: form.desc_km.trim(),
          desc_en: form.desc_en.trim(),
          price,
          category_id: form.category_id,
          images: [image],
          featured: form.featured,
        });
        setDishes((prev) =>
          prev.map((d) => (d.id === editingDish.id ? updated : d)),
        );
        pushToast({ variant: 'success', title: 'Dish updated in Firestore', description: updated.name_en });
      } else {
        const created = await createDish({
          name_km: form.name_km.trim(),
          name_en: form.name_en.trim(),
          desc_km: form.desc_km.trim(),
          desc_en: form.desc_en.trim(),
          price,
          category_id: form.category_id,
          images: [image],
          featured: form.featured,
        });
        setDishes((prev) => [created, ...prev]);
        pushToast({ variant: 'success', title: 'Dish saved to Firestore', description: created.name_en });
      }
      setModalOpen(false);
    } catch (err) {
      pushToast({
        variant: 'error',
        title: 'Save failed',
        description: err instanceof Error ? err.message : 'Unable to save dish',
      });
    } finally {
      setSaving(false);
    }
  };

  const confirmDelete = async () => {
    if (!deleteTarget) return;
    try {
      await deleteDish(deleteTarget.id);
      setDishes((prev) => prev.filter((d) => d.id !== deleteTarget.id));
      pushToast({
        variant: 'info',
        title: 'Dish deleted from Firestore',
        description: `${deleteTarget.name_en} removed.`,
      });
      setDeleteTarget(null);
    } catch (err) {
      pushToast({
        variant: 'error',
        title: 'Delete failed',
        description: err instanceof Error ? err.message : 'Unable to delete dish',
      });
    }
  };

  return (
    <div style={{ display: 'grid', gap: 20 }}>
      <div
        style={{
          display: 'flex',
          flexWrap: 'wrap',
          justifyContent: 'space-between',
          alignItems: 'center',
          gap: 12,
        }}
      >
        <div>
          <h1 className="page-title">Dishes &amp; Menu Catalog</h1>
          <p className="page-subtitle">
            Synced live with Cloud Firestore /api/dishes &amp; /api/admin/dishes
          </p>
        </div>

        <button type="button" className="btn btn-primary" onClick={openCreate}>
          <Plus size={16} />
          Add New Dish
        </button>
      </div>

      {/* Filters */}
      <div
        className="card"
        style={{
          padding: 14,
          display: 'flex',
          flexWrap: 'wrap',
          gap: 12,
          alignItems: 'center',
          justifyContent: 'space-between',
        }}
      >
        <div style={{ position: 'relative', flex: '1 1 260px', maxWidth: 360 }}>
          <Search
            size={16}
            style={{
              position: 'absolute',
              left: 12,
              top: '50%',
              transform: 'translateY(-50%)',
              color: 'var(--text-muted)',
            }}
          />
          <input
            type="text"
            className="input"
            style={{ paddingLeft: 36, minHeight: 38 }}
            placeholder="Search Khmer or English dish name..."
            value={search}
            onChange={(e) => setSearch(e.target.value)}
          />
        </div>

        <select
          className="select"
          style={{ width: 'auto', minWidth: 200, minHeight: 38 }}
          value={catFilter}
          onChange={(e) => setCatFilter(e.target.value)}
          aria-label="Filter by category"
        >
          <option value="all">All Categories</option>
          {categories.map((c) => (
            <option key={c.id} value={c.id}>
              {c.name_km} ({c.name_en})
            </option>
          ))}
        </select>
      </div>

      {loading ? (
        <TableSkeleton rows={6} />
      ) : error ? (
        <ErrorState message={error} onRetry={() => void loadData()} />
      ) : filtered.length === 0 ? (
        <EmptyState
          title="No dishes match your filter"
          description="Try resetting your category filter or create a new dish."
          action={
            <button type="button" className="btn btn-primary" onClick={openCreate}>
              <Plus size={16} />
              Create Dish
            </button>
          }
        />
      ) : (
        <div className="table-wrapper">
          <table className="data-table">
            <thead>
              <tr>
                <th>Dish</th>
                <th>Category</th>
                <th>Price (USD / KHR)</th>
                <th>Rating</th>
                <th style={{ textAlign: 'right' }}>Actions</th>
              </tr>
            </thead>
            <tbody>
              {filtered.map((dish) => (
                <tr key={dish.id}>
                  <td>
                    <div style={{ display: 'flex', alignItems: 'center', gap: 12 }}>
                      <img
                        src={dish.images?.[0] ? resolveDishImageUrl(dish.images[0]) : undefined}
                        alt={dish.name_en}
                        style={{
                          width: 48,
                          height: 48,
                          borderRadius: 10,
                          objectFit: 'cover',
                          background: 'var(--bg-surface-subtle)',
                          flexShrink: 0,
                        }}
                      />
                      <div>
                        <div style={{ fontWeight: 600 }}>
                          {dish.name_km}{' '}
                          {dish.featured && (
                            <span className="badge badge-accent" style={{ marginLeft: 4 }}>
                              Featured
                            </span>
                          )}
                        </div>
                        <div style={{ fontSize: '0.8rem', color: 'var(--text-muted)' }}>
                          {dish.name_en}
                        </div>
                      </div>
                    </div>
                  </td>
                  <td>
                    <span className="badge badge-neutral">
                      {categoryNameMap.get(dish.category_id) || dish.category_id}
                    </span>
                  </td>
                  <td className="tabular-nums">
                    <div style={{ fontWeight: 600 }}>{formatUSD(dish.price)}</div>
                    <div style={{ fontSize: '0.76rem', color: 'var(--text-muted)' }}>
                      {formatKHR(dish.price)}
                    </div>
                  </td>
                  <td className="tabular-nums">
                    <span style={{ display: 'inline-flex', alignItems: 'center', gap: 4 }}>
                      <Star size={14} fill="currentColor" style={{ color: '#D97706' }} />
                      {(dish.rating ?? 5).toFixed(1)} ({dish.review_count ?? 0})
                    </span>
                  </td>
                  <td style={{ textAlign: 'right' }}>
                    <div style={{ display: 'inline-flex', gap: 6 }}>
                      <button
                        type="button"
                        className="btn btn-secondary btn-sm"
                        onClick={() => openEdit(dish)}
                      >
                        <Edit3 size={14} />
                        Edit
                      </button>
                      {hasRole(['super_admin', 'manager']) && (
                        <button
                          type="button"
                          className="btn btn-danger btn-sm"
                          aria-label={`Delete ${dish.name_en}`}
                          onClick={() => setDeleteTarget(dish)}
                        >
                          <Trash2 size={14} />
                        </button>
                      )}
                    </div>
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      )}

      {/* Create / Edit Modal */}
      <Modal
        open={modalOpen}
        title={editingDish ? 'Edit Dish' : 'Add New Dish'}
        subtitle="Changes write directly to Firestore & refresh the Flutter storefront"
        onClose={() => { if (!saving) setModalOpen(false); }}
      >
        <form onSubmit={(e) => void handleSave(e)} style={{ display: 'grid', gap: 14 }}>
          <fieldset disabled={saving} style={{ border: 0, padding: 0, margin: 0, minWidth: 0, display: 'grid', gap: 14 }}>
            <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr', gap: 12 }}>
              <div className="field">
                <label className="field-label">Khmer Name</label>
                <input
                  className="input"
                  value={form.name_km}
                  onChange={(e) => setForm({ ...form, name_km: e.target.value })}
                  placeholder="ឧ. អាម៉ុកត្រី"
                />
              </div>
              <div className="field">
                <label className="field-label">English Name</label>
                <input
                  className="input"
                  value={form.name_en}
                  onChange={(e) => setForm({ ...form, name_en: e.target.value })}
                  placeholder="e.g. Fish Amok"
                />
              </div>
            </div>

            <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr', gap: 12 }}>
              <div className="field">
                <label className="field-label">Price (USD)</label>
                <input
                  type="number"
                  step="0.05"
                  min="0.1"
                  className="input tabular-nums"
                  value={form.price}
                  onChange={(e) => setForm({ ...form, price: e.target.value })}
                />
                <span className="field-hint tabular-nums">
                  {formatKHR(Number(form.price) || 0)}
                </span>
              </div>
              <div className="field">
                <label className="field-label">Category</label>
                <select
                  className="select"
                  value={form.category_id}
                  onChange={(e) => setForm({ ...form, category_id: e.target.value })}
                >
                  {categories.map((c) => (
                    <option key={c.id} value={c.id}>
                      {c.name_en}
                    </option>
                  ))}
                </select>
              </div>
            </div>

            <div className="field">
              <label className="field-label" htmlFor="dish-image-file">Dish Image</label>
              <div style={{ display: 'flex', flexWrap: 'wrap', alignItems: 'center', gap: 12 }}>
                {imagePreview && (
                  <img src={imagePreview} alt="Selected dish preview" style={{ width: 84, height: 84, objectFit: 'cover', borderRadius: 10 }} />
                )}
                <div style={{ display: 'grid', gap: 6, minWidth: 0 }}>
                  <input
                    id="dish-image-file"
                    ref={imageInputRef}
                    type="file"
                    accept="image/jpeg,image/png,image/webp,image/gif"
                    hidden
                    onChange={handleImageChange}
                  />
                  <button type="button" className="btn btn-secondary" onClick={() => imageInputRef.current?.click()}>
                    <Upload size={16} />
                    {imageFile ? 'Change Image' : 'Choose from Device'}
                  </button>
                  <span className="field-hint">JPG, PNG, WebP or GIF · Maximum 5 MB</span>
                </div>
              </div>
              {imageFile && (
                <div style={{ display: 'flex', alignItems: 'center', gap: 8, minWidth: 0 }}>
                  <span className="field-hint" style={{ overflowWrap: 'anywhere' }}>{imageFile.name}</span>
                  <button type="button" className="btn btn-ghost btn-sm" onClick={() => { setImageFile(null); setImageError(''); }}>Remove</button>
                </div>
              )}
              {imageError && <span role="alert">{imageError}</span>}
              <label className="field-label" htmlFor="dish-image-url" style={{ marginTop: 8 }}>Or use Image URL</label>
              <input
                id="dish-image-url"
                className="input"
                placeholder="Paste an image URL"
                value={form.image}
                disabled={Boolean(imageFile) || saving}
                onChange={(e) => { setForm({ ...form, image: e.target.value }); setImageError(''); }}
              />
            </div>

            <label style={{ display: 'flex', alignItems: 'center', gap: 8, cursor: 'pointer' }}>
              <input
                type="checkbox"
                checked={form.featured}
                onChange={(e) => setForm({ ...form, featured: e.target.checked })}
              />
              Feature on restaurant home screen
            </label>

            <div style={{ display: 'flex', justifyContent: 'flex-end', gap: 10, marginTop: 8 }}>
              <button type="button" className="btn btn-secondary" onClick={() => setModalOpen(false)}>
                Cancel
              </button>
              <button type="submit" className="btn btn-primary" disabled={saving}>
                {saving ? 'Saving...' : editingDish ? 'Save Changes' : 'Create Dish'}
              </button>
            </div>
          </fieldset>
        </form>
      </Modal>

      {/* Delete Confirm Modal */}
      <Modal
        open={Boolean(deleteTarget)}
        title="Delete Dish?"
        subtitle={`Are you sure you want to remove "${deleteTarget?.name_en}" from Firestore?`}
        onClose={() => setDeleteTarget(null)}
      >
        <div style={{ display: 'flex', justifyContent: 'flex-end', gap: 10 }}>
          <button type="button" className="btn btn-secondary" onClick={() => setDeleteTarget(null)}>
            Cancel
          </button>
          <button type="button" className="btn btn-danger" onClick={() => void confirmDelete()}>
            Delete Dish
          </button>
        </div>
      </Modal>
    </div>
  );
}
