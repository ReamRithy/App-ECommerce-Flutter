import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_app/core/theme/app_theme.dart';
import 'package:flutter_app/features/cart/presentation/providers/cart_provider.dart';
import 'package:flutter_app/features/catalog/domain/entities/category.dart';
import 'package:flutter_app/features/catalog/presentation/providers/catalog_provider.dart';
import 'package:flutter_app/shared/widgets/product_card.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final productsAsync = ref.watch(productsProvider);
    final categoriesAsync = ref.watch(categoriesProvider);
    final featuredAsync = ref.watch(featuredDishesProvider);
    final selectedCatId = ref.watch(selectedCategoryIdProvider);

    return Scaffold(
      backgroundColor: AppTheme.backgroundColor,
      appBar: AppBar(
        titleSpacing: 16,
        title: const _BrandHeader(),
        actions: [
          IconButton(
            icon: const Icon(Icons.search_rounded, color: AppTheme.textDark),
            tooltip: 'ស្វែងរកមុខម្ហូប',
            onPressed: () => context.go('/catalog'),
          ),
          IconButton(
            icon: const Icon(Icons.qr_code_scanner_rounded, color: AppTheme.textDark),
            tooltip: 'ស្កេនកូដម្ហូប',
            onPressed: () => context.go('/scan'),
          ),
          const _HomeCartButton(),
          const SizedBox(width: 8),
        ],
      ),
      body: RefreshIndicator(
        color: AppTheme.primaryColor,
        onRefresh: () async {
          ref.read(catalogRepositoryProvider).clearCache();
          ref.invalidate(productsProvider);
          ref.invalidate(categoriesProvider);
          ref.invalidate(featuredDishesProvider);
        },
        child: CustomScrollView(
          scrollCacheExtent: const ScrollCacheExtent.pixels(600),
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
              sliver: SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // 1. Editorial Khmer Royal Hero Banner
                    _HeroShowcaseCard(
                      onBrowseMenu: () => context.go('/catalog'),
                      onTrackOrder: () => context.push('/orders'),
                    ),
                    const SizedBox(height: 14),

                    // 2. Quick Action Bento Cards (Menu, Scan, Orders)
                    _QuickActionsRow(
                      onMenuTap: () => context.go('/catalog'),
                      onScanTap: () => context.go('/scan'),
                      onOrdersTap: () => context.push('/orders'),
                    ),
                    const SizedBox(height: 14),

                    // 3. Compact Promo & Voucher Card
                    const _PromoVoucherCard(),
                    const SizedBox(height: 22),

                    // 4. Chef's Specials Spotlight Carousel
                    _SectionHeader(
                      title: 'មុខម្ហូបប្រចាំហាង',
                      subtitle: 'រសជាតិពេញនិយមណែនាំដោយចុងភៅ',
                      icon: Icons.workspace_premium_rounded,
                      iconColor: AppTheme.secondaryDark,
                      actionLabel: 'មើលទាំងអស់',
                      onAction: () => context.go('/catalog'),
                    ),
                    const SizedBox(height: 12),
                    featuredAsync.when(
                      loading: () => const Center(
                        child: Padding(
                          padding: EdgeInsets.all(24),
                          child: CircularProgressIndicator(),
                        ),
                      ),
                      error: (_, _) => const SizedBox.shrink(),
                      data: (featuredDishes) {
                        if (featuredDishes.isEmpty) return const SizedBox.shrink();
                        final count = featuredDishes.length > 8 ? 8 : featuredDishes.length;
                        return SizedBox(
                          height: 244,
                          child: ListView.separated(
                            scrollDirection: Axis.horizontal,
                            scrollCacheExtent: const ScrollCacheExtent.pixels(400),
                            itemCount: count,
                            separatorBuilder: (_, _) => const SizedBox(width: 12),
                            itemBuilder: (context, index) => SizedBox(
                              width: 175,
                              child: ProductCard(product: featuredDishes[index]),
                            ),
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 24),

                    // 5. Interactive Category Filter attached directly to Menu Grid
                    _SectionHeader(
                      title: 'ម៉ឺនុយម្ហូបតាមប្រភេទ',
                      subtitle: 'ជ្រើសរើសប្រភេទដើម្បីបង្ហាញមុខម្ហូបភ្លាមៗ',
                      icon: Icons.restaurant_menu_rounded,
                      iconColor: AppTheme.primaryColor,
                      actionLabel: 'ចូលកាតាឡុក',
                      onAction: () => context.go('/catalog'),
                    ),
                    const SizedBox(height: 12),
                    categoriesAsync.when(
                      loading: () => const SizedBox(
                        height: 44,
                        child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
                      ),
                      error: (_, _) => const SizedBox.shrink(),
                      data: (categories) => _CategoryChipsRow(
                        categories: categories,
                        selectedCatId: selectedCatId,
                        onSelect: (id) =>
                            ref.read(selectedCategoryIdProvider.notifier).select(id),
                      ),
                    ),
                    const SizedBox(height: 14),
                  ],
                ),
              ),
            ),

            // 6. Lazy Menu Grid
            ...productsAsync.when(
              loading: () => const [
                SliverToBoxAdapter(
                  child: Center(
                    child: Padding(
                      padding: EdgeInsets.all(32),
                      child: CircularProgressIndicator(),
                    ),
                  ),
                ),
              ],
              error: (err, _) => [
                SliverToBoxAdapter(
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        children: [
                          const Icon(Icons.wifi_off_rounded, size: 42, color: AppTheme.textMuted),
                          const SizedBox(height: 8),
                          Text(
                            'មិនអាចទាញទិន្នន័យបាន: $err',
                            textAlign: TextAlign.center,
                            style: const TextStyle(color: AppTheme.textMuted),
                          ),
                          const SizedBox(height: 10),
                          ElevatedButton.icon(
                            onPressed: () {
                              ref.read(catalogRepositoryProvider).clearCache();
                              ref.invalidate(productsProvider);
                            },
                            icon: const Icon(Icons.refresh),
                            label: const Text('ព្យាយាមម្តងទៀត'),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
              data: (products) {
                if (products.isEmpty) {
                  return const [
                    SliverToBoxAdapter(
                      child: Center(
                        child: Padding(
                          padding: EdgeInsets.all(40),
                          child: Text(
                            'មិនមានមុខម្ហូបក្នុងប្រភេទនេះនៅឡើយទេ',
                            style: TextStyle(color: AppTheme.textMuted),
                          ),
                        ),
                      ),
                    ),
                  ];
                }
                final count = products.length > 12 ? 12 : products.length;
                return [
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                    sliver: SliverGrid(
                      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 2,
                        childAspectRatio: 0.68,
                        crossAxisSpacing: 12,
                        mainAxisSpacing: 12,
                      ),
                      delegate: SliverChildBuilderDelegate(
                        (context, index) => ProductCard(product: products[index]),
                        childCount: count,
                      ),
                    ),
                  ),
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 2, 16, 20),
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppTheme.primaryColor,
                          side: const BorderSide(color: AppTheme.primaryColor),
                          padding: const EdgeInsets.symmetric(vertical: 13),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        ),
                        onPressed: () => context.go('/catalog'),
                        icon: const Icon(Icons.explore_outlined, size: 18),
                        label: Text(
                          products.length > 12
                              ? 'មើលមុខម្ហូបទាំងអស់ (${products.length} មុខ)'
                              : 'បើកទំព័រមុខម្ហូបពេញលេញ',
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5),
                        ),
                      ),
                    ),
                  ),
                ];
              },
            ),

            // 7. Restaurant Story, Quality Promise & Kitchen Info Footer
            const SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.fromLTRB(16, 0, 16, 28),
                child: _KitchenInfoFooterCard(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BrandHeader extends StatelessWidget {
  const _BrandHeader();

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: AppTheme.secondaryColor, width: 2),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.08),
                blurRadius: 4,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: ClipOval(
            child: Image.asset(
              'assets/images/phum_yeung_logo.jpg',
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => Container(
                color: AppTheme.primaryColor,
                child: const Icon(Icons.restaurant, color: Colors.white, size: 22),
              ),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'ភោជនីយដ្ឋាន ភូមិយើង',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 15.5,
                  color: AppTheme.textDark,
                ),
              ),
              Row(
                children: [
                  Container(
                    width: 7,
                    height: 7,
                    decoration: const BoxDecoration(
                      color: AppTheme.accentColor,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 5),
                  const Expanded(
                    child: Text(
                      'បើកបម្រើរៀងរាល់ថ្ងៃ • 07:00 - 21:00',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        color: AppTheme.textMuted,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _HeroShowcaseCard extends StatelessWidget {
  final VoidCallback onBrowseMenu;
  final VoidCallback onTrackOrder;

  const _HeroShowcaseCard({
    required this.onBrowseMenu,
    required this.onTrackOrder,
  });

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: Container(
        width: double.infinity,
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [AppTheme.primaryDark, AppTheme.primaryColor, Color(0xFF9C1633)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          border: Border.all(
            color: AppTheme.secondaryColor.withValues(alpha: 0.45),
            width: 1,
          ),
          boxShadow: [
            BoxShadow(
              color: AppTheme.primaryColor.withValues(alpha: 0.28),
              blurRadius: 18,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Stack(
          children: [
            Positioned(
              right: -28,
              top: -28,
              child: Container(
                width: 135,
                height: 135,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppTheme.secondaryLight.withValues(alpha: 0.14),
                ),
              ),
            ),
            Positioned(
              left: -24,
              bottom: -36,
              child: Container(
                width: 110,
                height: 110,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withValues(alpha: 0.06),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: Colors.white.withValues(alpha: 0.22)),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: const [
                            Icon(Icons.auto_awesome, color: AppTheme.secondaryLight, size: 13),
                            SizedBox(width: 5),
                            Text(
                              'ស្នាដៃចុងភៅខ្មែរពិតៗ',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                        decoration: BoxDecoration(
                          color: AppTheme.secondaryColor.withValues(alpha: 0.24),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: AppTheme.secondaryLight.withValues(alpha: 0.5)),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: const [
                            Icon(Icons.delivery_dining_rounded,
                                color: AppTheme.secondaryLight, size: 14),
                            SizedBox(width: 4),
                            Text(
                              '២៥-៣៥ នាទី',
                              style: TextStyle(
                                color: AppTheme.secondaryLight,
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    'ម្ហូបខ្មែរប្រពៃណី\nចម្អិនថ្មីៗរាល់ថ្ងៃ',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 22,
                      fontWeight: FontWeight.w900,
                      height: 1.32,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'ជ្រើសរើសមុខម្ហូបបុរាណ និងម្ហូបពិសេសប្រចាំហាង វេចខ្ចប់រក្សាកម្ដៅ និងទូទាត់ងាយស្រួលតាម Bakong KHQR ។',
                    style: TextStyle(
                      color: Colors.white70,
                      fontSize: 12.5,
                      height: 1.45,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppTheme.secondaryColor,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            elevation: 2,
                          ),
                          onPressed: onBrowseMenu,
                          icon: const Icon(Icons.restaurant_menu, size: 17),
                          label: const Text(
                            'បើកម៉ឺនុយទាំងអស់',
                            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.white,
                            side: const BorderSide(color: Colors.white70, width: 1.3),
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          onPressed: onTrackOrder,
                          icon: const Icon(Icons.local_shipping_outlined, size: 17),
                          label: const Text(
                            'តាមដានការកុម្ម៉ង់',
                            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        _heroHighlight('១៦០+ មុខ', 'មុខម្ហូបខ្មែរ'),
                        Container(width: 1, height: 24, color: Colors.white24),
                        _heroHighlight('១០០%', 'គ្រឿងផ្សំស្រស់'),
                        Container(width: 1, height: 24, color: Colors.white24),
                        _heroHighlight('KHQR', 'ទូទាត់រហ័ស'),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _heroHighlight(String title, String subtitle) {
    return Column(
      children: [
        Text(
          title,
          style: const TextStyle(
            color: AppTheme.secondaryLight,
            fontSize: 14,
            fontWeight: FontWeight.w900,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          subtitle,
          style: const TextStyle(color: Colors.white70, fontSize: 10.5),
        ),
      ],
    );
  }
}

class _QuickActionsRow extends StatelessWidget {
  final VoidCallback onMenuTap;
  final VoidCallback onScanTap;
  final VoidCallback onOrdersTap;

  const _QuickActionsRow({
    required this.onMenuTap,
    required this.onScanTap,
    required this.onOrdersTap,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: _QuickActionCard(
            icon: Icons.menu_book_rounded,
            title: 'ម៉ឺនុយម្ហូប',
            subtitle: 'មុខម្ហូបទាំងអស់',
            color: AppTheme.primaryColor,
            onTap: onMenuTap,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _QuickActionCard(
            icon: Icons.qr_code_scanner_rounded,
            title: 'ស្កេន QR',
            subtitle: 'ស្វែងរកតាមកូដ',
            color: AppTheme.secondaryDark,
            onTap: onScanTap,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _QuickActionCard(
            icon: Icons.receipt_long_rounded,
            title: 'ការកុម្ម៉ង់',
            subtitle: 'ពិនិត្យស្ថានភាព',
            color: AppTheme.accentColor,
            onTap: onOrdersTap,
          ),
        ),
      ],
    );
  }
}

class _QuickActionCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;
  final VoidCallback onTap;

  const _QuickActionCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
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
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: color, size: 20),
            ),
            const SizedBox(height: 8),
            Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 12.5,
                color: AppTheme.textDark,
              ),
            ),
            const SizedBox(height: 1),
            Text(
              subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 10.5,
                color: AppTheme.textMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PromoVoucherCard extends StatelessWidget {
  const _PromoVoucherCard();

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () {
        Clipboard.setData(const ClipboardData(text: 'PHUM10'));
        ScaffoldMessenger.of(context).hideCurrentSnackBar();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('🎁 បានចម្លងកូដបញ្ចុះតម្លៃ PHUM10 រួចរាល់!'),
            backgroundColor: AppTheme.primaryColor,
            duration: Duration(seconds: 2),
          ),
        );
      },
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: AppTheme.secondarySubtle,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppTheme.secondaryColor.withValues(alpha: 0.5)),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(9),
              decoration: BoxDecoration(
                color: AppTheme.secondaryColor,
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(Icons.local_offer_rounded, color: Colors.white, size: 18),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: const [
                  Text(
                    'ប្រូម៉ូសិនពិសេស បញ្ចុះតម្លៃ ១០%',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                      color: AppTheme.textDark,
                    ),
                  ),
                  SizedBox(height: 2),
                  Text(
                    'ប្រើកូដ PHUM10 ឬ FREESHIP ពេលទូទាត់',
                    style: TextStyle(
                      fontSize: 11,
                      color: AppTheme.textMuted,
                    ),
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppTheme.secondaryColor.withValues(alpha: 0.45)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: const [
                  Text(
                    'PHUM10',
                    style: TextStyle(
                      color: AppTheme.primaryColor,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  SizedBox(width: 4),
                  Icon(Icons.copy_rounded, size: 13, color: AppTheme.primaryColor),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final Color iconColor;
  final String actionLabel;
  final VoidCallback onAction;

  const _SectionHeader({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.iconColor,
    required this.actionLabel,
    required this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Container(
          padding: const EdgeInsets.all(7),
          decoration: BoxDecoration(
            color: iconColor.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, color: iconColor, size: 19),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 15.5,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.textDark,
                ),
              ),
              Text(
                subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 11,
                  color: AppTheme.textMuted,
                ),
              ),
            ],
          ),
        ),
        TextButton(
          onPressed: onAction,
          style: TextButton.styleFrom(
            foregroundColor: AppTheme.primaryColor,
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                actionLabel,
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
              ),
              const SizedBox(width: 2),
              const Icon(Icons.chevron_right_rounded, size: 16),
            ],
          ),
        ),
      ],
    );
  }
}

class _CategoryChipsRow extends StatelessWidget {
  final List<Category> categories;
  final String selectedCatId;
  final ValueChanged<String> onSelect;

  const _CategoryChipsRow({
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
      height: 44,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: categories.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final cat = categories[index];
          final isSelected = selectedCatId == cat.id;

          return InkWell(
            onTap: () => onSelect(cat.id),
            borderRadius: BorderRadius.circular(14),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
              decoration: BoxDecoration(
                color: isSelected ? AppTheme.primaryColor : Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: isSelected ? AppTheme.primaryColor : AppTheme.borderColor,
                ),
                boxShadow: isSelected
                    ? [
                        BoxShadow(
                          color: AppTheme.primaryColor.withValues(alpha: 0.22),
                          blurRadius: 8,
                          offset: const Offset(0, 3),
                        ),
                      ]
                    : null,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    _iconForCategory(cat.id),
                    size: 15,
                    color: isSelected ? AppTheme.secondaryLight : AppTheme.primaryColor,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    cat.nameKm,
                    style: TextStyle(
                      fontSize: 12.5,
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

class _KitchenInfoFooterCard extends StatelessWidget {
  const _KitchenInfoFooterCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppTheme.borderColor),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.025),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppTheme.primarySubtle,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.storefront_rounded, color: AppTheme.primaryColor, size: 20),
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Text(
                  'ព័ត៌មានផ្ទះបាយ និងការធានាគុណភាព',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                    color: AppTheme.textDark,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          const _FooterInfoRow(
            icon: Icons.eco_rounded,
            color: AppTheme.accentColor,
            text: 'បន្លែសរីរាង្គ សាច់ស្រស់រាល់ថ្ងៃ និងចម្អិនភ្លាមៗតាមការកុម្ម៉ង់',
          ),
          const SizedBox(height: 8),
          const _FooterInfoRow(
            icon: Icons.schedule_rounded,
            color: AppTheme.secondaryDark,
            text: 'បើកបម្រើរៀងរាល់ថ្ងៃ ចាប់ពីម៉ោង ៧:០០ ព្រឹក ដល់ ៩:០០ យប់',
          ),
          const SizedBox(height: 8),
          const _FooterInfoRow(
            icon: Icons.location_on_rounded,
            color: AppTheme.primaryColor,
            text: 'ផ្លូវ 271 កែងផ្លូវ 371 សង្កាត់បឹងទំពុន រាជធានីភ្នំពេញ • ☎️ 012 345 678',
          ),
        ],
      ),
    );
  }
}

class _FooterInfoRow extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String text;

  const _FooterInfoRow({
    required this.icon,
    required this.color,
    required this.text,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 16, color: color),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(fontSize: 12, color: AppTheme.textMuted, height: 1.4),
          ),
        ),
      ],
    );
  }
}

class _HomeCartButton extends ConsumerWidget {
  const _HomeCartButton();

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
