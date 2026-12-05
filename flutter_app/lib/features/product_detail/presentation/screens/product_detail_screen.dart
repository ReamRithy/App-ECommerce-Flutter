import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_app/features/cart/presentation/providers/cart_provider.dart';
import 'package:flutter_app/features/catalog/domain/entities/product.dart';
import 'package:flutter_app/features/catalog/presentation/providers/catalog_provider.dart';
import 'package:flutter_app/features/wishlist/presentation/providers/wishlist_provider.dart';
import 'package:flutter_app/shared/models/money.dart';
import 'package:flutter_app/shared/widgets/app_back_button.dart';

const Color _kDetailOrange = Color(0xFFF95620);
const Color _kBadgeGreen = Color(0xFF16A34A);
const Color _kSurfaceMuted = Color(0xFFF4F5F7);
const Color _kTextDark = Color(0xFF1A1D26);
const Color _kTextMuted = Color(0xFF8E95A2);
const Color _kBorderLight = Color(0xFFECEEF2);

class ProductDetailScreen extends ConsumerStatefulWidget {
  final String productId;

  const ProductDetailScreen({super.key, required this.productId});

  @override
  ConsumerState<ProductDetailScreen> createState() =>
      _ProductDetailScreenState();
}

class _ProductDetailScreenState extends ConsumerState<ProductDetailScreen> {
  final ValueNotifier<int> _quantityNotifier = ValueNotifier<int>(1);
  final ValueNotifier<int> _selectedImageIndexNotifier = ValueNotifier<int>(0);

  @override
  void dispose() {
    _quantityNotifier.dispose();
    _selectedImageIndexNotifier.dispose();
    super.dispose();
  }

  String _categoryNameKm(String categoryId) => switch (categoryId.toLowerCase()) {
        'specials' => 'ម្ហូបពិសេស',
        'duck-goose' => 'ទា និង ក្ងាន',
        'chicken' => 'មាន់ស្រែ',
        'pork' => 'សាច់ជ្រូក',
        'beef' => 'សាច់គោ',
        'eel-frog' => 'អន្ទង់ និង កង្កែប',
        'fish-crab' => 'ត្រី និង ក្តាម',
        'seafood' => 'គ្រឿងសមុទ្រ',
        'soups' => 'សម្ល និង ស៊ុប',
        'beverages' => 'ភេសជ្ជៈ',
        _ => 'ម្ហូបខ្មែរ',
      };

  String _formatReviewCount(int count) {
    if (count >= 1000) {
      return '${(count / 1000).toStringAsFixed(1)}K';
    }
    return '$count';
  }

  List<String> _resolveGalleryImages(Product product) {
    final valid = product.images.where((e) => e.trim().isNotEmpty).toList();
    if (valid.isNotEmpty) {
      return valid.map((img) {
        if (img.startsWith('http://') || img.startsWith('https://')) {
          return img;
        }
        return product.primaryImage;
      }).toList();
    }
    return [product.primaryImage];
  }

