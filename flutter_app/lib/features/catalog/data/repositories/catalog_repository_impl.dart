import '../../domain/entities/category.dart';
import '../../domain/entities/product.dart';
import '../../domain/repositories/catalog_repository.dart';
import '../datasources/catalog_remote_datasource.dart';

class CatalogRepositoryImpl implements CatalogRepository {
  final CatalogRemoteDataSource remoteDataSource;

  CatalogRepositoryImpl(this.remoteDataSource);

  static const Duration _cacheTtl = Duration(minutes: 5);

  List<Product>? _cachedAllProducts;
  DateTime? _allProductsFetchedAt;
  Future<List<Product>>? _inFlightAllProducts;

  List<Category>? _cachedCategories;
  DateTime? _categoriesFetchedAt;
  Future<List<Category>>? _inFlightCategories;

  final Map<String, Product> _cachedProductById = {};

  bool _isFresh(DateTime? fetchedAt) =>
      fetchedAt != null && DateTime.now().difference(fetchedAt) < _cacheTtl;

  @override
  void clearCache() {
    _cachedAllProducts = null;
    _allProductsFetchedAt = null;
    _cachedCategories = null;
    _categoriesFetchedAt = null;
    _cachedProductById.clear();
  }

  List<Product> _filterProducts(
    List<Product> source, {
    int limit = 50,
    String? categoryId,
    String? search,
    bool? featured,
  }) {
    Iterable<Product> result = source;
    if (categoryId != null && categoryId.isNotEmpty && categoryId != 'all') {
      result = result.where((p) => p.categoryId == categoryId);
    }
    if (search != null && search.isNotEmpty) {
      final q = search.toLowerCase();
      result = result.where(
        (p) =>
            p.name.toLowerCase().contains(q) ||
            p.nameKm.toLowerCase().contains(q) ||
            p.nameEn.toLowerCase().contains(q),
      );
    }
    if (featured != null) {
      final featuredMatches = result.where((p) => p.isFeatured == featured);
      if (featuredMatches.isNotEmpty) {
        result = featuredMatches;
      }
    }
    return result.take(limit).toList();
  }

  static final List<Category> _defaultCategories = [
    const Category(id: 'all', nameKm: 'ទាំងអស់', nameEn: 'All Dishes', icon: 'utensils'),
    const Category(id: 'specials', nameKm: 'មុខម្ហូបពិសេស', nameEn: 'Chef Specials', icon: 'sparkles'),
    const Category(id: 'duck-goose', nameKm: 'ទា និង ក្ងាន', nameEn: 'Duck & Poultry', icon: 'utensils'),
    const Category(id: 'chicken', nameKm: 'មាន់ស្រែ', nameEn: 'Chicken', icon: 'drumstick'),
    const Category(id: 'pork', nameKm: 'សាច់ជ្រូក', nameEn: 'Pork', icon: 'utensils'),
    const Category(id: 'beef', nameKm: 'សាច់គោ', nameEn: 'Beef', icon: 'flame'),
    const Category(id: 'eel-frog', nameKm: 'អន្ទង់ និង កង្កែប', nameEn: 'Eel & Frog', icon: 'fish'),
    const Category(id: 'fish-crab', nameKm: 'ត្រី និង ក្តាម', nameEn: 'Fish & Crab', icon: 'fish'),
    const Category(id: 'seafood', nameKm: 'គ្រឿងសមុទ្រ', nameEn: 'Seafood', icon: 'shrimp'),
    const Category(id: 'soups', nameKm: 'សម្ល និង ស៊ុប', nameEn: 'Soups', icon: 'soup'),
    const Category(id: 'beverages', nameKm: 'ភេសជ្ជៈ', nameEn: 'Beverages', icon: 'coffee'),
  ];

