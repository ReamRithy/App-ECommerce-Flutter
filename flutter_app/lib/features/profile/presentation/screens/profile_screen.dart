import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../auth/presentation/providers/customer_auth_provider.dart';
import '../../../cart/presentation/providers/cart_provider.dart';
import '../../../orders/presentation/providers/orders_provider.dart';
import '../../../wishlist/presentation/providers/wishlist_provider.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final customerAuth = ref.watch(customerAuthProvider);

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
                Icons.person_rounded,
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
                  'គណនី និងព័ត៌មានហាង',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 15.5,
                    color: AppTheme.textDark,
                  ),
                ),
                Text(
                  'Account & Restaurant Info',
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
        actions: [
          if (customerAuth.isAuthenticated)
            IconButton(
              icon: const Icon(Icons.logout_rounded, color: AppTheme.primaryColor),
              tooltip: 'ចាកចេញពីគណនី',
              onPressed: () => _confirmCustomerLogout(context, ref),
            ),
          const SizedBox(width: 4),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 1. Modern Profile Header Card (Guest vs Authenticated)
            _ProfileHeaderCard(
              customerAuth: customerAuth,
              onLoginTap: () => context.push('/auth?mode=login'),
              onRegisterTap: () => context.push('/auth?mode=register'),
            ),

            const SizedBox(height: 16),

            // 2. Quick Stats Row (isolated Consumer for fast rebuilds)
            const _ProfileQuickStatsRow(),

            if (customerAuth.isAuthenticated && customerAuth.user != null) ...[
              const SizedBox(height: 18),
              _CustomerContactCard(
                initialPhone: customerAuth.user!.phone,
                initialAddress: customerAuth.user!.address,
              ),
            ],

            const SizedBox(height: 22),

            // 3. Section: Customer Services & Quick Shortcuts
            const _SectionLabel(title: 'សេវាកម្ម និងការកុម្ម៉ង់'),
            const SizedBox(height: 8),
            _GroupedMenuCard(
              children: [
                _ModernMenuItem(
                  icon: Icons.delivery_dining_rounded,
                  iconColor: AppTheme.primaryColor,
                  title: 'តាមដានការកុម្ម៉ង់របស់ខ្ញុំ',
                  subtitle: 'ពិនិត្យមើលស្ថានភាពចម្អិន និងការដឹកជញ្ជូន',
                  onTap: () => context.push('/orders'),
                ),
                const Divider(height: 1, indent: 62),
                _ModernMenuItem(
                  icon: Icons.restaurant_menu_rounded,
                  iconColor: AppTheme.secondaryDark,
                  title: 'បញ្ជីមុខម្ហូបខ្មែរទាំងអស់',
                  subtitle: 'ជ្រើសរើសមុខម្ហូបខ្មែរប្រពៃណីជាង ១៦០ មុខ',
                  onTap: () => context.go('/catalog'),
                ),
              ],
            ),

            const SizedBox(height: 22),

            // 4. Section: Restaurant Identity & Support
            const _SectionLabel(title: 'អំពីភោជនីយដ្ឋាន ភូមិយើង'),
            const SizedBox(height: 8),
            Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: AppTheme.borderColor),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.025),
                    blurRadius: 10,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: Column(
                children: [
                  // Brand Identity Sub-header
                  Padding(
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      children: [
                        Container(
                          width: 50,
                          height: 50,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(color: AppTheme.secondaryColor, width: 2),
                          ),
                          child: ClipOval(
                            child: Image.asset(
                              'assets/images/phum_yeung_logo.jpg',
                              fit: BoxFit.cover,
                              cacheWidth: 150,
                              cacheHeight: 150,
                              errorBuilder: (_, _, _) => Container(
                                color: AppTheme.primaryColor,
                                child: const Icon(Icons.restaurant, color: Colors.white, size: 24),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: const [
                              Text(
                                'ភោជនីយដ្ឋាន ភូមិយើង',
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 15,
                                  color: AppTheme.textDark,
                                ),
                              ),
                              SizedBox(height: 2),
                              Text(
                                'បើកបម្រើរៀងរាល់ថ្ងៃ • 07:00 ព្រឹក - 09:00 យប់',
                                style: TextStyle(
                                  color: AppTheme.textMuted,
                                  fontSize: 11.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: AppTheme.accentSubtle,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Text(
                            'កំពុងបើក',
                            style: TextStyle(
                              color: AppTheme.accentColor,
                              fontSize: 10.5,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Divider(height: 1),
                  _ModernMenuItem(
                    icon: Icons.store_mall_directory_rounded,
                    iconColor: AppTheme.primaryColor,
                    title: 'អំពីហាង និងស្តង់ដារគុណភាព',
                    subtitle: 'ផ្ទះបាយខ្មែរអនឡាញ បម្រើរសជាតិខ្មែរពិតៗ',
                    onTap: () => _showAboutDialog(context),
                  ),
                  const Divider(height: 1, indent: 62),
                  _ModernMenuItem(
                    icon: Icons.location_on_rounded,
                    iconColor: Colors.redAccent,
                    title: 'ទីតាំងផ្ទះបាយ',
                    subtitle: 'ផ្លូវ 271 កែងផ្លូវ 371 សង្កាត់បឹងទំពុន រាជធានីភ្នំពេញ',
                    onTap: () {
                      ScaffoldMessenger.of(context).hideCurrentSnackBar();
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            '📍 ទីតាំង៖ ផ្លូវ 271 កែងផ្លូវ 371 សង្កាត់បឹងទំពុន ខណ្ឌមានជ័យ រាជធានីភ្នំពេញ',
                          ),
                          backgroundColor: AppTheme.primaryColor,
                        ),
                      );
                    },
                  ),
                  const Divider(height: 1, indent: 62),
                  _ModernMenuItem(
                    icon: Icons.headset_mic_rounded,
                    iconColor: Colors.teal,
                    title: 'ផ្នែកបម្រើអតិថិជន',
                    subtitle: 'Telegram: @phum_yeung_support | 012 345 678',
                    onTap: () {
                      ScaffoldMessenger.of(context).hideCurrentSnackBar();
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            '💬 ផ្នែកសេវាកម្មអតិថិជនបើករៀងរាល់ថ្ងៃពីម៉ោង 7:00 ព្រឹក - 9:00 យប់',
                          ),
                          backgroundColor: Colors.teal,
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),

            if (customerAuth.isAuthenticated) ...[
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.red.shade700,
                    backgroundColor: Colors.red.shade50.withValues(alpha: 0.6),
                    side: BorderSide(color: Colors.red.shade200),
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  onPressed: () => _confirmCustomerLogout(context, ref),
                  icon: const Icon(Icons.logout_rounded, size: 18),
                  label: const Text(
                    'ចាកចេញពីគណនី',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5),
                  ),
                ),
              ),
            ],

            const SizedBox(height: 24),

            // 5. Clean Footer Branding
            Center(
              child: Column(
                children: const [
                  Text(
                    'ភោជនីយដ្ឋាន ភូមិយើង • Phum Yeung Restaurant',
                    style: TextStyle(
                      color: AppTheme.textDark,
                      fontWeight: FontWeight.bold,
                      fontSize: 12.5,
                    ),
                  ),
                  SizedBox(height: 2),
                  Text(
                    'កំណែប្រែ App Version 1.0.0',
                    style: TextStyle(color: AppTheme.textMuted, fontSize: 11),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showAboutDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: Row(
          children: const [
            Icon(Icons.restaurant, color: AppTheme.primaryColor),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                'អំពីភោជនីយដ្ឋាន ភូមិយើង',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
        content: const Text(
          'ភោជនីយដ្ឋាន ភូមិយើង ជាផ្ទះបាយខ្មែរអនឡាញដែលបង្កើតឡើងដើម្បីផ្តល់នូវភាពងាយស្រួលដល់លោកអ្នកក្នុងការទទួលទានម្ហូបខ្មែរបុរាណពិតប្រាកដ ដោយមិនចាំបាច់ចេញពីផ្ទះ ឬការិយាល័យ។\n\nរាល់មុខម្ហូបទាំងអស់ត្រូវបានចម្អិនភ្លាមៗក្រោយពេលទទួលបានការកុម្ម៉ង់ វេចខ្ចប់ដោយប្រអប់រក្សាកម្ដៅដែលមិនប៉ះពាល់ដល់បរិស្ថាន និងដឹកជញ្ជូនរហ័សទាន់ចិត្ត។',
          style: TextStyle(fontSize: 13, height: 1.5, color: AppTheme.textDark),
        ),
        actions: [
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppTheme.primaryColor),
            onPressed: () => Navigator.pop(context),
            child: const Text('បិទ'),
          ),
        ],
      ),
    );
  }

  void _confirmCustomerLogout(BuildContext context, WidgetRef ref) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('ចាកចេញពីគណនី'),
        content: const Text('តើអ្នកពិតជាចង់ចាកចេញពីគណនីអតិថិជនមែនទេ?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('បោះបង់'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
            onPressed: () {
              Navigator.pop(ctx);
              ref.read(customerAuthProvider.notifier).logout();
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('បានចាកចេញពីគណនីអតិថិជន')),
              );
            },
            child: const Text('ចាកចេញ'),
          ),
        ],
      ),
    );
  }
}

