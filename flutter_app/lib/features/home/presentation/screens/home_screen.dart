import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_app/features/auth/presentation/providers/customer_auth_provider.dart';
import 'package:flutter_app/features/cart/presentation/providers/cart_provider.dart';
import 'package:flutter_app/features/catalog/domain/entities/category.dart';
import 'package:flutter_app/features/catalog/domain/entities/product.dart';
import 'package:flutter_app/features/catalog/presentation/providers/catalog_provider.dart';
import 'package:flutter_app/features/wishlist/presentation/providers/wishlist_provider.dart';
import 'package:flutter_app/shared/models/money.dart';

const Color _kAccentOrange = Color(0xFFF95620);
const Color _kAccentOrangeDark = Color(0xFFE04312);
const Color _kCanvasBg = Color(0xFFF9F9FB);
const Color _kBadgeGreen = Color(0xFF52B756);
const Color _kTextPrimary = Color(0xFF1A1A1A);
const Color _kTextSecondary = Color(0xFF8E929B);

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  void _copyPromoAndGo(BuildContext context, String code) {
    Clipboard.setData(ClipboardData(text: code));
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('🎁 បានចម្លងកូដបញ្ចុះតម្លៃ $code រួចរាល់!'),
        backgroundColor: _kAccentOrange,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final productsAsync = ref.watch(productsProvider);
    final categoriesAsync = ref.watch(categoriesProvider);
    final featuredAsync = ref.watch(featuredDishesProvider);
    final selectedCatId = ref.watch(selectedCategoryIdProvider);
    final userSummary = ref.watch(
      customerAuthProvider.select((s) => (s.user?.name, s.user?.address)),
    );

    final userName = userSummary.$1;
    final userAddr = userSummary.$2;
    final locationText =
        (userAddr != null && userAddr.isNotEmpty) ? userAddr : 'ភ្នំពេញ, កម្ពុជា';

    return Scaffold(
      backgroundColor: _kCanvasBg,
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          color: _kAccentOrange,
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
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                sliver: SliverToBoxAdapter(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // 1. Top Location Header + Circular Avatar & Bell/Cart
                      _TopLocationHeader(
                        userName: userName,
                        locationText: locationText,
                        onProfileTap: () => context.go('/profile'),
                        onLocationTap: () {
                          ScaffoldMessenger.of(context).hideCurrentSnackBar();
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('📍 ទីតាំងដឹកជញ្ជូន៖ $locationText'),
                              backgroundColor: _kAccentOrange,
                              duration: const Duration(seconds: 2),
                            ),
                          );
                        },
                        onOrdersTap: () => context.push('/orders'),
                      ),
                      const SizedBox(height: 16),

                      // 2. Pill Search Bar + Circular Orange Filter Button
                      _SearchAndFilterRow(
                        onSearchTap: () => context.go('/catalog'),
                        onFilterTap: () => context.go('/catalog'),
                      ),
                      const SizedBox(height: 20),

                      // 3. Exclusive Offers Header + Swipeable Orange Banner + Dots
                      _RefSectionHeader(
                        title: 'ប្រូម៉ូសិនពិសេស',
                        actionLabel: 'មើលទាំងអស់',
                        onAction: () => context.go('/catalog'),
                      ),
                      const SizedBox(height: 12),
                      featuredAsync.when(
                        loading: () => const _OfferBannerSkeleton(),
                        error: (_, _) => _ExclusiveOffersCarousel(
                          dishes: productsAsync.asData?.value ?? const [],
                          onGetNow: (code) => _copyPromoAndGo(context, code),
                        ),
                        data: (featured) => _ExclusiveOffersCarousel(
                          dishes: featured.isNotEmpty
                              ? featured
                              : (productsAsync.asData?.value ?? const []),
                          onGetNow: (code) => _copyPromoAndGo(context, code),
                        ),
                      ),
                      const SizedBox(height: 20),

                      // 4. Explore Categories Header + Pill Chips
                      _RefSectionHeader(
                        title: 'ប្រភេទមុខម្ហូប',
                        actionLabel: 'មើលទាំងអស់',
                        onAction: () => context.go('/catalog'),
                      ),
                      const SizedBox(height: 12),
                      categoriesAsync.when(
                        loading: () => const SizedBox(
                          height: 46,
                          child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
                        ),
                        error: (_, _) => const SizedBox.shrink(),
                        data: (categories) => _PillCategoriesBar(
                          categories: categories,
                          selectedCatId: selectedCatId,
                          onSelect: (id) =>
                              ref.read(selectedCategoryIdProvider.notifier).select(id),
                        ),
                      ),
                      const SizedBox(height: 22),

                      // 5. Popular Dishes Header + Horizontal Cards
                      _RefSectionHeader(
                        title: 'មុខម្ហូបពេញនិយម',
                        actionLabel: 'មើលទាំងអស់',
                        onAction: () => context.go('/catalog'),
                      ),
                      const SizedBox(height: 12),
                      featuredAsync.when(
                        loading: () => const SizedBox(
                          height: 215,
                          child: Center(
                            child: CircularProgressIndicator(color: _kAccentOrange),
                          ),
                        ),
                        error: (_, _) => const SizedBox.shrink(),
                        data: (featured) {
                          final fallbackProducts = productsAsync.asData?.value ?? const <Product>[];
                          final popularSource = featured.isNotEmpty ? featured : fallbackProducts;
                          if (popularSource.isEmpty) return const SizedBox.shrink();
                          final popularList = popularSource.take(8).toList();
                          return SizedBox(
                            height: 218,
                            child: ListView.separated(
                              scrollDirection: Axis.horizontal,
                              scrollCacheExtent: const ScrollCacheExtent.pixels(400),
                              itemCount: popularList.length,
                              separatorBuilder: (_, _) => const SizedBox(width: 12),
                              itemBuilder: (context, index) {
                                final dish = popularList[index];
                                return SizedBox(
                                  width: 190,
                                  child: _ReferenceDishCard(
                                    product: dish,
                                    discountLabel: index.isEven ? 'បញ្ចុះ 20%' : 'បញ្ចុះ 10%',
                                    onTap: () => context.push('/product/${dish.id}'),
                                  ),
                                );
                              },
                            ),
                          );
                        },
                      ),
                      const SizedBox(height: 22),

                      // 6. All Menu Dishes Header (Filtered by Selected Category Pill)
                      _RefSectionHeader(
                        title: 'មុខម្ហូបទាំងអស់',
                        actionLabel: 'មើលទាំងអស់',
                        onAction: () => context.go('/catalog'),
                      ),
                      const SizedBox(height: 12),
                    ],
                  ),
                ),
              ),

              // 7. Lazy 2-Column Grid using the clean Reference Dish Card
              ...productsAsync.when(
                loading: () => const [
                  SliverToBoxAdapter(
                    child: Center(
                      child: Padding(
                        padding: EdgeInsets.all(32),
                        child: CircularProgressIndicator(color: _kAccentOrange),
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
                            const Icon(Icons.wifi_off_rounded, size: 42, color: _kTextSecondary),
                            const SizedBox(height: 8),
                            Text(
                              'មិនអាចទាញទិន្នន័យបាន: $err',
                              textAlign: TextAlign.center,
                              style: const TextStyle(color: _kTextSecondary),
                            ),
                            const SizedBox(height: 10),
                            ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(backgroundColor: _kAccentOrange),
                              onPressed: () {
                                ref.read(catalogRepositoryProvider).clearCache();
                                ref.invalidate(productsProvider);
                              },
                              icon: const Icon(Icons.refresh_rounded),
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
                              style: TextStyle(color: _kTextSecondary),
                            ),
                          ),
                        ),
                      ),
                    ];
                  }
                  final count = products.length > 10 ? 10 : products.length;
                  return [
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 26),
                      sliver: SliverGrid(
                        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 2,
                          childAspectRatio: 0.78,
                          crossAxisSpacing: 12,
                          mainAxisSpacing: 12,
                        ),
                        delegate: SliverChildBuilderDelegate(
                          (context, index) {
                            final dish = products[index];
                            return _ReferenceDishCard(
                              product: dish,
                              discountLabel: dish.isFeatured ? 'លក់ដាច់' : null,
                              onTap: () => context.push('/product/${dish.id}'),
                            );
                          },
                          childCount: count,
                          addAutomaticKeepAlives: false,
                        ),
                      ),
                    ),
                  ];
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TopLocationHeader extends StatelessWidget {
  final String? userName;
  final String locationText;
  final VoidCallback onProfileTap;
  final VoidCallback onLocationTap;
  final VoidCallback onOrdersTap;

  const _TopLocationHeader({
    required this.userName,
    required this.locationText,
    required this.onProfileTap,
    required this.onLocationTap,
    required this.onOrdersTap,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        // Circular Profile / Restaurant Avatar
        GestureDetector(
          onTap: onProfileTap,
          child: Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white,
              border: Border.all(color: Colors.white, width: 2),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.08),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: ClipOval(
              child: userName != null && userName!.isNotEmpty
                  ? Container(
                      color: _kAccentOrange,
                      alignment: Alignment.center,
                      child: Text(
                        userName![0].toUpperCase(),
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 18,
                        ),
                      ),
                    )
                  : Image.asset(
                      'assets/images/phum_yeung_logo.jpg',
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => Container(
                        color: _kAccentOrange,
                        child: const Icon(Icons.person, color: Colors.white),
                      ),
                    ),
            ),
          ),
        ),
        const SizedBox(width: 12),

        // Location Selector
        Expanded(
          child: GestureDetector(
            onTap: onLocationTap,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'ទីតាំង',
                  style: TextStyle(
                    fontSize: 11.5,
                    color: _kTextSecondary,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 1),
                Row(
                  children: [
                    const Icon(Icons.location_on_outlined, size: 16, color: _kTextPrimary),
                    const SizedBox(width: 3),
                    Flexible(
                      child: Text(
                        locationText,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: _kTextPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 2),
                    const Icon(Icons.keyboard_arrow_down_rounded, size: 18, color: _kAccentOrange),
                  ],
                ),
              ],
            ),
          ),
        ),

        // Notification / Orders Bell
        _CircularHeaderIcon(
          icon: Icons.notifications_none_rounded,
          showDot: true,
          onTap: onOrdersTap,
        ),
        const SizedBox(width: 8),

        // Cart Button with Live Badge
        const _HomeCartCircleButton(),
      ],
    );
  }
}

