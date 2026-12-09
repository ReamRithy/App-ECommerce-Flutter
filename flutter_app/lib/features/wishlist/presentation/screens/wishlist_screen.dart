import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_app/core/theme/app_theme.dart';
import 'package:flutter_app/features/cart/presentation/providers/cart_provider.dart';
import 'package:flutter_app/features/catalog/domain/entities/product.dart';
import 'package:flutter_app/features/wishlist/presentation/providers/wishlist_provider.dart';
import 'package:flutter_app/shared/models/money.dart';

class WishlistScreen extends ConsumerWidget {
  const WishlistScreen({super.key});

  void _confirmClearWishlist(BuildContext context, WidgetRef ref) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('សម្អាតបញ្ជីចូលចិត្ត'),
        content: const Text('តើអ្នកពិតជាចង់លុបមុខម្ហូបទាំងអស់ចេញពីបញ្ជីចូលចិត្តមែនទេ?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('បោះបង់'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red.shade600,
              foregroundColor: Colors.white,
            ),
            onPressed: () {
              Navigator.pop(ctx);
              ref.read(wishlistProvider.notifier).clearWishlist();
            },
            child: const Text('សម្អាតទាំងអស់'),
          ),
        ],
      ),
    );
  }

  void _addAllAvailableToCart(BuildContext context, WidgetRef ref, List<Product> wishlist) {
    final available = wishlist.where((p) => !p.isOutOfStock).toList();
    if (available.isEmpty) {
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('មុខម្ហូបទាំងអស់ក្នុងបញ្ជីអស់ស្តុកហើយ')),
      );
      return;
    }
    final cartNotifier = ref.read(cartProvider.notifier);
    for (final product in available) {
      cartNotifier.addToCart(product);
    }
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('បានបន្ថែម ${available.length} មុខទៅក្នុងកន្ត្រកទំនិញ!'),
        backgroundColor: AppTheme.primaryColor,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final wishlist = ref.watch(wishlistProvider);
    final wishlistNotifier = ref.read(wishlistProvider.notifier);

    return Scaffold(
      backgroundColor: AppTheme.backgroundColor,
      appBar: AppBar(
        titleSpacing: 16,
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(7),
              decoration: BoxDecoration(
                color: Colors.red.shade50,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                Icons.favorite_rounded,
                color: Colors.red.shade600,
                size: 20,
              ),
            ),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'មុខម្ហូបដែលចូលចិត្ត',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 15.5,
                    color: AppTheme.textDark,
                  ),
                ),
                Text(
                  wishlist.isEmpty
                      ? 'Saved Dishes'
                      : '${wishlist.length} មុខត្រូវបានរក្សាទុក',
                  style: const TextStyle(
                    fontSize: 11,
                    color: AppTheme.textMuted,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ],
        ),
        actions: [
          if (wishlist.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: TextButton.icon(
                onPressed: () => _confirmClearWishlist(context, ref),
                style: TextButton.styleFrom(
                  foregroundColor: Colors.red.shade600,
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                ),
                icon: const Icon(Icons.delete_sweep_outlined, size: 18),
                label: const Text(
                  'សម្អាត',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                ),
              ),
            ),
        ],
      ),
      body: wishlist.isEmpty
          ? _WishlistEmptyState(onExploreTap: () => context.go('/catalog'))
          : Column(
              children: [
                // Quick Summary Action Bar
                Container(
                  margin: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppTheme.borderColor),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.025),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          'មុខម្ហូបសរុប ${wishlist.length} មុខ',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 13.5,
                            color: AppTheme.textDark,
                          ),
                        ),
                      ),
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppTheme.primaryColor,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                        onPressed: () => _addAllAvailableToCart(context, ref, wishlist),
                        icon: const Icon(Icons.add_shopping_cart_rounded, size: 16),
                        label: const Text(
                          'ដាក់ទាំងអស់ចូលកន្ត្រក',
                          style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold),
                        ),
                      ),
                    ],
                  ),
                ),

                Expanded(
                  child: ListView.separated(
                    scrollCacheExtent: const ScrollCacheExtent.pixels(500),
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
                    itemCount: wishlist.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 12),
                    itemBuilder: (context, index) {
                      final product = wishlist[index];
                      return _WishlistItemCard(
                        product: product,
                        onOpenDetail: () => context.push('/product/${product.id}'),
                        onAddToCart: product.isOutOfStock
                            ? null
                            : () {
                                HapticFeedback.lightImpact();
                                ref.read(cartProvider.notifier).addToCart(product);
                                ScaffoldMessenger.of(context).hideCurrentSnackBar();
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      'បានបន្ថែម ${product.displayName} ទៅក្នុងកន្ត្រក',
                                    ),
                                    backgroundColor: AppTheme.primaryColor,
                                    duration: const Duration(seconds: 1),
                                  ),
                                );
                              },
                        onRemove: () {
                          HapticFeedback.selectionClick();
                          wishlistNotifier.removeFromWishlist(product.id);
                        },
                      );
                    },
                  ),
                ),
              ],
            ),
    );
  }
}

