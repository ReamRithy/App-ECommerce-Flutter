import 'dart:isolate';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show debugPrint, kDebugMode;
import '../../domain/entities/category.dart';
import '../models/product_dto.dart';

abstract class CatalogRemoteDataSource {
  Future<List<ProductDto>> fetchProducts({
    int limit = 50,
    String? cursor,
    String? categoryId,
    String? search,
    bool? featured,
  });

  Future<ProductDto> fetchProductDetail(String id);

  Future<List<Category>> fetchCategories();
}

class CatalogRemoteDataSourceImpl implements CatalogRemoteDataSource {
  final Dio dio;

  /// Defaults to `/dishes` (matching the live E-Restaurant backend) so initial startup
  /// avoids a wasted 404 round-trip to `/products`, while still falling back if needed.
  static bool _preferDishesEndpoint = true;

  CatalogRemoteDataSourceImpl(this.dio);

  Future<List<ProductDto>> _getListFromEndpoint(
    String path,
    Map<String, dynamic> queryParams,
  ) async {
    final response = await dio.get(path, queryParameters: queryParams);
    final data = response.data;
    final List<dynamic> list = (data is Map ? data['data'] : null) as List<dynamic>? ?? [];
    if (list.length >= 25) {
      // Offload larger DTO mapping lists from the UI isolate to avoid startup frame drops.
      return Isolate.run(
        () => list
            .whereType<Map<String, dynamic>>()
            .map(ProductDto.fromJson)
            .toList(),
      );
    }
    return list
        .whereType<Map<String, dynamic>>()
        .map(ProductDto.fromJson)
        .toList();
  }

  @override
  Future<List<ProductDto>> fetchProducts({
    int limit = 50,
    String? cursor,
    String? categoryId,
    String? search,
    bool? featured,
  }) async {
    final Map<String, dynamic> queryParams = {'limit': limit};
    if (cursor != null) queryParams['cursor'] = cursor;
    if (categoryId != null && categoryId != 'all') {
      queryParams['category_id'] = categoryId;
      queryParams['category'] = categoryId;
    }
    if (search != null && search.isNotEmpty) queryParams['search'] = search;
    if (featured != null) queryParams['featured'] = featured;

    final primaryPath = _preferDishesEndpoint ? '/dishes' : '/products';
    final fallbackPath = _preferDishesEndpoint ? '/products' : '/dishes';

    try {
      final list = await _getListFromEndpoint(primaryPath, queryParams);
      if (list.isNotEmpty) return list;
    } on DioException catch (e) {
      if (kDebugMode) debugPrint('Primary products fetch failed ($primaryPath): ${e.message}');
    }

    // Fallback (compatible with hosted Render cloud backend)
    try {
      final list = await _getListFromEndpoint(fallbackPath, queryParams);
      if (list.isNotEmpty && fallbackPath == '/dishes') {
        _preferDishesEndpoint = true;
      }
      return list;
    } on DioException catch (e) {
      if (kDebugMode) debugPrint('Fallback products fetch failed ($fallbackPath): ${e.message}');
      return [];
    }
  }

  @override
  Future<ProductDto> fetchProductDetail(String id) async {
    final primaryPath = _preferDishesEndpoint ? '/dishes/$id' : '/products/$id';
    final fallbackPath = _preferDishesEndpoint ? '/products/$id' : '/dishes/$id';

    try {
      final response = await dio.get(primaryPath);
      return ProductDto.fromJson(response.data['data']);
    } catch (_) {
      final response = await dio.get(fallbackPath);
      if (!_preferDishesEndpoint) {
        _preferDishesEndpoint = true;
      }
      return ProductDto.fromJson(response.data['data']);
    }
  }

  @override
  Future<List<Category>> fetchCategories() async {
    final response = await dio.get('/categories');
    final List list = response.data['data'] ?? [];
    return list.map((json) => Category.fromJson(json)).toList();
  }
}
