import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_app/features/cart/presentation/providers/cart_provider.dart';
import 'package:flutter_app/features/catalog/domain/entities/product.dart';
import 'package:flutter_app/features/catalog/presentation/providers/catalog_provider.dart';
import 'package:flutter_app/features/wishlist/presentation/providers/wishlist_provider.dart';
import 'package:flutter_app/shared/models/money.dart';
import 'package:flutter_app/shared/widgets/app_back_button.dart';

const Color _kDetailOrange = Color(0xFFF95620);
const Color _kBadgeGreen = Color(0xFF52B756);
const Color _kBadgePurple = Color(0xFF8B5CF6);
const Color _kSurfaceMuted = Color(0xFFF5F6F8);
const Color _kTextDark = Color(0xFF1A1A1A);
const Color _kTextMuted = Color(0xFF8E929B);
const Color _kBorderLight = Color(0xFFECEEF2);

class ProductDetailScreen extends ConsumerStatefulWidget {
  final String productId;

  const ProductDetailScreen({super.key, required this.productId});

  @override
  ConsumerState<ProductDetailScreen> createState() => _ProductDetailScreenState();
}

class _ProductDetailScreenState extends ConsumerState<ProductDetailScreen> {
  int _quantity = 1;
  int _selectedImageIndex = 0;
  String? _selectedSpice;

  String _spiceLabelKm(String spice) {
    switch (spice.toLowerCase()) {
      case 'hot':
        return 'ហិរល្មម';
      case 'extra':
        return 'ហិរខ្លាំង';
      default:
        return 'ហិរតិច';
    }
  }

  Color _spiceColor(String spice) {
    switch (spice.toLowerCase()) {
      case 'hot':
        return _kDetailOrange;
      case 'extra':
        return Colors.red.shade700;
      default:
        return _kBadgeGreen;
    }
  }

  String _categoryNameKm(String categoryId) {
    switch (categoryId.toLowerCase()) {
      case 'specials':
        return 'ម្ហូបពិសេស';
      case 'duck-goose':
        return 'ទា និង ក្ងាន';
      case 'chicken':
        return 'មាន់ស្រែ';
      case 'pork':
        return 'សាច់ជ្រូក';
      case 'beef':
        return 'សាច់គោ';
      case 'eel-frog':
        return 'អន្ទង់ និង កង្កែប';
      case 'fish-crab':
        return 'ត្រី និង ក្តាម';
      case 'seafood':
        return 'គ្រឿងសមុទ្រ';
      case 'soups':
        return 'សម្ល និង ស៊ុប';
      case 'beverages':
        return 'ភេសជ្ជៈ';
      default:
        return 'ម្ហូបខ្មែរ';
    }
  }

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
    final productAsync = ref.watch(productDetailProvider(widget.productId));
    final cartNotifier = ref.read(cartProvider.notifier);