class _CircularHeaderIcon extends StatelessWidget {
  final IconData icon;
  final bool showDot;
  final VoidCallback onTap;

  const _CircularHeaderIcon({
    required this.icon,
    this.showDot = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Material(
          color: Colors.white,
          shape: const CircleBorder(),
          elevation: 1.5,
          shadowColor: Colors.black.withValues(alpha: 0.08),
          child: InkWell(
            onTap: onTap,
            customBorder: const CircleBorder(),
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: Icon(icon, color: _kTextPrimary, size: 22),
            ),
          ),
        ),
        if (showDot)
          Positioned(
            right: 11,
            top: 10,
            child: Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                color: _kAccentOrange,
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 1.5),
              ),
            ),
          ),
      ],
    );
  }
}

class _HomeCartCircleButton extends ConsumerWidget {
  const _HomeCartCircleButton();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final totalItemCount = ref.watch(cartProvider.select((c) => c.totalItemCount));

    return Stack(
      clipBehavior: Clip.none,
      children: [
        Material(
          color: Colors.white,
          shape: const CircleBorder(),
          elevation: 1.5,
          shadowColor: Colors.black.withValues(alpha: 0.08),
          child: InkWell(
            onTap: () => context.push('/cart'),
            customBorder: const CircleBorder(),
            child: const Padding(
              padding: EdgeInsets.all(10),
              child: Icon(Icons.shopping_bag_outlined, color: _kTextPrimary, size: 22),
            ),
          ),
        ),
        if (totalItemCount > 0)
          Positioned(
            right: -2,
            top: -2,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
              constraints: const BoxConstraints(minWidth: 19, minHeight: 19),
              decoration: BoxDecoration(
                color: _kAccentOrange,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.white, width: 1.5),
              ),
              child: Center(
                child: Text(
                  totalItemCount > 99 ? '99+' : '$totalItemCount',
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
      ],
    );
  }
}

class _SearchAndFilterRow extends StatelessWidget {
  final VoidCallback onSearchTap;
  final VoidCallback onFilterTap;

