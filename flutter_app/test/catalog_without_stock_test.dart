import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_app/core/config/app_config.dart';
import 'package:flutter_app/features/catalog/data/models/product_dto.dart';

void main() {
  test('catalog parses new dishes and legacy zero-stock dishes without stock fields', () {
    for (final legacyFields in <Map<String, dynamic>>[
      {},
      {'stock': 0, 'inStock': false},
    ]) {
      final dish = ProductDto.fromJson({
        'id': 'meal',
        'name_en': 'Meal',
        'price': 5,
        'images': ['/images/uploads/meal.png'],
        ...legacyFields,
      });
      expect(dish.toJson().containsKey('stock'), isFalse);
      expect(dish.toJson().containsKey('inStock'), isFalse);
      expect(dish.toEntity().primaryImage,
          '${AppConfig.instance.apiBaseUrl.replaceFirst(RegExp(r'/api$'), '')}/images/uploads/meal.png');
    }
  });
}