  static final List<Product> _mockFallbackDishes = [
    const Product(
      id: 'cmt1krpbt00180aj7e18d2xp6',
      name: 'កង្កែបចំបើងពិសេស',
      nameKm: 'កង្កែបចំបើងពិសេស',
      nameEn: 'Special Fried Straw Frog Legs',
      description: 'ម្ហូបឆ្ងាញ់ប្រចាំហាងភូមិយើង រសជាតិដើមបែបខ្មែរពិតៗ។',
      descKm: 'ម្ហូបឆ្ងាញ់ប្រចាំហាងភូមិយើង រសជាតិដើមបែបខ្មែរពិតៗ។',
      descEn: 'Authentic Cambodian dish made fresh daily with traditional local seasoning.',
      price: 4.50,
      stock: 45,
      images: ['/images/foods/cmt1krpbt00180aj7e18d2xp6.jpg'],
      categoryId: 'specials',
      spiceLevel: 'mild',
      isFeatured: true,
      rating: 5.0,
      reviewCount: 35,
    ),
    const Product(
      id: 'cmst1x5c200060akgz6pjzvxr',
      name: 'ឡាបសាច់មាន់ពិសេស',
      nameKm: 'ឡាបសាច់មាន់ពិសេស',
      nameEn: 'Special Minced Chicken Larb',
      description: 'ម្ហូបឆ្ងាញ់ប្រចាំហាងភូមិយើង រសជាតិដើមបែបខ្មែរពិតៗ។',
      descKm: 'ម្ហូបឆ្ងាញ់ប្រចាំហាងភូមិយើង រសជាតិដើមបែបខ្មែរពិតៗ។',
      descEn: 'Authentic Cambodian dish made fresh daily with traditional local seasoning.',
      price: 4.30,
      stock: 30,
      images: ['/images/foods/cmst1x5c200060akgz6pjzvxr.jpg'],
      categoryId: 'specials',
      spiceLevel: 'mild',
      isFeatured: true,
      rating: 5.0,
      reviewCount: 28,
    ),
    const Product(
      id: 'cmt1kjgux000409koqhepcykd',
      name: 'ឡាបសាច់ទាពិសេស',
      nameKm: 'ឡាបសាច់ទាពិសេស',
      nameEn: 'Special Duck Larb Salad',
      description: 'ម្ហូបឆ្ងាញ់ប្រចាំហាងភូមិយើង រសជាតិដើមបែបខ្មែរពិតៗ។',
      descKm: 'ម្ហូបឆ្ងាញ់ប្រចាំហាងភូមិយើង រសជាតិដើមបែបខ្មែរពិតៗ។',
      descEn: 'Authentic Cambodian dish made fresh daily with traditional local seasoning.',
      price: 4.30,
      stock: 25,
      images: ['/images/foods/cmt1kjgux000409koqhepcykd.jpg'],
      categoryId: 'duck-goose',
      spiceLevel: 'mild',
      isFeatured: true,
      rating: 4.8,
      reviewCount: 29,
    ),
    const Product(
      id: 'cmtuypwop00020agm2ef3d0yx',
      name: 'កង្កែបបំពងអំបិលម្ទេស',
      nameKm: 'កង្កែបបំពងអំបិលម្ទេស',
      nameEn: 'Crispy Frog Legs with Chili Salt',
      description: 'កង្កែបស្រស់បំពងស្រួយ ជាមួយអំបិលម្រេចកំពត និងម្ទេសហិរឈ្ងុយ។',
      descKm: 'កង្កែបស្រស់បំពងស្រួយ ជាមួយអំបិលម្រេចកំពត និងម្ទេសហិរឈ្ងុយ។',
      descEn: 'Crispy deep-fried fresh frog legs tossed in Kampot pepper & chili salt.',
      price: 4.50,
      stock: 35,
      images: ['/images/foods/cmtuypwop00020agm2ef3d0yx.jpg'],
      categoryId: 'specials',
      spiceLevel: 'hot',
      isFeatured: true,
      rating: 4.9,
      reviewCount: 42,
    ),
    const Product(
      id: 'clyd2ywom000c3m93rjfp38ql',
      name: 'ឆាអន្ទង់ម្ទេសខ្ទឹមជ្រក់',
      nameKm: 'ឆាអន្ទង់ម្ទេសខ្ទឹមជ្រក់',
      nameEn: 'Stir-Fried Eel with Chili & Pickled Garlic',
      description: 'អន្ទង់ទន្លេស្រស់ឆាជាមួយខ្ទឹមជ្រក់ និងម្ទេសក្រៀមហិរឈ្ងុយឆ្ងាញ់។',
      descKm: 'អន្ទង់ទន្លេស្រស់ឆាជាមួយខ្ទឹមជ្រក់ និងម្ទេសក្រៀមហិរឈ្ងុយឆ្ងាញ់។',
      descEn: 'Fresh freshwater eel wok-tossed with pickled garlic and aromatic chili.',
      price: 4.90,
      stock: 20,
      images: ['/images/foods/clyd2ywom000c3m93rjfp38ql.jpg'],
      categoryId: 'eel-frog',
      spiceLevel: 'hot',
      isFeatured: true,
      rating: 4.9,
      reviewCount: 64,
    ),
  ];

