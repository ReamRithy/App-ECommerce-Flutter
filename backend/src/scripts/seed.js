import bcrypt from 'bcryptjs';
import { getDb } from '../config/firebase.js';

const CATEGORIES = [
  { id: 'specials', name_km: 'មុខម្ហូបពិសេស', name_en: 'Chef Specials', icon: 'sparkles', products_count: 4, sortOrder: 1 },
  { id: 'duck-goose', name_km: 'ទា និង ក្ងាន', name_en: 'Duck & Poultry', icon: 'utensils', products_count: 1, sortOrder: 2 },
  { id: 'chicken', name_km: 'មាន់ស្រែ', name_en: 'Chicken', icon: 'drumstick', products_count: 1, sortOrder: 3 },
  { id: 'pork', name_km: 'សាច់ជ្រូក', name_en: 'Pork', icon: 'utensils', products_count: 1, sortOrder: 4 },
  { id: 'beef', name_km: 'សាច់គោ', name_en: 'Beef', icon: 'flame', products_count: 1, sortOrder: 5 },
  { id: 'eel-frog', name_km: 'អន្ទង់ និង កង្កែប', name_en: 'Eel & Frog', icon: 'fish', products_count: 2, sortOrder: 6 },
  { id: 'fish-crab', name_km: 'ត្រី និង ក្តាម', name_en: 'Fish & Crab', icon: 'fish', products_count: 1, sortOrder: 7 },
  { id: 'seafood', name_km: 'គ្រឿងសមុទ្រ', name_en: 'Seafood', icon: 'shrimp', products_count: 1, sortOrder: 8 },
  { id: 'soups', name_km: 'សម្ល និង ស៊ុប', name_en: 'Soups', icon: 'soup', products_count: 1, sortOrder: 9 },
  { id: 'beverages', name_km: 'ភេសជ្ជៈ', name_en: 'Beverages', icon: 'coffee', products_count: 1, sortOrder: 10 },
];