  const _SearchAndFilterRow({
    required this.onSearchTap,
    required this.onFilterTap,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Material(
            color: Colors.white,
            borderRadius: BorderRadius.circular(30),
            elevation: 1.5,
            shadowColor: Colors.black.withValues(alpha: 0.06),
            child: InkWell(
              onTap: onSearchTap,
              borderRadius: BorderRadius.circular(30),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
                child: Row(
                  children: const [
                    Icon(Icons.search_rounded, color: _kTextPrimary, size: 22),
                    SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'ស្វែងរកមុខម្ហូប, ភោជនីយដ្ឋាន...',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: _kTextSecondary,
                          fontSize: 13.5,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Material(
          color: _kAccentOrange,
          shape: const CircleBorder(),
          elevation: 2,
          shadowColor: _kAccentOrange.withValues(alpha: 0.4),
          child: InkWell(
            onTap: onFilterTap,
            customBorder: const CircleBorder(),
            child: const Padding(
              padding: EdgeInsets.all(13),
              child: Icon(Icons.tune_rounded, color: Colors.white, size: 22),
            ),
          ),
        ),
      ],
    );
  }
}

class _RefSectionHeader extends StatelessWidget {
  final String title;
  final String actionLabel;
  final VoidCallback onAction;

  const _RefSectionHeader({
    required this.title,
    required this.actionLabel,
    required this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          title,
          style: const TextStyle(
            fontSize: 17.5,
            fontWeight: FontWeight.bold,
            color: _kTextPrimary,
          ),
        ),
        GestureDetector(
          onTap: onAction,
          child: Text(
            actionLabel,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: _kAccentOrange,
            ),
          ),
        ),
      ],
    );
  }
}

class _ExclusiveOffersCarousel extends StatefulWidget {
  final List<Product> dishes;
  final ValueChanged<String> onGetNow;