  Future<List<Product>> _loadAllRemoteOrFallback() async {
    if (_cachedAllProducts != null && _isFresh(_allProductsFetchedAt)) {
      return _cachedAllProducts!;
    }
    if (_inFlightAllProducts != null) {
      return _inFlightAllProducts!;
    }

    final future = () async {
      try {
        final dtos = await remoteDataSource.fetchProducts(limit: 100);
        if (dtos.isNotEmpty) {
          final entities = dtos.map((dto) => dto.toEntity()).toList();
          _cachedAllProducts = entities;
          _allProductsFetchedAt = DateTime.now();
          for (final p in entities) {
            _cachedProductById[p.id] = p;
          }
          return entities;
        }
      } catch (_) {
        // Fallback
      }
      return _mockFallbackDishes;
    }();

    _inFlightAllProducts = future;
    try {
      return await future;
    } finally {
      _inFlightAllProducts = null;
    }
  }

  @override
  Future<List<Product>> getProducts({
    int limit = 50,
    String? cursor,
    String? categoryId,
    String? search,
    bool? featured,
  }) async {
    if (cursor == null && limit <= 100) {
      final all = await _loadAllRemoteOrFallback();
      return _filterProducts(
        all,
        limit: limit,
        categoryId: categoryId,
        search: search,
        featured: featured,
      );
    }

    try {
      final dtos = await remoteDataSource.fetchProducts(
        limit: limit,
        cursor: cursor,
        categoryId: categoryId,
        search: search,
        featured: featured,
      );
      if (dtos.isNotEmpty) {
        return dtos.map((dto) => dto.toEntity()).toList();
      }
    } catch (_) {
      // Fallback
    }

    return _filterProducts(
      _mockFallbackDishes,
      limit: limit,
      categoryId: categoryId,
      search: search,
      featured: featured,
    );
  }

  @override
  Product? getCachedProductById(String id) {
    final direct = _cachedProductById[id];
    if (direct != null) return direct;

    final all = _cachedAllProducts;
    if (all != null) {
      for (final p in all) {
        if (p.id == id) return p;
      }
    }

    for (final p in _mockFallbackDishes) {
      if (p.id == id) return p;
    }
    return null;
  }

  @override
  Future<Product> getProductDetail(String id) async {
    final cached = _cachedProductById[id];
    if (cached != null && _isFresh(_allProductsFetchedAt)) {
      return cached;
    }

    try {
      final dto = await remoteDataSource.fetchProductDetail(id);
      final entity = dto.toEntity();
      _cachedProductById[id] = entity;
      return entity;
    } catch (_) {
      return _mockFallbackDishes.firstWhere(
        (p) => p.id == id,
        orElse: () => _mockFallbackDishes.first,
      );
    }
  }

  @override
  Future<List<Category>> getCategories() async {
    if (_cachedCategories != null && _isFresh(_categoriesFetchedAt)) {
      return _cachedCategories!;
    }
    if (_inFlightCategories != null) {
      return _inFlightCategories!;
    }

    final future = () async {
      try {
        final categories = await remoteDataSource.fetchCategories();
        if (categories.isNotEmpty) {
          final all = [
            const Category(id: 'all', nameKm: 'ទាំងអស់', nameEn: 'All Dishes', icon: 'utensils'),
            ...categories,
          ];
          _cachedCategories = all;
          _categoriesFetchedAt = DateTime.now();
          return all;
        }
      } catch (_) {
        // Fallback
      }
      return _defaultCategories;
    }();

    _inFlightCategories = future;
    try {
      return await future;
    } finally {
      _inFlightCategories = null;
    }
  }
}
