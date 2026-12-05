import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_app/core/theme/app_theme.dart';
import 'package:flutter_app/features/cart/presentation/providers/cart_provider.dart';
import 'package:flutter_app/features/catalog/domain/entities/category.dart';
import 'package:flutter_app/features/catalog/presentation/providers/catalog_provider.dart';
import 'package:flutter_app/shared/widgets/product_card.dart';

class CatalogScreen extends ConsumerStatefulWidget {
  const CatalogScreen({super.key});

  @override
  ConsumerState<CatalogScreen> createState() => _CatalogScreenState();
}

class _CatalogScreenState extends ConsumerState<CatalogScreen> {
  final TextEditingController _searchController = TextEditingController();
  Timer? _searchDebounce;

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void _onSearchChanged(String val) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 220), () {
      if (mounted) {
        ref.read(productSearchQueryProvider.notifier).setQuery(val);
      }
    });
  }

  void _resetFilters() {
    _searchDebounce?.cancel();
    _searchController.clear();
    ref.read(productSearchQueryProvider.notifier).clear();
    ref.read(selectedCategoryIdProvider.notifier).select('all');
  }

  @override
  Widget build(BuildContext context) {
    final productsAsync = ref.watch(productsProvider);
    final categoriesAsync = ref.watch(categoriesProvider);
    final selectedCatId = ref.watch(selectedCategoryIdProvider);
    final searchQuery = ref.watch(productSearchQueryProvider);
    final hasActiveFilter = selectedCatId != 'all' || searchQuery.trim().isNotEmpty;

    return Scaffold(
      backgroundColor: AppTheme.backgroundColor,
      appBar: AppBar(
        titleSpacing: 16,
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(7),
              decoration: BoxDecoration(
                color: AppTheme.primarySubtle,
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(
                Icons.restaurant_menu_rounded,
                color: AppTheme.primaryColor,
                size: 20,
              ),
            ),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: const [
                Text(
                  'បញ្ជីមុខម្ហូប',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 15.5,
                    color: AppTheme.textDark,
                  ),
                ),
                Text(
                  'Khmer Culinary Menu',
                  style: TextStyle(
                    fontSize: 11,
                    color: AppTheme.textMuted,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ],
        ),
        actions: const [
          _CatalogCartButton(),
          SizedBox(width: 6),
        ],
      ),
      body: Column(
        children: [
          // Top Search & Category Filter Header Panel
          Container(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            decoration: BoxDecoration(
              color: Colors.white,
              border: const Border(
                bottom: BorderSide(color: AppTheme.borderColor),
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.02),
                  blurRadius: 8,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: Column(
              children: [
                // Modern Search Box
                Container(
                  decoration: BoxDecoration(
                    color: AppTheme.backgroundColor,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppTheme.borderColor),
                  ),
                  child: TextField(
                    controller: _searchController,
                    onChanged: _onSearchChanged,
                    style: const TextStyle(fontSize: 13.5, color: AppTheme.textDark),
                    decoration: InputDecoration(
                      hintText: 'វាយឈ្មោះម្ហូប ឬគ្រឿងផ្សំ...',
                      hintStyle: const TextStyle(fontSize: 13, color: AppTheme.textLight),
                      filled: false,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      prefixIcon: const Icon(Icons.search_rounded, color: AppTheme.primaryColor),
                      suffixIcon: ValueListenableBuilder<TextEditingValue>(
                        valueListenable: _searchController,
                        builder: (context, value, _) {
                          if (value.text.isEmpty) return const SizedBox.shrink();
                          return IconButton(
                            icon: const Icon(Icons.close_rounded, size: 18, color: AppTheme.textMuted),
                            onPressed: () {
                              _searchDebounce?.cancel();
                              _searchController.clear();
                              ref.read(productSearchQueryProvider.notifier).clear();
                            },
                          );
                        },
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),

                // Categories Horizontal Selector
                categoriesAsync.when(
                  loading: () => const SizedBox(height: 40),
                  error: (_, _) => const SizedBox.shrink(),
                  data: (categories) => _CatalogCategoryBar(
                    categories: categories,
                    selectedCatId: selectedCatId,
                    onSelect: (id) =>
                        ref.read(selectedCategoryIdProvider.notifier).select(id),
                  ),
                ),
              ],
            ),
          ),

          // Product Grid Area
          Expanded(
            child: productsAsync.when(
              loading: () => const Center(
                child: CircularProgressIndicator(color: AppTheme.primaryColor),
              ),
              error: (err, _) => Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Container(
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: AppTheme.borderColor),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.wifi_off_rounded, size: 48, color: AppTheme.textMuted),
                        const SizedBox(height: 12),
                        Text(
                          'មិនអាចទាញទិន្នន័យបាន: $err',
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: AppTheme.textMuted, fontSize: 13),
                        ),
                        const SizedBox(height: 14),
                        ElevatedButton.icon(
                          onPressed: () {
                            ref.read(catalogRepositoryProvider).clearCache();
                            ref.invalidate(productsProvider);
                          },
                          icon: const Icon(Icons.refresh_rounded, size: 18),
                          label: const Text('ព្យាយាមម្តងទៀត'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              data: (products) {
                if (products.isEmpty) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Container(
                        padding: const EdgeInsets.all(28),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(22),
                          border: Border.all(color: AppTheme.borderColor),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              padding: const EdgeInsets.all(16),
                              decoration: const BoxDecoration(
                                color: AppTheme.primarySubtle,
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.search_off_rounded,
                                size: 40,
                                color: AppTheme.primaryColor,
                              ),
                            ),
                            const SizedBox(height: 14),
                            const Text(
                              'រកមិនឃើញមុខម្ហូបត្រូវគ្នាទេ',
                              style: TextStyle(
                                fontSize: 15.5,
                                fontWeight: FontWeight.bold,
                                color: AppTheme.textDark,
                              ),
                            ),
                            const SizedBox(height: 6),
                            const Text(
                              'សូមសាកល្បងពាក្យគន្លឹះផ្សេង ឬជ្រើសរើសប្រភេទទាំងអស់',
                              textAlign: TextAlign.center,
                              style: TextStyle(fontSize: 12.5, color: AppTheme.textMuted),
                            ),
                            const SizedBox(height: 16),
                            ElevatedButton.icon(
                              onPressed: _resetFilters,
                              icon: const Icon(Icons.restart_alt_rounded, size: 18),
                              label: const Text('បង្ហាញមុខម្ហូបទាំងអស់'),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                }

                return RefreshIndicator(
                  color: AppTheme.primaryColor,
                  onRefresh: () async {
                    ref.read(catalogRepositoryProvider).clearCache();
                    ref.invalidate(productsProvider);
                    ref.invalidate(categoriesProvider);
                  },
                  child: CustomScrollView(
                    scrollCacheExtent: const ScrollCacheExtent.pixels(600),
                    physics: const AlwaysScrollableScrollPhysics(),
                    slivers: [
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'បង្ហាញ ${products.length} មុខម្ហូប',
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.bold,
                                  color: AppTheme.textMuted,
                                ),
                              ),
                              if (hasActiveFilter)
                                InkWell(
                                  onTap: _resetFilters,
                                  borderRadius: BorderRadius.circular(10),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                    decoration: BoxDecoration(
                                      color: AppTheme.primarySubtle,
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: const [
                                        Icon(Icons.close_rounded,
                                            size: 14, color: AppTheme.primaryColor),
                                        SizedBox(width: 4),
                                        Text(
                                          'សម្អាតតម្រង',
                                          style: TextStyle(
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.bold,
                                            color: AppTheme.primaryColor,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                      SliverPadding(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                        sliver: SliverGrid(
                          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 2,
                            childAspectRatio: 0.70,
                            crossAxisSpacing: 12,
                            mainAxisSpacing: 12,
                          ),
                          delegate: SliverChildBuilderDelegate(
                            (context, index) => ProductCard(product: products[index]),
                            childCount: products.length,
                            addAutomaticKeepAlives: false,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _CatalogCategoryBar extends StatelessWidget {
  final List<Category> categories;
  final String selectedCatId;
  final ValueChanged<String> onSelect;

  const _CatalogCategoryBar({
    required this.categories,
    required this.selectedCatId,
    required this.onSelect,
  });

  IconData _iconForCategory(String id) {
    switch (id) {
      case 'all':
        return Icons.restaurant_rounded;
      case 'specials':
        return Icons.auto_awesome_rounded;
      case 'beverages':
        return Icons.local_cafe_rounded;
      case 'soups':
        return Icons.soup_kitchen_rounded;
      case 'seafood':
      case 'fish-crab':
      case 'eel-frog':
        return Icons.set_meal_rounded;
      default:
        return Icons.lunch_dining_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 40,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: categories.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final cat = categories[index];
          final isSelected = selectedCatId == cat.id;

          return InkWell(
            onTap: () => onSelect(cat.id),
            borderRadius: BorderRadius.circular(12),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              decoration: BoxDecoration(
                color: isSelected ? AppTheme.primaryColor : AppTheme.backgroundColor,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: isSelected ? AppTheme.primaryColor : AppTheme.borderColor,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    _iconForCategory(cat.id),
                    size: 14,
                    color: isSelected ? AppTheme.secondaryLight : AppTheme.primaryColor,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    cat.nameKm,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
                      color: isSelected ? Colors.white : AppTheme.textDark,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _CatalogCartButton extends ConsumerWidget {
  const _CatalogCartButton();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final totalItemCount = ref.watch(cartProvider.select((c) => c.totalItemCount));

    return Stack(
      alignment: Alignment.center,
      children: [
        IconButton(
          icon: const Icon(Icons.shopping_bag_outlined, color: AppTheme.textDark),
          tooltip: 'កន្ត្រកទំនិញ',
          onPressed: () => context.push('/cart'),
        ),
        if (totalItemCount > 0)
          Positioned(
            right: 6,
            top: 6,
            child: Container(
              padding: const EdgeInsets.all(4),
              decoration: const BoxDecoration(
                color: AppTheme.secondaryColor,
                shape: BoxShape.circle,
              ),
              constraints: const BoxConstraints(minWidth: 18, minHeight: 18),
              child: Text(
                '$totalItemCount',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
      ],
    );
  }
}