  const _ExclusiveOffersCarousel({
    required this.dishes,
    required this.onGetNow,
  });

  @override
  State<_ExclusiveOffersCarousel> createState() =>
      _ExclusiveOffersCarouselState();
}

class _ExclusiveOffersCarouselState extends State<_ExclusiveOffersCarousel> {
  final PageController _controller = PageController();
  final ValueNotifier<int> _currentIndex = ValueNotifier<int>(0);

  @override
  void dispose() {
    _controller.dispose();
    _currentIndex.dispose();
    super.dispose();
  }

  static const _slides = [
    (
      tag: 'ប្រូម៉ូសិនចុងសប្តាហ៍!',
      title: 'ទទួលបានការបញ្ចុះតម្លៃ',
      percent: '20',
      code: 'KHMER20',
    ),
    (
      tag: 'សម្រាប់អតិថិជនថ្មី!',
      title: 'ការកុម្ម៉ង់លើកដំបូង',
      percent: '10',
      code: 'PHUM10',
    ),
    (
      tag: 'ដឹកជញ្ជូនឥតគិតថ្លៃ!',
      title: 'ប្រើកូដ FREESHIP',
      percent: '15',
      code: 'FREESHIP',
    ),
    (
      tag: 'ម្ហូបប្រចាំហាង!',
      title: 'ឈុតគ្រួសារពិសេស',
      percent: '30',
      code: 'PHUM10',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final dishes = widget.dishes;
    return Column(
      children: [
        SizedBox(
          height: 168,
          child: PageView.builder(
            controller: _controller,
            onPageChanged: (idx) => _currentIndex.value = idx,
            itemCount: _slides.length,
            itemBuilder: (context, index) {
              final slide = _slides[index];
              final dish = dishes.isNotEmpty ? dishes[index % dishes.length] : null;

              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 1),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(22),
                  child: Container(
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        colors: [Color(0xFFFF6A2B), _kAccentOrange, _kAccentOrangeDark],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                    ),
                    child: Stack(
                      children: [
                        // Right-side bleeding circular dish photo matching reference
                        Positioned(
                          right: -28,
                          top: 12,
                          bottom: 12,
                          child: AspectRatio(
                            aspectRatio: 1,
                            child: Container(
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.35),
                                  width: 4,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: 0.2),
                                    blurRadius: 16,
                                    offset: const Offset(-4, 4),
                                  ),
                                ],
                              ),
                              child: ClipOval(
                                child: dish != null
                                    ? CachedNetworkImage(
                                        imageUrl: dish.primaryImage,
                                        fit: BoxFit.cover,
                                        memCacheWidth: 320,
                                        errorWidget: (_, _, _) => Container(
                                          color: Colors.white24,
                                          child: const Icon(
                                            Icons.restaurant,
                                            color: Colors.white,
                                            size: 40,
                                          ),
                                        ),
                                      )
                                    : Image.asset(
                                        'assets/images/phum_yeung_logo.jpg',
                                        fit: BoxFit.cover,
                                      ),
                              ),
                            ),
                          ),
                        ),

                        // Left-side Offer Copy & Get Now Pill
                        Padding(
                          padding: const EdgeInsets.fromLTRB(18, 16, 130, 16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.22),
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Text(
                                  slide.tag,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    slide.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Row(
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      const Padding(
                                        padding: EdgeInsets.only(bottom: 5),
                                        child: Text(
                                          'រហូតដល់ ',
                                          style: TextStyle(
                                            color: Colors.white,
                                            fontSize: 12,
                                            fontWeight: FontWeight.w500,
                                          ),
                                        ),
                                      ),
                                      Text(
                                        slide.percent,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 30,
                                          fontWeight: FontWeight.w900,
                                          height: 1.0,
                                        ),
                                      ),
                                      Container(
                                        margin: const EdgeInsets.only(left: 2, bottom: 4),
                                        padding: const EdgeInsets.all(3),
                                        decoration: const BoxDecoration(
                                          color: Colors.black,
                                          shape: BoxShape.circle,
                                        ),
                                        child: const Text(
                                          '%',
                                          style: TextStyle(
                                            color: Colors.white,
                                            fontSize: 9,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                              InkWell(
                                onTap: () => widget.onGetNow(slide.code),
                                borderRadius: BorderRadius.circular(20),
                                child: Container(
                                  padding:
                                      const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF121212),
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: const Text(
                                    'ទទួលយកឥឡូវ',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 10),
        ValueListenableBuilder<int>(
          valueListenable: _currentIndex,
          builder: (context, activeIdx, _) {
            return Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(_slides.length, (idx) {
                final isActive = idx == activeIdx;
                return AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  margin: const EdgeInsets.symmetric(horizontal: 3.5),
                  width: isActive ? 9 : 7,
                  height: isActive ? 9 : 7,
                  decoration: BoxDecoration(
                    color: isActive ? _kAccentOrange : Colors.grey.shade300,
                    shape: BoxShape.circle,
                  ),
                );
              }),
            );
          },
        ),
      ],
    );
  }
}

class _OfferBannerSkeleton extends StatelessWidget {
  const _OfferBannerSkeleton();

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 168,
      decoration: BoxDecoration(
        color: _kAccentOrange.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(22),
      ),
      child: const Center(
        child: CircularProgressIndicator(color: _kAccentOrange, strokeWidth: 2.5),
      ),
    );
  }
}

class _PillCategoriesBar extends StatelessWidget {
  final List<Category> categories;
  final String selectedCatId;
  final ValueChanged<String> onSelect;

  const _PillCategoriesBar({
    required this.categories,
    required this.selectedCatId,
    required this.onSelect,
  });

  IconData _iconForCategory(String id) {
    switch (id) {
      case 'all':
        return Icons.restaurant_rounded;
      case 'specials':
        return Icons.lunch_dining_rounded;
      case 'beverages':
        return Icons.local_cafe_rounded;
      case 'soups':
        return Icons.ramen_dining_rounded;
      case 'seafood':
      case 'fish-crab':
      case 'eel-frog':
        return Icons.set_meal_rounded;
      default:
        return Icons.fastfood_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 46,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: categories.length,
        separatorBuilder: (_, _) => const SizedBox(width: 10),
        itemBuilder: (context, index) {
          final cat = categories[index];
          final isSelected = selectedCatId == cat.id;

          return InkWell(
            onTap: () => onSelect(cat.id),
            borderRadius: BorderRadius.circular(26),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              padding: const EdgeInsets.fromLTRB(6, 5, 14, 5),
              decoration: BoxDecoration(
                color: isSelected ? _kAccentOrange : Colors.white,
                borderRadius: BorderRadius.circular(26),
                boxShadow: [
                  BoxShadow(
                    color: isSelected
                        ? _kAccentOrange.withValues(alpha: 0.25)
                        : Colors.black.withValues(alpha: 0.04),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: isSelected ? Colors.white : const Color(0xFFF5F5F7),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      _iconForCategory(cat.id),
                      size: 18,
                      color: isSelected ? _kAccentOrange : _kTextPrimary,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    cat.nameKm,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
                      color: isSelected ? Colors.white : _kTextPrimary,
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

class _ReferenceDishCard extends ConsumerWidget {
  final Product product;
  final String? discountLabel;
  final VoidCallback onTap;

  const _ReferenceDishCard({
    required this.product,
    this.discountLabel,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final money = Money(amount: product.price);
    final isFav = ref.watch(
      wishlistProvider.select((list) => list.any((p) => p.id == product.id)),
    );

    return RepaintBoundary(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
      child: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.045),
              blurRadius: 10,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Stack(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: CachedNetworkImage(
                      imageUrl: product.primaryImage,
                      width: double.infinity,
                      height: double.infinity,
                      fit: BoxFit.cover,
                      memCacheWidth: 360,
                      fadeInDuration: const Duration(milliseconds: 90),
                      placeholder: (_, _) => const ColoredBox(color: Color(0xFFF3F4F6)),
                      errorWidget: (_, _, _) => Container(
                        color: const Color(0xFFFFF1EC),
                        child: const Icon(Icons.restaurant, color: _kAccentOrange, size: 34),
                      ),
                    ),
                  ),
                  if (discountLabel != null)
                    Positioned(
                      top: 8,
                      left: 8,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: _kBadgeGreen,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          discountLabel!,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  Positioned(
                    top: 7,
                    right: 7,
                    child: GestureDetector(
                      onTap: () => ref.read(wishlistProvider.notifier).toggleWishlist(product),
                      child: Container(
                        width: 28,
                        height: 28,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.1),
                              blurRadius: 4,
                            ),
                          ],
                        ),
                        child: Icon(
                          isFav ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                          size: 16,
                          color: isFav ? Colors.red : _kTextSecondary,
                        ),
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
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: Text(
                    product.displayName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 13.5,
                      color: _kTextPrimary,
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                const Icon(Icons.star_rounded, color: Colors.amber, size: 15),
                const SizedBox(width: 2),
                Text(
                  product.rating.toStringAsFixed(1),
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: _kTextPrimary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Row(
                    children: [
                      const Icon(Icons.schedule_rounded, size: 13, color: _kTextSecondary),
                      const SizedBox(width: 3),
                      Text(
                        '${money.format(targetCurrency: Currency.usd)} • ២៥ នាទី',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11,
                          color: _kTextSecondary,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
                InkWell(
                  onTap: product.isOutOfStock
                      ? null
                      : () {
                          ref.read(cartProvider.notifier).addToCart(product);
                          ScaffoldMessenger.of(context).hideCurrentSnackBar();
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('បានបញ្ចូល ${product.displayName} ទៅកន្ត្រក'),
                              backgroundColor: _kAccentOrange,
                              duration: const Duration(seconds: 1),
                            ),
                          );
                        },
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: product.isOutOfStock
                          ? Colors.grey.shade200
                          : _kAccentOrange.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(
                      Icons.add_rounded,
                      size: 16,
                      color: product.isOutOfStock ? _kTextSecondary : _kAccentOrange,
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