class _ProfileHeaderCard extends StatelessWidget {
  final CustomerAuthState customerAuth;
  final VoidCallback onLoginTap;
  final VoidCallback onRegisterTap;

  const _ProfileHeaderCard({
    required this.customerAuth,
    required this.onLoginTap,
    required this.onRegisterTap,
  });

  @override
  Widget build(BuildContext context) {
    final user = customerAuth.user;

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
            color: AppTheme.secondaryColor.withValues(alpha: 0.4),
            width: 1,
          ),
          boxShadow: [
            BoxShadow(
              color: AppTheme.primaryColor.withValues(alpha: 0.25),
              blurRadius: 16,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Stack(
          children: [
            Positioned(
              right: -24,
              top: -24,
              child: Container(
                width: 115,
                height: 115,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppTheme.secondaryLight.withValues(alpha: 0.14),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(18),
              child: !customerAuth.isAuthenticated
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 54,
                              height: 54,
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.16),
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: AppTheme.secondaryLight.withValues(alpha: 0.65),
                                  width: 1.5,
                                ),
                              ),
                              child: const Icon(
                                Icons.person_outline_rounded,
                                color: Colors.white,
                                size: 28,
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: const [
                                  Text(
                                    'សូមស្វាគមន៍មកកាន់ ភូមិយើង',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 15.5,
                                    ),
                                  ),
                                  SizedBox(height: 3),
                                  Text(
                                    'ចូលគណនី ឬចុះឈ្មោះដើម្បីរក្សាទុកអាសយដ្ឋាន និងតាមដានការកុម្ម៉ង់',
                                    style: TextStyle(
                                      color: Colors.white70,
                                      fontSize: 11.5,
                                      height: 1.4,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            Expanded(
                              child: ElevatedButton.icon(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AppTheme.secondaryColor,
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(vertical: 11),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                                onPressed: onLoginTap,
                                icon: const Icon(Icons.login_rounded, size: 17),
                                label: const Text(
                                  'ចូលគណនី',
                                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: OutlinedButton.icon(
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: Colors.white,
                                  side: const BorderSide(color: Colors.white70, width: 1.3),
                                  padding: const EdgeInsets.symmetric(vertical: 11),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                                onPressed: onRegisterTap,
                                icon: const Icon(Icons.person_add_alt_1_rounded, size: 17),
                                label: const Text(
                                  'ចុះឈ្មោះថ្មី',
                                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 58,
                              height: 58,
                              decoration: BoxDecoration(
                                color: AppTheme.secondaryColor,
                                shape: BoxShape.circle,
                                border: Border.all(color: Colors.white, width: 2),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: 0.18),
                                    blurRadius: 8,
                                    offset: const Offset(0, 3),
                                  ),
                                ],
                              ),
                              child: Center(
                                child: Text(
                                  user?.name.isNotEmpty == true
                                      ? user!.name[0].toUpperCase()
                                      : 'U',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 24,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Flexible(
                                        child: Text(
                                          user?.name ?? 'អតិថិជន',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 16.5,
                                            color: Colors.white,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 7,
                                          vertical: 2,
                                        ),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFFDCFCE7),
                                          borderRadius: BorderRadius.circular(8),
                                        ),
                                        child: const Text(
                                          'Verified',
                                          style: TextStyle(
                                            color: Color(0xFF15803D),
                                            fontSize: 10,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  if (user?.email.isNotEmpty == true) ...[
                                    const SizedBox(height: 3),
                                    Text(
                                      user!.email,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(color: Colors.white70, fontSize: 12),
                                    ),
                                  ],
                                  if (user?.phone.isNotEmpty == true) ...[
                                    const SizedBox(height: 2),
                                    Text(
                                      '☎️ ${user!.phone}',
                                      style: const TextStyle(color: Colors.white70, fontSize: 11.5),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ],
                        ),
                        if (user?.address.isNotEmpty == true) ...[
                          const SizedBox(height: 12),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.18),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
                            ),
                            child: Row(
                              children: [
                                const Icon(
                                  Icons.location_on_rounded,
                                  size: 15,
                                  color: AppTheme.secondaryLight,
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    user!.address,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontSize: 11.5, color: Colors.white),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ProfileQuickStatsRow extends ConsumerWidget {
  const _ProfileQuickStatsRow();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ordersCount = ref.watch(ordersProvider.select((list) => list.length));
    final wishlistCount = ref.watch(wishlistProvider.select((list) => list.length));
    final cartCount = ref.watch(cartProvider.select((c) => c.totalItemCount));

    return Row(
      children: [
        _ProfileStatCard(
          title: 'ការកុម្ម៉ង់',
          count: '$ordersCount',
          icon: Icons.receipt_long_rounded,
          iconColor: AppTheme.primaryColor,
          onTap: () => context.push('/orders'),
        ),
        const SizedBox(width: 10),
        _ProfileStatCard(
          title: 'ទំនិញពេញចិត្ត',
          count: '$wishlistCount',
          icon: Icons.favorite_rounded,
          iconColor: Colors.red,
          onTap: () => context.go('/wishlist'),
        ),
        const SizedBox(width: 10),
        _ProfileStatCard(
          title: 'ក្នុងកន្ត្រក',
          count: '$cartCount',
          icon: Icons.shopping_bag_rounded,
          iconColor: AppTheme.secondaryDark,
          onTap: () => context.push('/cart'),
        ),
      ],
    );
  }
}

class _ProfileStatCard extends StatelessWidget {
  final String title;
  final String count;
  final IconData icon;
  final Color iconColor;
  final VoidCallback onTap;

  const _ProfileStatCard({
    required this.title,
    required this.count,
    required this.icon,
    required this.iconColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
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
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: iconColor.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, color: iconColor, size: 20),
              ),
              const SizedBox(height: 8),
              Text(
                count,
                style: const TextStyle(
                  fontWeight: FontWeight.w900,
                  fontSize: 17,
                  color: AppTheme.textDark,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: AppTheme.textMuted, fontSize: 11),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  final String title;

  const _SectionLabel({required this.title});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 4),
      child: Text(
        title,
        style: const TextStyle(
          fontSize: 13.5,
          fontWeight: FontWeight.bold,
          color: AppTheme.textMuted,
        ),
      ),
    );
  }
}

class _GroupedMenuCard extends StatelessWidget {
  final List<Widget> children;

  const _GroupedMenuCard({required this.children});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppTheme.borderColor),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.025),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(19),
        clipBehavior: Clip.antiAlias,
        child: Column(children: children),
      ),
    );
  }
}

class _ModernMenuItem extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _ModernMenuItem({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 3),
      leading: Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          color: iconColor.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(11),
        ),
        child: Icon(icon, color: iconColor, size: 20),
      ),
      title: Text(
        title,
        style: const TextStyle(
          color: AppTheme.textDark,
          fontSize: 13.5,
          fontWeight: FontWeight.w600,
        ),
      ),
      subtitle: Text(
        subtitle,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontSize: 11.5, color: AppTheme.textMuted),
      ),
      trailing: const Icon(Icons.chevron_right_rounded, size: 20, color: AppTheme.textLight),
      onTap: onTap,
    );
  }
}