    return Scaffold(
      backgroundColor: Colors.white,
      body: productAsync.when(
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
                  Text('មិនអាចទាញទិន្នន័យបាន: $err', textAlign: TextAlign.center),
                  const SizedBox(height: 12),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(backgroundColor: _kDetailOrange),
                    onPressed: () => ref.invalidate(productDetailProvider(widget.productId)),
                    child: const Text('ព្យាយាមម្តងទៀត'),
                  ),
                ],
              ),
            ),
          ),
        ),
        data: (product) {
          final gallery = _resolveGalleryImages(product);
          final safeIndex = _selectedImageIndex.clamp(0, gallery.length - 1);
          final activeImage = gallery[safeIndex];
          final activeSpice = _selectedSpice ?? product.spiceLevel;
          final unitMoney = Money(amount: product.price);
          final totalMoney = Money(amount: product.price * _quantity);

          return Stack(
            children: [
              CustomScrollView(
                slivers: [
                  // 1. Top Full-Bleed Food Image + Floating Buttons + Thumbnail Strip
                  SliverAppBar(
                    expandedHeight: 330,
                    pinned: true,
                    backgroundColor: Colors.white,
                    surfaceTintColor: Colors.white,
                    leading: const AppBackButton(),
                    actions: [
                      Consumer(
                        builder: (context, ref, _) {
                          final isFavorite = ref.watch(
                            wishlistProvider.select(
                              (list) => list.any((p) => p.id == product.id),
                            ),
                          );
                          return _CircleHeaderAction(
                            icon: isFavorite
                                ? Icons.favorite_rounded
                                : Icons.favorite_border_rounded,
                            iconColor: isFavorite ? Colors.red : _kTextDark,
                            onTap: () => ref
                                .read(wishlistProvider.notifier)
                                .toggleWishlist(product),
                          );
                        },
                      ),
                      const SizedBox(width: 8),
                      const _DetailCartButton(),
                      const SizedBox(width: 12),
                    ],
                    flexibleSpace: FlexibleSpaceBar(
                      background: Stack(
                        fit: StackFit.expand,
                        children: [
                          CachedNetworkImage(
                            imageUrl: activeImage,
                            fit: BoxFit.cover,
                            memCacheWidth: 900,
                            fadeInDuration: const Duration(milliseconds: 140),
                            placeholder: (_, _) => Container(color: _kSurfaceMuted),
                            errorWidget: (_, _, _) => Container(
                              color: _kSurfaceMuted,
                              child: const Icon(Icons.restaurant, color: _kTextMuted, size: 64),
                            ),
                          ),
                          // Subtle bottom gradient for thumbnail pill contrast
                          Positioned(
                            left: 0,
                            right: 0,
                            bottom: 0,
                            height: 92,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: [
                                    Colors.transparent,
                                    Colors.black.withValues(alpha: 0.45),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          // Bottom Thumbnail Gallery Strip
                          Positioned(
                            left: 0,
                            right: 0,
                            bottom: 14,
                            child: Center(
                              child: _GalleryThumbnailStrip(
                                images: gallery,
                                selectedIndex: safeIndex,
                                onSelect: (idx) => setState(() => _selectedImageIndex = idx),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  // 2. Main Content Body
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 18, 20, 120),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Offer / Stock Pill + Rating Row
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                                decoration: BoxDecoration(
                                  color: product.isOutOfStock ? Colors.red.shade600 : _kBadgeGreen,
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      product.isOutOfStock
                                          ? Icons.error_outline_rounded
                                          : Icons.verified_rounded,
                                      color: Colors.white,
                                      size: 13,
                                    ),
                                    const SizedBox(width: 5),
                                    Text(
                                      product.isOutOfStock
                                          ? 'អស់ស្តុក'
                                          : product.isFeatured
                                              ? 'ម្ហូបពិសេស • មានស្រាប់'
                                              : 'មានស្រាប់ (${product.stock})',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 11,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Row(
                                children: [
                                  const Icon(Icons.star_rounded, color: Colors.amber, size: 19),
                                  const SizedBox(width: 4),
                                  Text(
                                    product.rating.toStringAsFixed(1),
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 13.5,
                                      color: _kTextDark,
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    '(${_formatReviewCount(product.reviewCount)})',
                                    style: const TextStyle(color: _kTextMuted, fontSize: 12.5),
                                  ),
                                ],
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),

                          // Dish Name + Veg/Spice Square Indicator
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      product.displayName,
                                      style: const TextStyle(
                                        fontSize: 21,
                                        fontWeight: FontWeight.bold,
                                        color: _kTextDark,
                                        height: 1.25,
                                      ),
                                    ),
                                    if (product.displaySubtitle.isNotEmpty) ...[
                                      const SizedBox(height: 2),
                                      Text(
                                        product.displaySubtitle,
                                        style: const TextStyle(
                                          fontSize: 13,
                                          color: _kTextMuted,
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                              const SizedBox(width: 10),
                              _SpiceSquareBadge(color: _spiceColor(activeSpice)),
                            ],
                          ),
                          const SizedBox(height: 16),

                          // Restaurant Info Card (matching Free Delivery + Store Card)
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(color: _kBorderLight),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.035),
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
                                    width: 64,
                                    height: 64,
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, _, _) => Container(
                                      width: 64,
                                      height: 64,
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
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 3,
                                        ),
                                        decoration: BoxDecoration(
                                          color: _kBadgePurple,
                                          borderRadius: BorderRadius.circular(20),
                                        ),
                                        child: const Text(
                                          'ដឹកជញ្ជូនរហ័ស',
                                          style: TextStyle(
                                            color: Colors.white,
                                            fontSize: 10.5,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(height: 5),
                                      const Text(
                                        'ភោជនីយដ្ឋាន ភូមិយើង',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 14.5,
                                          color: _kTextDark,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Row(
                                        children: const [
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
                                                fontSize: 11.5,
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
                          const SizedBox(height: 18),

                          // 2-Column Metadata Strip (Cooking Time | Cuisine)
                          Container(
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            decoration: const BoxDecoration(
                              border: Border(
                                top: BorderSide(color: _kBorderLight),
                                bottom: BorderSide(color: _kBorderLight),
                              ),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: _MetadataColumn(
                                    icon: Icons.schedule_rounded,
                                    label: 'រយៈពេលចម្អិន',
                                    value: '១៥-២៥ នាទី',
                                  ),
                                ),
                                Container(width: 1, height: 38, color: _kBorderLight),
                                Expanded(
                                  child: _MetadataColumn(
                                    icon: Icons.room_service_outlined,
                                    label: 'ប្រភេទម្ហូប',
                                    value: _categoryNameKm(product.categoryId),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 18),

                          // Interactive Horizontal Selector Cards (Spice Level + Price)
                          Row(
                            children: [
                              const Text(
                                'ជ្រើសរើសកម្រិតហិរ : ',
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 14.5,
                                  color: _kTextDark,
                                ),
                              ),
                              Text(
                                _spiceLabelKm(activeSpice),
                                style: const TextStyle(
                                  fontSize: 14,
                                  color: _kTextMuted,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: _OptionPriceCard(
                                  title: '🌿 ហិរតិច',
                                  subtitle: unitMoney.format(targetCurrency: Currency.usd),
                                  selected: activeSpice.toLowerCase() == 'mild',
                                  onTap: () => setState(() => _selectedSpice = 'mild'),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: _OptionPriceCard(
                                  title: '🌶️ ហិរល្មម',
                                  subtitle: unitMoney.format(targetCurrency: Currency.usd),
                                  selected: activeSpice.toLowerCase() == 'hot',
                                  onTap: () => setState(() => _selectedSpice = 'hot'),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: _OptionPriceCard(
                                  title: '🔥 ហិរខ្លាំង',
                                  subtitle: unitMoney.format(targetCurrency: Currency.usd),
                                  selected: activeSpice.toLowerCase() == 'extra',
                                  onTap: () => setState(() => _selectedSpice = 'extra'),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 20),

                          // Dish Description
                          const Text(
                            'ការពិពណ៌នាមុខម្ហូប',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 14.5,
                              color: _kTextDark,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            product.descKm.isNotEmpty ? product.descKm : product.description,
                            style: const TextStyle(
                              color: Color(0xFF475569),
                              fontSize: 13.5,
                              height: 1.5,
                            ),
                          ),
                          if (product.descEn.isNotEmpty) ...[
                            const SizedBox(height: 6),
                            Text(
                              product.descEn,
                              style: const TextStyle(
                                color: _kTextMuted,
                                fontSize: 12.5,
                                height: 1.4,
                              ),
                            ),
                          ],
                          const SizedBox(height: 10),
                          Text(
                            'តម្លៃជាប្រាក់រៀល: ${unitMoney.format(targetCurrency: Currency.khr)}',
                            style: const TextStyle(
                              color: _kTextMuted,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),

              // 3. Sticky Bottom Action Bar (- 1 + Pill & Orange Add Item Pill)
              Positioned(
                bottom: 0,
                left: 0,
                right: 0,
                child: Container(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    border: const Border(top: BorderSide(color: _kBorderLight)),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.06),
                        blurRadius: 12,
                        offset: const Offset(0, -4),
                      ),
                    ],
                  ),
                  child: SafeArea(
                    top: false,
                    child: Row(
                      children: [
                        // Quantity Pill (- 1 +)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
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
                                iconColor: _quantity > 1 ? _kTextDark : _kTextMuted,
                                onTap: _quantity > 1
                                    ? () => setState(() => _quantity--)
                                    : null,
                              ),
                              Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 14),
                                child: Text(
                                  '$_quantity',
                                  style: const TextStyle(
                                    fontSize: 15.5,
                                    fontWeight: FontWeight.bold,
                                    color: _kTextDark,
                                  ),
                                ),
                              ),
                              _QuantityCircleButton(
                                icon: Icons.add_rounded,
                                backgroundColor: _kDetailOrange,
                                iconColor: Colors.white,
                                onTap: () => setState(() => _quantity++),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),

                        // Big Orange Pill CTA ("Add item  $X.XX")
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
                                  : () {
                                      cartNotifier.addToCart(product, quantity: _quantity);
                                    },
                              child: Text(
                                product.isOutOfStock
                                    ? 'អស់ស្តុក'
                                    : 'បន្ថែមមុខម្ហូប  ${totalMoney.format(targetCurrency: Currency.usd)}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 14.5,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          );
        },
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
              duration: const Duration(milliseconds: 160),
              margin: EdgeInsets.only(right: index < images.length.clamp(1, 5) - 1 ? 6 : 0),
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: isSelected ? Colors.white : Colors.white.withValues(alpha: 0.35),
                  width: isSelected ? 2 : 1,
                ),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: CachedNetworkImage(
                  imageUrl: images[index],
                  fit: BoxFit.cover,
                  memCacheWidth: 140,
                  errorWidget: (_, _, _) => Container(
                    color: Colors.white24,
                    child: const Icon(Icons.restaurant, color: Colors.white, size: 18),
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

class _SpiceSquareBadge extends StatelessWidget {
  final Color color;

  const _SpiceSquareBadge({required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 22,
      height: 22,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(5),
        border: Border.all(color: color, width: 1.6),
      ),
      child: Center(
        child: Container(
          width: 9,
          height: 9,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
          ),
        ),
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
            color: _kSurfaceMuted,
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
                  fontWeight: FontWeight.bold,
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

class _OptionPriceCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;

  const _OptionPriceCard({
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
        decoration: BoxDecoration(
          color: selected ? _kDetailOrange : _kSurfaceMuted,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          children: [
            Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: selected ? Colors.white.withValues(alpha: 0.92) : _kTextMuted,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              subtitle,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.bold,
                color: selected ? Colors.white : _kTextDark,
              ),
            ),
          ],
        ),
      ),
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
    final totalItemCount = ref.watch(cartProvider.select((c) => c.totalItemCount));

    return Center(
      widthFactor: 1.0,
      heightFactor: 1.0,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.center,
        children: [
          Material(
            color: Colors.white,
            shape: const CircleBorder(
              side: BorderSide(color: Color(0xFFEAECEF), width: 1),
            ),
            elevation: 2,
            shadowColor: Colors.black.withValues(alpha: 0.12),
            child: InkWell(
              onTap: () => context.push('/cart'),
              customBorder: const CircleBorder(),
              child: const SizedBox(
                width: 40,
                height: 40,
                child: Icon(Icons.shopping_bag_outlined, color: _kTextDark, size: 20),
              ),
            ),
          ),
          if (totalItemCount > 0)
            Positioned(
              right: -2,
              top: -2,
              child: IgnorePointer(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                  decoration: BoxDecoration(
                    color: _kDetailOrange,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: Colors.white, width: 1.5),
                  ),
                  constraints: const BoxConstraints(minWidth: 19, minHeight: 19),
                  child: Center(
                    child: Text(
                      totalItemCount > 99 ? '99+' : '$totalItemCount',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 9.5,
                        fontWeight: FontWeight.bold,
                        height: 1.1,
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