class _WishlistItemCard extends StatelessWidget {
  final Product product;
  final VoidCallback onOpenDetail;
  final VoidCallback? onAddToCart;
  final VoidCallback onRemove;

  const _WishlistItemCard({
    required this.product,
    required this.onOpenDetail,
    required this.onAddToCart,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    final money = Money(amount: product.price);

    return RepaintBoundary(
      child: InkWell(
        onTap: onOpenDetail,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppTheme.borderColor),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.03),
                blurRadius: 10,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Row(
            children: [
              Stack(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: CachedNetworkImage(
                      imageUrl: product.primaryImage,
                      width: 86,
                      height: 86,
                      fit: BoxFit.cover,
                      memCacheWidth: 220,
                      memCacheHeight: 220,
                      fadeInDuration: const Duration(milliseconds: 120),
                    placeholder: (_, _) => Container(
                      width: 86,
                      height: 86,
                      color: const Color(0xFFF8FAFC),
                    ),
                    errorWidget: (_, _, _) => Container(
                      width: 86,
                      height: 86,
                      color: AppTheme.primarySubtle,
                      child: const Icon(Icons.restaurant, color: AppTheme.primaryColor),
                    ),
                  ),
                ),
                if (product.isOutOfStock)
                  Positioned.fill(
                    child: Container(
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.55),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Center(
                        child: Text(
                          'អស់ស្តុក',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    product.displayName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                      color: AppTheme.textDark,
                    ),
                  ),
                  if (product.displaySubtitle.isNotEmpty) ...[
                    const SizedBox(height: 1),
                    Text(
                      product.displaySubtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 11, color: AppTheme.textMuted),
                    ),
                  ],
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Text(
                        money.format(targetCurrency: Currency.usd),
                        style: const TextStyle(
                          color: AppTheme.primaryColor,
                          fontWeight: FontWeight.w900,
                          fontSize: 15,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: AppTheme.secondarySubtle,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          money.format(targetCurrency: Currency.khr),
                          style: const TextStyle(
                            color: AppTheme.secondaryDark,
                            fontSize: 10.5,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: product.isOutOfStock
                          ? Colors.red.shade50
                          : AppTheme.accentSubtle,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      product.isOutOfStock ? 'អស់ស្តុក' : 'មានស្រាប់ (${product.stock})',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.bold,
                        color: product.isOutOfStock
                            ? Colors.red.shade700
                            : AppTheme.accentColor,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 6),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                IconButton(
                  tooltip: 'ដកចេញពីចូលចិត្ត',
                  icon: Icon(Icons.favorite_rounded, color: Colors.red.shade600, size: 22),
                  onPressed: onRemove,
                ),
                InkWell(
                  onTap: onAddToCart,
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: onAddToCart == null
                          ? Colors.grey.shade200
                          : AppTheme.primarySubtle,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.add_shopping_cart_rounded,
                          size: 14,
                          color: onAddToCart == null
                              ? AppTheme.textMuted
                              : AppTheme.primaryColor,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          'កន្ត្រក',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: onAddToCart == null
                                ? AppTheme.textMuted
                                : AppTheme.primaryColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
      ),
    );
  }
}

class _WishlistEmptyState extends StatelessWidget {
  final VoidCallback onExploreTap;

  const _WishlistEmptyState({required this.onExploreTap});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 34),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: AppTheme.borderColor),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.03),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: Colors.red.shade50,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.favorite_border_rounded,
                  size: 46,
                  color: Colors.red.shade400,
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'មិនទាន់មានមុខម្ហូបរក្សាទុកទេ',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.textDark,
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'ចុចលើរូបបេះដូងនៅលើមុខម្ហូបណាមួយ ដើម្បីរក្សាទុក និងកុម្ម៉ង់ឡើងវិញយ៉ាងរហ័ស។',
                textAlign: TextAlign.center,
                style: TextStyle(color: AppTheme.textMuted, fontSize: 12.5, height: 1.45),
              ),
              const SizedBox(height: 20),
              ElevatedButton.icon(
                onPressed: onExploreTap,
                icon: const Icon(Icons.restaurant_menu_rounded, size: 18),
                label: const Text(
                  'រុករកមុខម្ហូបទាំងអស់',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
