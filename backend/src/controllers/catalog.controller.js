import { catalogCache } from '../utils/cache.js';

export async function loadAllCategories(db) {
  const cached = catalogCache.get('categories');
  if (cached) return cached;

  const snap = await db.collection('categories').get();
  const categories = snap.docs
    .map((doc) => ({ id: doc.id, ...doc.data() }))
    .sort((a, b) => (a.sortOrder ?? 999) - (b.sortOrder ?? 999));

  catalogCache.set('categories', categories);
  return categories;
}

export async function loadAllDishes(db) {
  const cached = catalogCache.get('dishes');
  if (cached) return cached;

  const snap = await db.collection('dishes').get();
  const dishes = snap.docs.map((doc) => ({ id: doc.id, ...doc.data() }));

  catalogCache.set('dishes', dishes);
  return dishes;
}

export async function getCategories(req, res, next) {
  try {
    const db = req.app.locals.getDb();
    const categories = await loadAllCategories(db);
    return res.status(200).json({ data: categories });
  } catch (err) {
    return next(err);
  }
}

export async function getDishes(req, res, next) {
  try {
    const db = req.app.locals.getDb();
    const allDishes = await loadAllDishes(db);

    const limit = Math.min(100, Math.max(1, Number(req.query.limit) || 50));
    const cursor = req.query.cursor ? String(req.query.cursor) : null;
    const categoryId = String(
      req.query.category_id || req.query.category || '',
    ).trim();
    const search = String(req.query.search || '').trim().toLowerCase();
    const featuredParam = req.query.featured;

    let filtered = allDishes;

    if (categoryId && categoryId !== 'all') {
      filtered = filtered.filter((d) => d.category_id === categoryId);
    }

    if (featuredParam !== undefined) {
      const wantFeatured = featuredParam === 'true' || featuredParam === true;
      filtered = filtered.filter((d) => Boolean(d.featured) === wantFeatured);
    }

    if (search) {
      filtered = filtered.filter((d) => {
        const name = String(d.name || '').toLowerCase();
        const nameKm = String(d.name_km || '').toLowerCase();
        const nameEn = String(d.name_en || '').toLowerCase();
        return (
          name.includes(search) ||
          nameKm.includes(search) ||
          nameEn.includes(search)
        );
      });
    }

    if (cursor) {
      const cursorIndex = filtered.findIndex((d) => d.id === cursor);
      if (cursorIndex >= 0) {
        filtered = filtered.slice(cursorIndex + 1);
      }
    }

    return res.status(200).json({ data: filtered.slice(0, limit) });
  } catch (err) {
    return next(err);
  }
}

export async function getDishById(req, res, next) {
  try {
    const db = req.app.locals.getDb();
    const id = String(req.params.id || '').trim();

    const cachedDishes = catalogCache.get('dishes');
    if (cachedDishes) {
      const found = cachedDishes.find((d) => d.id === id);
      if (found) return res.status(200).json({ data: found });
    }

    const doc = await db.collection('dishes').doc(id).get();
    if (!doc.exists) {
      return res.status(404).json({
        success: false,
        message: 'រកមិនឃើញមុខម្ហូបនេះទេ',
      });
    }

    return res.status(200).json({ data: { id: doc.id, ...doc.data() } });
  } catch (err) {
    return next(err);
  }
}
