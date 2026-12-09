import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_app/core/network/dio_client.dart';
import 'package:flutter_app/features/catalog/data/datasources/catalog_remote_datasource.dart';
import 'package:flutter_app/features/catalog/data/repositories/catalog_repository_impl.dart';
import 'package:flutter_app/features/catalog/domain/entities/category.dart';
import 'package:flutter_app/features/catalog/domain/entities/product.dart';
import 'package:flutter_app/features/catalog/domain/repositories/catalog_repository.dart';

enum ProductSortOption {
  recommended,
  priceAsc,
  priceDesc,
  topRated,
}

final catalogRemoteDataSourceProvider = Provider<CatalogRemoteDataSource>((ref) {
  final dio = ref.watch(dioProvider);
  return CatalogRemoteDataSourceImpl(dio);
});

final catalogRepositoryProvider = Provider<CatalogRepository>((ref) {
  final remoteDataSource = ref.watch(catalogRemoteDataSourceProvider);
  return CatalogRepositoryImpl(remoteDataSource);
});

// Categories list provider
final categoriesProvider = FutureProvider<List<Category>>((ref) async {
  final repository = ref.watch(catalogRepositoryProvider);
  return repository.getCategories();
});

// Search query notifier
class ProductSearchNotifier extends Notifier<String> {
  @override
  String build() => '';

  void setQuery(String query) => state = query;
  void clear() => state = '';
}

final productSearchQueryProvider =
    NotifierProvider<ProductSearchNotifier, String>(ProductSearchNotifier.new);

// Category filter notifier (default: 'all')
class SelectedCategoryNotifier extends Notifier<String> {
  @override
  String build() => 'all';

  void select(String categoryId) => state = categoryId;
}

final selectedCategoryIdProvider =
    NotifierProvider<SelectedCategoryNotifier, String>(SelectedCategoryNotifier.new);

// Sort option notifier (default: recommended)
class ProductSortNotifier extends Notifier<ProductSortOption> {
  @override
  ProductSortOption build() => ProductSortOption.recommended;

  void select(ProductSortOption option) => state = option;
}

final productSortOptionProvider =
    NotifierProvider<ProductSortNotifier, ProductSortOption>(ProductSortNotifier.new);

// Fetches all dishes once and caches them in repository RAM (5 min TTL)
final allProductsProvider = FutureProvider<List<Product>>((ref) async {
  final repository = ref.watch(catalogRepositoryProvider);
  return repository.getProducts(limit: 100);
});

// Purely synchronous in-memory filter & sort: switching category, search, or sort
// triggers zero async Future recreation and zero loading-spinner stutter!
final productsProvider = Provider<AsyncValue<List<Product>>>((ref) {
  final allAsync = ref.watch(allProductsProvider);
  final search = ref.watch(productSearchQueryProvider).trim().toLowerCase();
  final categoryId = ref.watch(selectedCategoryIdProvider);
  final sortOption = ref.watch(productSortOptionProvider);

  return allAsync.whenData((all) {
    Iterable<Product> filtered = all;

    if (categoryId != 'all') {
      filtered = filtered.where((p) => p.categoryId == categoryId);
    }

    if (search.isNotEmpty) {
      filtered = filtered.where(
        (p) =>
            p.name.toLowerCase().contains(search) ||
            p.nameKm.toLowerCase().contains(search) ||
            p.nameEn.toLowerCase().contains(search),
      );
    }

    final list = filtered.toList();
    switch (sortOption) {
      case ProductSortOption.priceAsc:
        list.sort((a, b) => a.price.compareTo(b.price));
        break;
      case ProductSortOption.priceDesc:
        list.sort((a, b) => b.price.compareTo(a.price));
        break;
      case ProductSortOption.topRated:
        list.sort((a, b) => b.rating.compareTo(a.rating));
        break;
      case ProductSortOption.recommended:
        break;
    }
    return list;
  });
});

// Synchronous derived featured chef specials (shares the single allProducts fetch!)
final featuredDishesProvider = Provider<AsyncValue<List<Product>>>((ref) {
  final allAsync = ref.watch(allProductsProvider);
  return allAsync.whenData((all) {
    final specials = all.where((p) => p.isFeatured).take(10).toList();
    return specials.isNotEmpty ? specials : all.take(10).toList();
  });
});

// Product detail provider by ID (prefers instant cache hit cleanly)
final productDetailProvider =
    FutureProvider.family<Product, String>((ref, productId) async {
  final repository = ref.watch(catalogRepositoryProvider);
  return repository.getProductDetail(productId);
});