const DISHES = [
  {
    id: 'cmt1krpbt00180aj7e18d2xp6',
    name: 'កង្កែបចំបើងពិសេស',
    name_km: 'កង្កែបចំបើងពិសេស',
    name_en: 'Special Fried Straw Frog Legs',
    description: 'ម្ហូបឆ្ងាញ់ប្រចាំហាងភូមិយើង រសជាតិដើមបែបខ្មែរពិតៗ។',
    desc_km: 'ម្ហូបឆ្ងាញ់ប្រចាំហាងភូមិយើង រសជាតិដើមបែបខ្មែរពិតៗ។',
    desc_en: 'Authentic Cambodian dish made fresh daily with traditional local seasoning.',
    price: 4.5,
    stock: 45,
    images: ['https://images.unsplash.com/photo-1544025162-d76694265947?auto=format&fit=crop&w=700&q=80'],
    category_id: 'specials',
    featured: true,
    rating: 5.0,
    review_count: 35,
  },
  {
    id: 'cmst1x5c200060akgz6pjzvxr',
    name: 'ឡាបសាច់មាន់ពិសេស',
    name_km: 'ឡាបសាច់មាន់ពិសេស',
    name_en: 'Special Minced Chicken Larb',
    description: 'ឡាបសាច់មាន់ស្រែរសជាតិជូរហិរឈ្ងុយជីរ។',
    desc_km: 'ឡាបសាច់មាន់ស្រែរសជាតិជូរហិរឈ្ងុយជីរ។',
    desc_en: 'Fresh minced village chicken salad with herbs and roasted rice powder.',
    price: 4.3,
    stock: 30,
    images: ['https://images.unsplash.com/photo-1546069901-ba9599a7e63c?auto=format&fit=crop&w=700&q=80'],
    category_id: 'specials',
    featured: true,
    rating: 5.0,
    review_count: 28,
  },
  {
    id: 'cmt1kjgux000409koqhepcykd',
    name: 'ឡាបសាច់ទាពិសេស',
    name_km: 'ឡាបសាច់ទាពិសេស',
    name_en: 'Special Duck Larb Salad',
    description: 'សាច់ទាស្រស់ហាន់ស្ដើងៗ លាយគ្រឿងទេសខ្មែរ។',
    desc_km: 'សាច់ទាស្រស់ហាន់ស្ដើងៗ លាយគ្រឿងទេសខ្មែរ។',
    desc_en: 'Tender minced duck salad tossed with Kampot lime and aromatic herbs.',
    price: 4.3,
    stock: 25,
    images: ['https://images.unsplash.com/photo-1555939594-58d7cb561ad1?auto=format&fit=crop&w=700&q=80'],
    category_id: 'duck-goose',
    featured: true,
    rating: 4.8,
    review_count: 29,
  },
  {
    id: 'cmtuypwop00020agm2ef3d0yx',
    name: 'កង្កែបបំពងអំបិលម្ទេស',
    name_km: 'កង្កែបបំពងអំបិលម្ទេស',
    name_en: 'Crispy Frog Legs with Chili Salt',
    description: 'កង្កែបស្រស់បំពងស្រួយ ជាមួយអំបិលម្រេចកំពត និងម្ទេសហិរឈ្ងុយ។',
    desc_km: 'កង្កែបស្រស់បំពងស្រួយ ជាមួយអំបិលម្រេចកំពត និងម្ទេសហិរឈ្ងុយ។',
    desc_en: 'Crispy deep-fried fresh frog legs tossed in Kampot pepper & chili salt.',
    price: 4.5,
    stock: 35,
    images: ['https://images.unsplash.com/photo-1565299624946-b28f40a0ae38?auto=format&fit=crop&w=700&q=80'],
    category_id: 'specials',
    featured: true,
    rating: 4.9,
    review_count: 42,
  },
  {
    id: 'clyd2ywom000c3m93rjfp38ql',
    name: 'ឆាអន្ទង់ម្ទេសខ្ទឹមជ្រក់',
    name_km: 'ឆាអន្ទង់ម្ទេសខ្ទឹមជ្រក់',
    name_en: 'Stir-Fried Eel with Chili & Pickled Garlic',
    description: 'អន្ទង់ទន្លេស្រស់ឆាជាមួយខ្ទឹមជ្រក់ និងម្ទេសក្រៀមហិរឈ្ងុយឆ្ងាញ់។',
    desc_km: 'អន្ទង់ទន្លេស្រស់ឆាជាមួយខ្ទឹមជ្រក់ និងម្ទេសក្រៀមហិរឈ្ងុយឆ្ងាញ់។',
    desc_en: 'Freshwater eel wok-tossed with pickled garlic and aromatic chili.',
    price: 4.9,
    stock: 20,
    images: ['https://images.unsplash.com/photo-1504674900247-0877df9cc836?auto=format&fit=crop&w=700&q=80'],
    category_id: 'eel-frog',
    featured: true,
    rating: 4.9,
    review_count: 64,
  },
  {
    id: 'py_dish_chicken_01',
    name: 'មាន់ដុតទឹកឃ្មុំ',
    name_km: 'មាន់ដុតទឹកឃ្មុំ',
    name_en: 'Honey Roasted Free-Range Chicken',
    description: 'មាន់ស្រែដុតទឹកឃ្មុំព្រៃ ស្បែកស្រួយ សាច់ទន់ឈ្ងុយ។',
    desc_km: 'មាន់ស្រែដុតទឹកឃ្មុំព្រៃ ស្បែកស្រួយ សាច់ទន់ឈ្ងុយ។',
    desc_en: 'Free-range chicken glazed with wild Cambodian honey and lemongrass.',
    price: 7.5,
    stock: 18,
    images: ['https://images.unsplash.com/photo-1598103442097-8b74394b95c6?auto=format&fit=crop&w=700&q=80'],
    category_id: 'chicken',
    featured: false,
    rating: 4.8,
    review_count: 21,
  },
  {
    id: 'py_dish_beef_01',
    name: 'ឡុកឡាក់សាច់គោ',
    name_km: 'ឡុកឡាក់សាច់គោ',
    name_en: 'Cambodian Beef Lok Lak',
    description: 'សាច់គោផុយឆាទឹកប្រេងខ្យង ជាមួយទឹកម្រេចកំពតក្រូចឆ្មារ។',
    desc_km: 'សាច់គោផុយឆាទឹកប្រេងខ្យង ជាមួយទឹកម្រេចកំពតក្រូចឆ្មារ។',
    desc_en: 'Wok-seared cubed beef served with Kampot pepper lime dipping sauce.',
    price: 5.5,
    stock: 40,
    images: ['https://images.unsplash.com/photo-1544025162-d76694265947?auto=format&fit=crop&w=700&q=80'],
    category_id: 'beef',
    featured: true,
    rating: 4.9,
    review_count: 52,
  },
  {
    id: 'py_dish_soup_01',
    name: 'សម្លម្ជូរគ្រឿងសាច់គោ',
    name_km: 'សម្លម្ជូរគ្រឿងសាច់គោ',
    name_en: 'Khmer Lemongrass Beef Sour Soup',
    description: 'សម្លម្ជូរគ្រឿងបែបបុរាណ រសជាតិជូរប្រៃផ្អែមឈ្ងុយកន្ទ្រោប។',
    desc_km: 'សម្លម្ជូរគ្រឿងបែបបុរាណ រសជាតិជូរប្រៃផ្អែមឈ្ងុយកន្ទ្រោប។',
    desc_en: 'Traditional Khmer sour soup with aromatic kroeung paste and beef.',
    price: 5.0,
    stock: 25,
    images: ['https://images.unsplash.com/photo-1547592166-23ac45744acd?auto=format&fit=crop&w=700&q=80'],
    category_id: 'soups',
    featured: false,
    rating: 4.7,
    review_count: 19,
  },
  {
    id: 'py_dish_drink_01',
    name: 'តែបៃតងទឹកដោះគោទឹកកក',
    name_km: 'តែបៃតងទឹកដោះគោទឹកកក',
    name_en: 'Iced Khmer Milk Green Tea',
    description: 'តែបៃតងឈ្ងុយឆ្ងាញ់ ផ្អែមល្មមត្រជាក់ចិត្ត។',
    desc_km: 'តែបៃតងឈ្ងុយឆ្ងាញ់ ផ្អែមល្មមត្រជាក់ចិត្ត។',
    desc_en: 'Creamy iced green tea brewed fresh to order.',
    price: 1.75,
    stock: 80,
    images: ['https://images.unsplash.com/photo-1556679343-c7306c1976bc?auto=format&fit=crop&w=700&q=80'],
    category_id: 'beverages',
    featured: false,
    rating: 4.8,
    review_count: 30,
  },
];