  @override
  Widget build(BuildContext context) {
    // Check synchronous RAM cache first so opening any card renders on Frame 1
    // with zero loading spinner flicker.
    final cachedProduct = ref
            .read(catalogRepositoryProvider)
            .getCachedProductById(widget.productId) ??
        ref
            .read(allProductsProvider)
            .asData
            ?.value
            .where((p) => p.id == widget.productId)
            .firstOrNull;

    final productAsync = ref.watch(productDetailProvider(widget.productId));
    final effectiveAsync = cachedProduct != null && productAsync.isLoading
        ? AsyncValue<Product>.data(cachedProduct)
        : productAsync;

    final cartNotifier = ref.read(cartProvider.notifier);

    return Scaffold(
      backgroundColor: Colors.white,
      body: effectiveAsync.when(
        loading: () => const Center(
          child: CircularProgressIndicator(color: _kDetailOrange),
        ),
        error: (err, _) => Scaffold(
          backgroundColor: Colors.white,
          appBar: AppBar(
            leading: const AppBackButton(),
            title: const Text('ព័ត៌មានលម្អិតមុខម្ហូប'),
          ),
          body: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.error_outline, size: 48, color: Colors.red),
                  const SizedBox(height: 12),
                  Text('មិនអាចទាញទិន្នន័យបាន: $err',
                      textAlign: TextAlign.center),
                  const SizedBox(height: 12),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                        backgroundColor: _kDetailOrange),
                    onPressed: () =>
                        ref.invalidate(productDetailProvider(widget.productId)),
                    child: const Text('ព្យាយាមម្តងទៀត'),
                  ),
                ],
              ),
            ),
          ),
        ),
        data: (product) {
          final gallery = _resolveGalleryImages(product);
          final unitMoney = Money(amount: product.price);

          return Stack(
            children: [
              CustomScrollView(
                slivers: [
                  // 1. Clean Hero Food Photo + Floating Action Icons + Curved Sheet Transition
                  SliverAppBar(
                    expandedHeight: 340,
                    pinned: true,
                    backgroundColor: Colors.white,
                    surfaceTintColor: Colors.white,
                    leadingWidth: 64,
                    leading: const AppBackButton(),
                    actions: [
                      Consumer(
                        builder: (context, ref, _) {
                          final isFavorite = ref.watch(
                            wishlistIdsProvider
                                .select((ids) => ids.contains(product.id)),
                          );
                          return _CircleHeaderAction(
                            icon: isFavorite
                                ? Icons.favorite_rounded
                                : Icons.favorite_border_rounded,
                            iconColor: isFavorite ? Colors.red : _kTextDark,
                            onTap: () {
                              HapticFeedback.selectionClick();
                              ref
                                  .read(wishlistProvider.notifier)
                                  .toggleWishlist(product);
                            },
                          );
                        },
                      ),
                      const SizedBox(width: 8),
                      const _DetailCartButton(),
                      const SizedBox(width: 14),
                    ],
                    flexibleSpace: FlexibleSpaceBar(
                      background: ValueListenableBuilder<int>(
                        valueListenable: _selectedImageIndexNotifier,
                        builder: (_, selectedIndex, _) {
                          final safeIndex =
                              selectedIndex.clamp(0, gallery.length - 1);
                          final activeImage = gallery[safeIndex];
                          return Stack(
                            fit: StackFit.expand,
                            children: [
                              CachedNetworkImage(
                                imageUrl: activeImage,
                                fit: BoxFit.cover,
                                memCacheWidth: 900,
                                memCacheHeight: 900,
                                fadeInDuration:
                                    const Duration(milliseconds: 120),
                                placeholder: (_, _) =>
                                    const ColoredBox(color: _kSurfaceMuted),
                                errorWidget: (_, _, _) => Container(
                                  color: _kSurfaceMuted,
                                  child: const Icon(Icons.restaurant,
                                      color: _kTextMuted, size: 64),
                                ),
                              ),
                              // Subtle top gradient for crisp button visibility
                              Positioned(
                                top: 0,
                                left: 0,
                                right: 0,
                                height: 100,
                                child: DecoratedBox(
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                      begin: Alignment.topCenter,
                                      end: Alignment.bottomCenter,
                                      colors: [
                                        Colors.black.withValues(alpha: 0.22),
                                        Colors.transparent,
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                              if (gallery.length > 1)
                                Positioned(
                                  left: 0,
                                  right: 0,
                                  bottom: 34,
                                  child: Center(
                                    child: _GalleryThumbnailStrip(
                                      images: gallery,
                                      selectedIndex: safeIndex,
                                      onSelect: (idx) {
                                        HapticFeedback.selectionClick();
                                        _selectedImageIndexNotifier.value = idx;
                                      },
                                    ),
                                  ),
                                ),
                              // Rounded Top Sheet Overlap Curve
                              Positioned(
                                left: 0,
                                right: 0,
                                bottom: -1,
                                height: 24,
                                child: Container(
                                  decoration: const BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.vertical(
                                      top: Radius.circular(28),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                    ),
                  ),

                  // 2. Clean Content Body (No Spice Selector Clutter)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 4, 20, 120),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Availability Pill + Rating Pill
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 11, vertical: 5),
                                decoration: BoxDecoration(
                                  color: product.isOutOfStock
                                      ? const Color(0xFFFEF2F2)
                                      : const Color(0xFFECFDF3),
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      product.isOutOfStock
                                          ? Icons.error_outline_rounded
                                          : Icons.verified_rounded,
                                      color: product.isOutOfStock
                                          ? const Color(0xFFDC2626)
                                          : _kBadgeGreen,
                                      size: 14,
                                    ),
                                    const SizedBox(width: 5),
                                    Text(
                                      product.isOutOfStock
                                          ? 'អស់ស្តុក'
                                          : product.isFeatured
                                              ? 'ម្ហូបពិសេស • មានស្រាប់'
                                              : 'មានស្រាប់ (${product.stock})',
                                      style: TextStyle(
                                        color: product.isOutOfStock
                                            ? const Color(0xFFDC2626)
                                            : _kBadgeGreen,
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 10, vertical: 5),
                                decoration: BoxDecoration(
                                  color: _kSurfaceMuted,
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(Icons.star_rounded,
                                        color: Colors.amber, size: 17),
                                    const SizedBox(width: 4),
                                    Text(
                                      product.rating.toStringAsFixed(1),
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 13,
                                        color: _kTextDark,
                                      ),
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      '(${_formatReviewCount(product.reviewCount)})',
                                      style: const TextStyle(
                                        color: _kTextMuted,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),

                          // Dish Title + Hero Price Block
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      product.displayName,
                                      style: const TextStyle(
                                        fontSize: 22,
                                        fontWeight: FontWeight.w800,
                                        color: _kTextDark,
                                        height: 1.25,
                                      ),
                                    ),
                                    if (product.displaySubtitle.isNotEmpty) ...[
                                      const SizedBox(height: 4),
                                      Text(
                                        product.displaySubtitle,
                                        style: const TextStyle(
                                          fontSize: 13.5,
                                          color: _kTextMuted,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                              const SizedBox(width: 14),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text(
                                    unitMoney.format(
                                        targetCurrency: Currency.usd),
                                    style: const TextStyle(
                                      fontSize: 23,
                                      fontWeight: FontWeight.w800,
                                      color: _kDetailOrange,
                                      height: 1.15,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    unitMoney.format(
                                        targetCurrency: Currency.khr),
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: _kTextMuted,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                          const SizedBox(height: 20),

                          // Quick Dish Info Card (Prep Time | Category | Freshness)
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 14),
                            decoration: BoxDecoration(
                              color: _kSurfaceMuted,
                              borderRadius: BorderRadius.circular(18),
                            ),
                            child: Row(
                              children: [
                                const Expanded(
                                  child: _MetadataColumn(
                                    icon: Icons.schedule_rounded,
                                    label: 'រយៈពេលចម្អិន',
                                    value: '១៥-២៥ នាទី',
                                  ),
                                ),
                                Container(
                                  width: 1,
                                  height: 34,
                                  color: const Color(0xFFE2E5EB),
                                ),
                                Expanded(
                                  child: _MetadataColumn(
                                    icon: Icons.restaurant_menu_rounded,
                                    label: 'ប្រភេទម្ហូប',
                                    value: _categoryNameKm(product.categoryId),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 22),

                          // Dish Description Section
                          const Text(
                            'ការពិពណ៌នាមុខម្ហូប',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 16,
                              color: _kTextDark,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            product.descKm.isNotEmpty
                                ? product.descKm
                                : product.description,
                            style: const TextStyle(
                              color: Color(0xFF475569),
                              fontSize: 14,
                              height: 1.6,
                            ),
                          ),
                          if (product.descEn.isNotEmpty) ...[
                            const SizedBox(height: 6),
                            Text(
                              product.descEn,
                              style: const TextStyle(
                                color: _kTextMuted,
                                fontSize: 13,
                                height: 1.45,
                              ),
                            ),
                          ],
                          const SizedBox(height: 14),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: const [
                              _HighlightChip(
                                icon: Icons.eco_outlined,
                                label: 'ចម្អិនថ្មីៗរាល់ថ្ងៃ',
                              ),
                              _HighlightChip(
                                icon: Icons.verified_user_outlined,
                                label: 'គ្រឿងទេសខ្មែរពិតៗ',
                              ),
                            ],
                          ),
                          const SizedBox(height: 22),

                          // Restaurant Store Card
                          Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(color: _kBorderLight),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.03),
                                  blurRadius: 12,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                            ),
                            child: Row(
                              children: [
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(14),
                                  child: Image.asset(
                                    'assets/images/phum_yeung_logo.jpg',
                                    width: 56,
                                    height: 56,
                                    cacheWidth: 168,
                                    cacheHeight: 168,
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, _, _) => Container(
                                      width: 56,
                                      height: 56,
                                      color: _kDetailOrange,
                                      child: const Icon(
                                        Icons.restaurant_rounded,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          const Flexible(
                                            child: Text(
                                              'ភោជនីយដ្ឋាន ភូមិយើង',
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                fontWeight: FontWeight.w700,
                                                fontSize: 14.5,
                                                color: _kTextDark,
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 8,
                                              vertical: 3,
                                            ),
                                            decoration: BoxDecoration(
                                              color: const Color(0xFFFFF4ED),
                                              borderRadius:
                                                  BorderRadius.circular(12),
                                            ),
                                            child: const Text(
                                              'ដឹកជញ្ជូនរហ័ស',
                                              style: TextStyle(
                                                color: _kDetailOrange,
                                                fontSize: 10,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 5),
                                      const Row(
                                        children: [
                                          Icon(
                                            Icons.location_on_outlined,
                                            size: 14,
                                            color: _kTextMuted,
                                          ),
                                          SizedBox(width: 3),
                                          Expanded(
                                            child: Text(
                                              'ផ្លូវ 271 កែងផ្លូវ 371 សង្កាត់បឹងទំពុន, ភ្នំពេញ',
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                fontSize: 12,
                                                color: _kTextMuted,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),

              // 3. Sticky Bottom Action Bar (rebuilds ONLY this bar on quantity change)
              Positioned(
                bottom: 0,
                left: 0,
                right: 0,
                child: _ProductStickyActionBar(
                  quantityNotifier: _quantityNotifier,
                  product: product,
                  onAddToCart: (qty) {
                    HapticFeedback.lightImpact();
                    cartNotifier.addToCart(product, quantity: qty);
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _HighlightChip extends StatelessWidget {
  final IconData icon;
  final String label;

  const _HighlightChip({
    required this.icon,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
      decoration: BoxDecoration(
        color: _kSurfaceMuted,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: _kDetailOrange),
          const SizedBox(width: 5),
          Text(
            label,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: Color(0xFF475569),
            ),
          ),
        ],
      ),
    );
  }
}

class _CircleHeaderAction extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final VoidCallback onTap;

  const _CircleHeaderAction({
    required this.icon,
    required this.iconColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      widthFactor: 1.0,
      heightFactor: 1.0,
      child: Material(
        color: Colors.white,
        shape: const CircleBorder(
          side: BorderSide(color: Color(0xFFEAECEF), width: 1),
        ),
        elevation: 2,
        shadowColor: Colors.black.withValues(alpha: 0.12),
        child: InkWell(
          onTap: onTap,
          customBorder: const CircleBorder(),
          child: SizedBox(
            width: 40,
            height: 40,
            child: Icon(icon, color: iconColor, size: 20),
          ),
        ),
      ),
    );
  }
}

class _GalleryThumbnailStrip extends StatelessWidget {
  final List<String> images;
  final int selectedIndex;
  final ValueChanged<int> onSelect;

  const _GalleryThumbnailStrip({
    required this.images,
    required this.selectedIndex,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    return Container(
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.42),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: List.generate(images.length.clamp(1, 5), (index) {
          final isSelected = index == selectedIndex;
          return GestureDetector(
            onTap: () => onSelect(index),
            child: AnimatedContainer(
              duration: disableAnimations
                  ? Duration.zero
                  : const Duration(milliseconds: 160),
              curve: Curves.easeOutCubic,
              margin: EdgeInsets.only(
                  right: index < images.length.clamp(1, 5) - 1 ? 6 : 0),
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: isSelected
                      ? Colors.white
                      : Colors.white.withValues(alpha: 0.35),
                  width: isSelected ? 2 : 1,
                ),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: CachedNetworkImage(
                  imageUrl: images[index],
                  fit: BoxFit.cover,
                  memCacheWidth: 140,
                  memCacheHeight: 140,
                  errorWidget: (_, _, _) => Container(
                    color: Colors.white24,
                    child: const Icon(Icons.restaurant,
                        color: Colors.white, size: 18),
                  ),
                ),
              ),
            ),
          );
        }),
      ),
    );
  }
}

class _MetadataColumn extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _MetadataColumn({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: const BoxDecoration(
            color: Colors.white,
            shape: BoxShape.circle,
          ),
          child: Icon(icon, size: 18, color: _kDetailOrange),
        ),
        const SizedBox(width: 10),
        Flexible(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 11, color: _kTextMuted),
              ),
              const SizedBox(height: 1),
              Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: _kTextDark,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _QuantityCircleButton extends StatelessWidget {
  final IconData icon;
  final Color backgroundColor;
  final Color iconColor;
  final VoidCallback? onTap;

  const _QuantityCircleButton({
    required this.icon,
    required this.backgroundColor,
    required this.iconColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: backgroundColor,
      shape: const CircleBorder(),
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: SizedBox(
          width: 34,
          height: 34,
          child: Icon(icon, size: 18, color: iconColor),
        ),
      ),
    );
  }
}

class _DetailCartButton extends ConsumerWidget {
  const _DetailCartButton();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final totalItemCount =
        ref.watch(cartProvider.select((c) => c.totalItemCount));

    return Center(
      widthFactor: 1.0,
      heightFactor: 1.0,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          _CircleHeaderAction(
            icon: Icons.shopping_bag_outlined,
            iconColor: _kTextDark,
            onTap: () => context.push('/cart'),
          ),
          if (totalItemCount > 0)
            Positioned(
              right: -2,
              top: -3,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                decoration: BoxDecoration(
                  color: _kDetailOrange,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.white, width: 1.5),
                ),
                constraints: const BoxConstraints(minWidth: 18, minHeight: 18),
                child: Text(
                  totalItemCount > 99 ? '99+' : '$totalItemCount',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 9.5,
                    fontWeight: FontWeight.bold,
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _ProductStickyActionBar extends StatelessWidget {
  final ValueNotifier<int> quantityNotifier;
  final Product product;
  final ValueChanged<int> onAddToCart;

  const _ProductStickyActionBar({
    required this.quantityNotifier,
    required this.product,
    required this.onAddToCart,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
      decoration: BoxDecoration(
        color: Colors.white,
        border: const Border(top: BorderSide(color: _kBorderLight)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 16,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: ValueListenableBuilder<int>(
          valueListenable: quantityNotifier,
          builder: (_, quantity, _) {
            final totalMoney = Money(amount: product.price * quantity);
            return Row(
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
                  decoration: BoxDecoration(
                    color: _kSurfaceMuted,
                    borderRadius: BorderRadius.circular(30),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _QuantityCircleButton(
                        icon: Icons.remove_rounded,
                        backgroundColor: Colors.white,
                        iconColor: quantity > 1 ? _kTextDark : _kTextMuted,
                        onTap: quantity > 1
                            ? () {
                                HapticFeedback.selectionClick();
                                quantityNotifier.value = quantity - 1;
                              }
                            : null,
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        child: Text(
                          '$quantity',
                          style: const TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w700,
                            color: _kTextDark,
                          ),
                        ),
                      ),
                      _QuantityCircleButton(
                        icon: Icons.add_rounded,
                        backgroundColor: _kDetailOrange,
                        iconColor: Colors.white,
                        onTap: () {
                          HapticFeedback.selectionClick();
                          quantityNotifier.value = quantity + 1;
                        },
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: SizedBox(
                    height: 50,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _kDetailOrange,
                        foregroundColor: Colors.white,
                        disabledBackgroundColor: Colors.grey.shade300,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(30),
                        ),
                      ),
                      onPressed: product.isOutOfStock
                          ? null
                          : () => onAddToCart(quantity),
                      child: Text(
                        product.isOutOfStock
                            ? 'អស់ស្តុក'
                            : 'បន្ថែមមុខម្ហូប  •  ${totalMoney.format(targetCurrency: Currency.usd)}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 14.5,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
