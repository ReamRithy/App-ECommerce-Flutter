import '../entities/category.dart';
import '../entities/product.dart';

abstract class CatalogRepository {
  Future<List<Product>> getProducts({
    int limit = 50,
    String? cursor,
    String? categoryId,
    String? search,
    bool? featured,
  });

  /// Synchronous in-memory cache lookup so card taps render Frame 1 with zero loading flash.
  Product? getCachedProductById(String id);

  Future<Product> getProductDetail(String id);

  Future<List<Category>> getCategories();

  void clearCache() {}
}