class _CustomerContactCard extends ConsumerStatefulWidget {
  final String initialPhone;
  final String initialAddress;

  const _CustomerContactCard({
    required this.initialPhone,
    required this.initialAddress,
  });

  @override
  ConsumerState<_CustomerContactCard> createState() => _CustomerContactCardState();
}

class _CustomerContactCardState extends ConsumerState<_CustomerContactCard> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _phoneController;
  late final TextEditingController _addressController;
  final ValueNotifier<bool> _isSavingNotifier = ValueNotifier<bool>(false);

  @override
  void initState() {
    super.initState();
    _phoneController = TextEditingController(text: widget.initialPhone);
    _addressController = TextEditingController(text: widget.initialAddress);
  }

  @override
  void didUpdateWidget(covariant _CustomerContactCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialPhone != widget.initialPhone &&
        _phoneController.text.trim() != widget.initialPhone) {
      _phoneController.text = widget.initialPhone;
    }
    if (oldWidget.initialAddress != widget.initialAddress &&
        _addressController.text.trim() != widget.initialAddress) {
      _addressController.text = widget.initialAddress;
    }
  }

  @override
  void dispose() {
    _phoneController.dispose();
    _addressController.dispose();
    _isSavingNotifier.dispose();
    super.dispose();
  }

  Future<void> _saveContact() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    if (_isSavingNotifier.value) return;

    final phone = _phoneController.text.trim();
    final address = _addressController.text.trim();

    _isSavingNotifier.value = true;
    final ok = await ref.read(customerAuthProvider.notifier).updateContactInfo(
          phone: phone,
          address: address,
        );
    if (!mounted) return;
    _isSavingNotifier.value = false;

    if (ok) {
      HapticFeedback.lightImpact();
      FocusScope.of(context).unfocus();
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('✅ បានរក្សាទុកលេខទូរស័ព្ទ និងអាសយដ្ឋានរួចរាល់!'),
          backgroundColor: AppTheme.accentColor,
          duration: Duration(seconds: 2),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _SectionLabel(title: 'ព័ត៌មានទំនាក់ទំនង និងដឹកជញ្ជូន'),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: AppTheme.borderColor),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.025),
                blurRadius: 10,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'លេខទូរស័ព្ទ',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.textDark,
                  ),
                ),
                const SizedBox(height: 6),
                TextFormField(
                  controller: _phoneController,
                  keyboardType: TextInputType.phone,
                  autovalidateMode: AutovalidateMode.onUserInteraction,
                  validator: (value) {
                    final trimmed = value?.trim() ?? '';
                    if (trimmed.isEmpty && _addressController.text.trim().isEmpty) {
                      return 'សូមបញ្ចូលលេខទូរស័ព្ទ ឬអាសយដ្ឋាន';
                    }
                    if (trimmed.isNotEmpty) {
                      final digits = trimmed.replaceAll(RegExp(r'\D'), '');
                      if (digits.length < 8) {
                        return 'លេខទូរស័ព្ទត្រូវមានយ៉ាងតិច ៨ ខ្ទង់';
                      }
                    }
                    return null;
                  },
                  style: const TextStyle(fontSize: 13.5, color: AppTheme.textDark),
                  decoration: InputDecoration(
                    hintText: '012 345 678',
                    hintStyle: const TextStyle(color: AppTheme.textLight, fontSize: 13),
                    prefixIcon: const Icon(Icons.phone_outlined, size: 19, color: AppTheme.primaryColor),
                    filled: true,
                    fillColor: const Color(0xFFF4F4F6),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: AppTheme.primaryColor, width: 1.4),
                    ),
                    errorBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: Colors.redAccent, width: 1.2),
                    ),
                    focusedErrorBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: Colors.redAccent, width: 1.4),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                const Text(
                  'អាសយដ្ឋានដឹកជញ្ជូន',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.textDark,
                  ),
                ),
                const SizedBox(height: 6),
                TextFormField(
                  controller: _addressController,
                  keyboardType: TextInputType.streetAddress,
                  autovalidateMode: AutovalidateMode.onUserInteraction,
                  validator: (value) {
                    final trimmed = value?.trim() ?? '';
                    if (trimmed.isEmpty && _phoneController.text.trim().isEmpty) {
                      return 'សូមបញ្ចូលអាសយដ្ឋានដឹកជញ្ជូន ឬលេខទូរស័ព្ទ';
                    }
                    return null;
                  },
                  maxLines: 2,
                  minLines: 1,
                  style: const TextStyle(fontSize: 13.5, color: AppTheme.textDark),
                  decoration: InputDecoration(
                    hintText: 'ផ្ទះលេខ..., ផ្លូវ..., សង្កាត់..., រាជធានីភ្នំពេញ',
                    hintStyle: const TextStyle(color: AppTheme.textLight, fontSize: 13),
                    prefixIcon: const Icon(
                      Icons.location_on_outlined,
                      size: 19,
                      color: AppTheme.primaryColor,
                    ),
                    filled: true,
                    fillColor: const Color(0xFFF4F4F6),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: AppTheme.primaryColor, width: 1.4),
                    ),
                    errorBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: Colors.redAccent, width: 1.2),
                    ),
                    focusedErrorBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: Colors.redAccent, width: 1.4),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                ValueListenableBuilder<bool>(
                  valueListenable: _isSavingNotifier,
                  builder: (_, isSaving, _) {
                    return ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.primaryColor,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12)),
                      ),
                      onPressed: isSaving ? null : _saveContact,
                      icon: isSaving
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2, color: Colors.white),
                            )
                          : const Icon(Icons.save_outlined, size: 18),
                      label: Text(
                        isSaving ? 'កំពុងរក្សាទុក...' : 'រក្សាទុកព័ត៌មាន',
                        style: const TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 13.5),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
