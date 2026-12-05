import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_app/app/app.dart';
import 'package:flutter_app/features/catalog/domain/entities/category.dart';
import 'package:flutter_app/features/catalog/domain/entities/product.dart';
import 'package:flutter_app/features/catalog/presentation/providers/catalog_provider.dart';

void main() {
  testWidgets('App smoke test', (WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          categoriesProvider.overrideWith(
            (ref) async => const <Category>[],
          ),
          allProductsProvider.overrideWith(
            (ref) async => const <Product>[],
          ),
        ],
        child: const EcommerceApp(),
      ),
    );

    expect(find.byType(MaterialApp), findsOneWidget);

    // Advance past SplashScreen navigation timer (700ms) and animations.
    await tester.pump(const Duration(milliseconds: 750));
    await tester.pump(const Duration(milliseconds: 300));
  });
}
