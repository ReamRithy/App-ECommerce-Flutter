import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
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
  static const Color _coralOrange = Color(0xFFF95620);
  static const Color _bgColor = Color(0xFFF9F9FB);
  static const Color _borderColor = Color(0xFFECEEF2);
  static const Color _textDark = Color(0xFF1A1D26);
  static const Color _textMuted = Color(0xFF8E95A2);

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
    _searchDebounce = Timer(const Duration(milliseconds: 180), () {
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
    ref
        .read(productSortOptionProvider.notifier)
        .select(ProductSortOption.recommended);
  }

  @override
  Widget build(BuildContext context) {
    final productsAsync = ref.watch(productsProvider);
    final categoriesAsync = ref.watch(categoriesProvider);
    final selectedCatId = ref.watch(selectedCategoryIdProvider);
    final selectedSort = ref.watch(productSortOptionProvider);
    final searchQuery = ref.watch(productSearchQueryProvider);
    final hasActiveFilter = selectedCatId != 'all' ||
        searchQuery.trim().isNotEmpty ||
        selectedSort != ProductSortOption.recommended;

    return Scaffold(
      backgroundColor: _bgColor,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            // Modern Top Header + Search Bar + Category & Sort Filters
            Container(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              decoration: const BoxDecoration(
                color: _bgColor,
                border: Border(
                  bottom: BorderSide(color: _borderColor),
                ),
              ),
              child: Column(
                children: [
                  // Top Title & Cart Action Bar
                  Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: const Color(0xFFFFF4ED),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: _coralOrange.withValues(alpha: 0.2),
                          ),
                        ),
                        child: const Icon(
                          Icons.restaurant_menu_rounded,
                          color: _coralOrange,
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Text(
                          'បញ្ជីមុខម្ហូប',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 19,
                            color: _textDark,
                          ),
                        ),
                      ),
                      const _CatalogCartButton(),
                    ],
                  ),
                  const SizedBox(height: 14),

                  // Modern Pill Search Box
                  Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(30),
                      border: Border.all(color: _borderColor),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.03),
                          blurRadius: 10,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    child: TextField(
                      controller: _searchController,
                      onChanged: _onSearchChanged,
                      style: const TextStyle(fontSize: 13.5, color: _textDark),
                      decoration: InputDecoration(
                        hintText: 'ស្វែងរកមុខម្ហូប ឬគ្រឿងផ្សំ...',
                        hintStyle: const TextStyle(fontSize: 13, color: _textMuted),
                        filled: false,
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 13),
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        prefixIcon: const Icon(Icons.search_rounded,
                            color: _coralOrange, size: 21),
                        suffixIcon: ValueListenableBuilder<TextEditingValue>(
                          valueListenable: _searchController,
                          builder: (context, value, _) {
                            if (value.text.isEmpty) {
                              return const SizedBox.shrink();
                            }
                            return IconButton(
                              icon: const Icon(Icons.close_rounded,
                                  size: 18, color: _textMuted),
                              onPressed: () {
                                _searchDebounce?.cancel();
                                _searchController.clear();
                                ref
                                    .read(productSearchQueryProvider.notifier)
                                    .clear();
                              },
                            );
                          },
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Categories Horizontal Pills
                  categoriesAsync.when(
                    loading: () => const SizedBox(height: 42),
                    error: (_, _) => const SizedBox.shrink(),
                    data: (categories) => _CatalogCategoryBar(
                      categories: categories,
                      selectedCatId: selectedCatId,
                      onSelect: (id) =>
                          ref.read(selectedCategoryIdProvider.notifier).select(id),
                    ),
                  ),
                  const SizedBox(height: 10),

                  // Fast Synchronous Sort Chips
                  _CatalogSortBar(
                    selectedSort: selectedSort,
                    onSelect: (opt) =>
                        ref.read(productSortOptionProvider.notifier).select(opt),
                  ),
                ],
              ),
            ),

            // Smooth Animated Product Grid
            Expanded(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 170),
                switchInCurve: Curves.easeOutCubic,
                switchOutCurve: Curves.easeInCubic,
                child: productsAsync.when(
                  loading: () => const Center(
                    key: ValueKey('loading'),
                    child: CircularProgressIndicator(color: _coralOrange),
                  ),
                  error: (err, _) => Center(
                    key: const ValueKey('error'),
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Container(
                        padding: const EdgeInsets.all(24),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: _borderColor),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.wifi_off_rounded,
                                size: 48, color: _textMuted),
                            const SizedBox(height: 12),
                            Text(
                              'មិនអាចទាញទិន្នន័យបាន: $err',
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                  color: _textMuted, fontSize: 13),
                            ),
                            const SizedBox(height: 14),
                            ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: _coralOrange,
                                foregroundColor: Colors.white,
                                elevation: 0,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(24),
                                ),
                              ),
                              onPressed: () {
                                ref.read(catalogRepositoryProvider).clearCache();
                                ref.invalidate(allProductsProvider);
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
                        key: const ValueKey('empty'),
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Container(
                            padding: const EdgeInsets.all(28),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(22),
                              border: Border.all(color: _borderColor),
                            ),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(16),
                                  decoration: const BoxDecoration(
                                    color: Color(0xFFFFF4ED),
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Icon(
                                    Icons.search_off_rounded,
                                    size: 40,
                                    color: _coralOrange,
                                  ),
                                ),
                                const SizedBox(height: 14),
                                const Text(
                                  'រកមិនឃើញមុខម្ហូបត្រូវគ្នាទេ',
                                  style: TextStyle(
                                    fontSize: 15.5,
                                    fontWeight: FontWeight.bold,
                                    color: _textDark,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                const Text(
                                  'សូមសាកល្បងពាក្យគន្លឹះផ្សេង ឬជ្រើសរើសប្រភេទទាំងអស់',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                      fontSize: 12.5, color: _textMuted),
                                ),
                                const SizedBox(height: 16),
                                ElevatedButton.icon(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: _coralOrange,
                                    foregroundColor: Colors.white,
                                    elevation: 0,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(24),
                                    ),
                                  ),
                                  onPressed: _resetFilters,
                                  icon: const Icon(Icons.restart_alt_rounded,
                                      size: 18),
                                  label: const Text('បង្ហាញមុខម្ហូបទាំងអស់'),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    }

                    return RefreshIndicator(
                      key: ValueKey('$selectedCatId-${selectedSort.name}'),
                      color: _coralOrange,
                      onRefresh: () async {
                        ref.read(catalogRepositoryProvider).clearCache();
                        ref.invalidate(allProductsProvider);
                        ref.invalidate(categoriesProvider);
                      },
                      child: CustomScrollView(
                        scrollCacheExtent: const ScrollCacheExtent.pixels(600),
                        physics: const AlwaysScrollableScrollPhysics(),
                        slivers: [
                          SliverToBoxAdapter(
                            child: Padding(
                              padding:
                                  const EdgeInsets.fromLTRB(16, 12, 16, 4),
                              child: Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    'បង្ហាញ ${products.length} មុខម្ហូប',
                                    style: const TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                      color: _textMuted,
                                    ),
                                  ),
                                  if (hasActiveFilter)
                                    InkWell(
                                      onTap: _resetFilters,
                                      borderRadius: BorderRadius.circular(14),
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 10, vertical: 4),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFFFFF4ED),
                                          borderRadius:
                                              BorderRadius.circular(14),
                                        ),
                                        child: const Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(Icons.close_rounded,
                                                size: 14, color: _coralOrange),
                                            SizedBox(width: 4),
                                            Text(
                                              'សម្អាតតម្រង',
                                              style: TextStyle(
                                                fontSize: 11.5,
                                                fontWeight: FontWeight.w700,
                                                color: _coralOrange,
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
                              gridDelegate:
                                  const SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: 2,
                                childAspectRatio: 0.74,
                                crossAxisSpacing: 12,
                                mainAxisSpacing: 12,
                              ),
                              delegate: SliverChildBuilderDelegate(
                                (context, index) =>
                                    ProductCard(product: products[index]),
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
            ),
          ],
        ),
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

  static const Color _coralOrange = Color(0xFFF95620);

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
      height: 42,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: categories.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final cat = categories[index];
          final isSelected = selectedCatId == cat.id;

          return InkWell(
            onTap: () => onSelect(cat.id),
            borderRadius: BorderRadius.circular(24),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              curve: Curves.easeOutCubic,
              padding: const EdgeInsets.fromLTRB(5, 4, 13, 4),
              decoration: BoxDecoration(
                color: isSelected ? _coralOrange : Colors.white,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(
                  color: isSelected ? _coralOrange : const Color(0xFFECEEF2),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 30,
                    height: 30,
                    decoration: BoxDecoration(
                      color: isSelected
                          ? Colors.white
                          : const Color(0xFFF4F5F7),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      _iconForCategory(cat.id),
                      size: 16,
                      color: isSelected ? _coralOrange : const Color(0xFF1A1D26),
                    ),
                  ),
                  const SizedBox(width: 7),
                  Text(
                    cat.nameKm,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight:
                          isSelected ? FontWeight.w700 : FontWeight.w600,
                      color:
                          isSelected ? Colors.white : const Color(0xFF1A1D26),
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

class _CatalogSortBar extends StatelessWidget {
  final ProductSortOption selectedSort;
  final ValueChanged<ProductSortOption> onSelect;

  const _CatalogSortBar({
    required this.selectedSort,
    required this.onSelect,
  });

  static const _options = [
    (
      option: ProductSortOption.recommended,
      label: 'ទូទៅ',
      icon: Icons.tune_rounded
    ),
    (
      option: ProductSortOption.topRated,
      label: 'ពេញនិយម',
      icon: Icons.star_outline_rounded
    ),
    (
      option: ProductSortOption.priceAsc,
      label: 'តម្លៃទាប → ខ្ពស់',
      icon: Icons.arrow_upward_rounded
    ),
    (
      option: ProductSortOption.priceDesc,
      label: 'តម្លៃខ្ពស់ → ទាប',
      icon: Icons.arrow_downward_rounded
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 32,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: _options.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final item = _options[index];
          final isSelected = selectedSort == item.option;
          return GestureDetector(
            onTap: () => onSelect(item.option),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              curve: Curves.easeOutCubic,
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
              decoration: BoxDecoration(
                color: isSelected ? const Color(0xFFFFF4ED) : Colors.white,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: isSelected
                      ? const Color(0xFFF95620)
                      : const Color(0xFFECEEF2),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    item.icon,
                    size: 13,
                    color: isSelected
                        ? const Color(0xFFF95620)
                        : const Color(0xFF8E95A2),
                  ),
                  const SizedBox(width: 5),
                  Text(
                    item.label,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight:
                          isSelected ? FontWeight.w700 : FontWeight.w500,
                      color: isSelected
                          ? const Color(0xFFF95620)
                          : const Color(0xFF4B5563),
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
    final totalItemCount =
        ref.watch(cartProvider.select((c) => c.totalItemCount));

    return Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: Colors.white,
            shape: BoxShape.circle,
            border: Border.all(color: const Color(0xFFECEEF2)),
          ),
          child: IconButton(
            padding: EdgeInsets.zero,
            icon: const Icon(
              Icons.shopping_bag_outlined,
              size: 20,
              color: Color(0xFF1A1D26),
            ),
            tooltip: 'កន្ត្រកទំនិញ',
            onPressed: () => context.push('/cart'),
          ),
        ),
        if (totalItemCount > 0)
          Positioned(
            right: -2,
            top: -3,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
              decoration: BoxDecoration(
                color: const Color(0xFFF95620),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.white, width: 1.5),
              ),
              constraints: const BoxConstraints(minWidth: 18, minHeight: 18),
              child: Text(
                totalItemCount > 99 ? '99+' : '$totalItemCount',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 9.5,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
      ],
    );
  }
}