const PROMOS = [
  { code: 'PHUM10', discount_type: 'percentage', rate: 10, minSubtotal: 0, active: true },
  { code: 'KHMER20', discount_type: 'percentage', rate: 20, minSubtotal: 5, active: true },
  { code: 'FREESHIP', discount_type: 'fixed', rate: 3, minSubtotal: 0, active: true },
];

async function seed() {
  const db = getDb();
  const batch = db.batch();
  const now = new Date().toISOString();

  for (const cat of CATEGORIES) {
    batch.set(db.collection('categories').doc(cat.id), cat, { merge: true });
  }

  for (const dish of DISHES) {
    batch.set(
      db.collection('dishes').doc(dish.id),
      { ...dish, createdAt: now },
      { merge: true },
    );
  }

  for (const promo of PROMOS) {
    batch.set(db.collection('promos').doc(promo.code), promo, { merge: true });
  }

  const defaultHash = await bcrypt.hash('Password123!', 10);
  const ADMIN_USERS = [
    {
      id: 'usr-01',
      name: 'HIM Lihour',
      email: 'admin@phumyeung.kh',
      role: 'super_admin',
      phone: '+855 12 889 900',
      passwordHash: defaultHash,
      status: 'active',
      tokenVersion: 1,
      failedLoginAttempts: 0,
      lockedUntil: null,
      lastActiveAt: now,
    },
    {
      id: 'usr-02',
      name: 'VUTH Vatana',
      email: 'manager@phumyeung.kh',
      role: 'manager',
      phone: '+855 17 554 221',
      passwordHash: defaultHash,
      status: 'active',
      tokenVersion: 1,
      failedLoginAttempts: 0,
      lockedUntil: null,
      lastActiveAt: now,
    },
    {
      id: 'usr-03',
      name: 'LORN Sovannarorth',
      email: 'staff@phumyeung.kh',
      role: 'staff',
      phone: '+855 96 332 118',
      passwordHash: defaultHash,
      status: 'active',
      tokenVersion: 1,
      failedLoginAttempts: 0,
      lockedUntil: null,
      lastActiveAt: now,
    },
  ];

  for (const adminUser of ADMIN_USERS) {
    batch.set(db.collection('admin_users').doc(adminUser.id), adminUser, {
      merge: true,
    });
  }

  batch.set(
    db.collection('settings').doc('store'),
    {
      storeName: 'ភោជនីយដ្ឋាន ភូមិយើង (Phum Yeung)',
      exchangeRateKhr: 4100,
      khqrAccount: 'phum_yeung@aclb',
      merchantName: 'Phum Yeung Restaurant',
    },
    { merge: true },
  );

  await batch.commit();
  console.log(
    `Seeded ${CATEGORIES.length} categories, ${DISHES.length} dishes, ${PROMOS.length} promos, and ${ADMIN_USERS.length} admin users to Firestore.`,
  );
  process.exit(0);
}

seed().catch((err) => {
  console.error('Seed failed:', err);
  process.exit(1);
});
