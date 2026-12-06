import 'dart:convert';
import 'dart:isolate';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import '../../../../shared/widgets/profile_avatar_image.dart';
import '../../../auth/presentation/providers/customer_auth_provider.dart';
import '../../../cart/presentation/providers/cart_provider.dart';
import '../../../orders/presentation/providers/orders_provider.dart';
import '../../../wishlist/presentation/providers/wishlist_provider.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  static const Color _coralOrange = Color(0xFFF95620);
  static const Color _coralOrangeDark = Color(0xFFE04312);
  static const Color _bgColor = Color(0xFFF9F9FB);
  static const Color _borderColor = Color(0xFFECEEF2);
  static const Color _softSurface = Color(0xFFF4F5F7);
  static const Color _textDark = Color(0xFF1A1D26);
  static const Color _textMuted = Color(0xFF8E95A2);
  static const Color _successGreen = Color(0xFF16A34A);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final customerAuth = ref.watch(customerAuthProvider);
    final user = customerAuth.user;

    return Scaffold(
      backgroundColor: _bgColor,
      body: SafeArea(
        bottom: false,
        child: CustomScrollView(
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
              sliver: SliverList(
                delegate: SliverChildListDelegate([
                  // 1. Clean Top Bar matching Home & Catalog
                  _ProfileTopHeader(
                    isAuthenticated: customerAuth.isAuthenticated,
                    onLogoutTap: () => _confirmCustomerLogout(context, ref),
                  ),
                  const SizedBox(height: 16),

                  // 2. Clean Coral Orange Hero Card
                  _ProfileHeaderCard(
                    customerAuth: customerAuth,
                    onLoginTap: () => context.push('/auth?mode=login'),
                    onRegisterTap: () => context.push('/auth?mode=register'),
                    onEditTap: user == null
                        ? null
                        : () => _showEditContactSheet(
                              context,
                              ref,
                              initialPhone: user.phone,
                              initialAddress: user.address,
                            ),
                  ),
                  const SizedBox(height: 16),

                  // 3. Quick Stats Row (isolated Consumer)
                  const _ProfileQuickStatsRow(),
                  const SizedBox(height: 22),

                  // 4. Account & Services (Single Tap Row for Contact Edit + Shortcuts)
                  const _SectionLabel(title: 'គណនី និងសេវាកម្ម'),
                  const SizedBox(height: 8),
                  _GroupedMenuCard(
                    children: [
                      if (customerAuth.isAuthenticated && user != null) ...[
                        _EditContactMenuRow(
                          phone: user.phone,
                          address: user.address,
                          onTap: () => _showEditContactSheet(
                            context,
                            ref,
                            initialPhone: user.phone,
                            initialAddress: user.address,
                          ),
                        ),
                        const Divider(
                          height: 1,
                          indent: 62,
                          color: _borderColor,
                        ),
                      ],
                      _ModernMenuItem(
                        icon: Icons.delivery_dining_rounded,
                        iconColor: _coralOrange,
                        title: 'តាមដានការកុម្ម៉ង់របស់ខ្ញុំ',
                        subtitle: 'ពិនិត្យមើលស្ថានភាពចម្អិន និងការដឹកជញ្ជូន',
                        onTap: () => context.push('/orders'),
                      ),
                      const Divider(
                        height: 1,
                        indent: 62,
                        color: _borderColor,
                      ),
                      _ModernMenuItem(
                        icon: Icons.restaurant_menu_rounded,
                        iconColor: const Color(0xFFD97706),
                        title: 'បញ្ជីមុខម្ហូបខ្មែរទាំងអស់',
                        subtitle: 'ជ្រើសរើសមុខម្ហូបខ្មែរប្រពៃណីជាង ១៦០ មុខ',
                        onTap: () => context.go('/catalog'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 22),

                  // 5. Restaurant Identity & Support
                  const _SectionLabel(title: 'អំពីភោជនីយដ្ឋាន ភូមិយើង'),
                  const SizedBox(height: 8),
                  _RestaurantInfoCard(
                    onAboutTap: () => _showAboutDialog(context),
                    onLocationTap: () => _showInfoToast(
                      context,
                      '📍 ទីតាំង៖ ផ្លូវ 271 កែងផ្លូវ 371 សង្កាត់បឹងទំពុន ខណ្ឌមានជ័យ រាជធានីភ្នំពេញ',
                      _coralOrange,
                    ),
                    onSupportTap: () => _showInfoToast(
                      context,
                      '💬 ផ្នែកសេវាកម្មអតិថិជនបើករៀងរាល់ថ្ងៃពីម៉ោង 7:00 ព្រឹក - 9:00 យប់',
                      const Color(0xFF0D9488),
                    ),
                  ),

                  if (customerAuth.isAuthenticated) ...[
                    const SizedBox(height: 18),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: const Color(0xFFDC2626),
                          backgroundColor: const Color(0xFFFEF2F2),
                          side: const BorderSide(color: Color(0xFFFECACA)),
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                        onPressed: () => _confirmCustomerLogout(context, ref),
                        icon: const Icon(Icons.logout_rounded, size: 18),
                        label: const Text(
                          'ចាកចេញពីគណនី',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 13.5,
                          ),
                        ),
                      ),
                    ),
                  ],

                  const SizedBox(height: 24),

                  // 6. Clean Footer Branding
                  const Center(
                    child: Column(
                      children: [
                        Text(
                          'ភោជនីយដ្ឋាន ភូមិយើង',
                          style: TextStyle(
                            color: _textDark,
                            fontWeight: FontWeight.w700,
                            fontSize: 12.5,
                          ),
                        ),
                        SizedBox(height: 2),
                        Text(
                          'កំណែប្រែ 1.0.0',
                          style: TextStyle(color: _textMuted, fontSize: 11),
                        ),
                      ],
                    ),
                  ),
                ]),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showInfoToast(BuildContext context, String text, Color color) {
    HapticFeedback.selectionClick();
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(text),
        backgroundColor: color,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  void _showEditContactSheet(
    BuildContext context,
    WidgetRef ref, {
    required String initialPhone,
    required String initialAddress,
  }) {
    HapticFeedback.selectionClick();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => _EditContactSheet(
        initialPhone: initialPhone,
        initialAddress: initialAddress,
        onSave: (phone, address) =>
            ref.read(customerAuthProvider.notifier).updateContactInfo(
                  phone: phone,
                  address: address,
                ),
        getErrorMessage: () => ref.read(customerAuthProvider).errorMessage,
      ),
    );
  }

  void _showAboutDialog(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: const Row(
          children: [
            Icon(Icons.restaurant_rounded, color: _coralOrange),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                'អំពីភោជនីយដ្ឋាន ភូមិយើង',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
        content: const Text(
          'ភោជនីយដ្ឋាន ភូមិយើង ជាផ្ទះបាយខ្មែរអនឡាញដែលបង្កើតឡើងដើម្បីផ្តល់នូវភាពងាយស្រួលដល់លោកអ្នកក្នុងការទទួលទានម្ហូបខ្មែរបុរាណពិតប្រាកដ ដោយមិនចាំបាច់ចេញពីផ្ទះ ឬការិយាល័យ។\n\nរាល់មុខម្ហូបទាំងអស់ត្រូវបានចម្អិនភ្លាមៗក្រោយពេលទទួលបានការកុម្ម៉ង់ វេចខ្ចប់ដោយប្រអប់រក្សាកម្ដៅដែលមិនប៉ះពាល់ដល់បរិស្ថាន និងដឹកជញ្ជូនរហ័សទាន់ចិត្ត។',
          style: TextStyle(fontSize: 13, height: 1.5, color: _textDark),
        ),
        actions: [
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: _coralOrange,
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
            ),
            onPressed: () => Navigator.pop(ctx),
            child: const Text('បិទ'),
          ),
        ],
      ),
    );
  }

  void _confirmCustomerLogout(BuildContext context, WidgetRef ref) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text(
          'ចាកចេញពីគណនី',
          style: TextStyle(fontWeight: FontWeight.w700, color: _textDark),
        ),
        content: const Text(
          'តើអ្នកពិតជាចង់ចាកចេញពីគណនីអតិថិជនមែនទេ?',
          style: TextStyle(color: _textMuted, fontSize: 13.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('បោះបង់', style: TextStyle(color: _textMuted)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFDC2626),
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
            ),
            onPressed: () {
              Navigator.pop(ctx);
              ref.read(customerAuthProvider.notifier).logout();
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: const Text('បានចាកចេញពីគណនីអតិថិជន'),
                  backgroundColor: _textDark,
                  behavior: SnackBarBehavior.floating,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              );
            },
            child: const Text('ចាកចេញ'),
          ),
        ],
      ),
    );
  }
}

class _ProfileTopHeader extends StatelessWidget {
  final bool isAuthenticated;
  final VoidCallback onLogoutTap;

  const _ProfileTopHeader({
    required this.isAuthenticated,
    required this.onLogoutTap,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: const Color(0xFFFFF4ED),
            shape: BoxShape.circle,
            border: Border.all(
              color: ProfileScreen._coralOrange.withValues(alpha: 0.2),
            ),
          ),
          child: const Icon(
            Icons.person_rounded,
            color: ProfileScreen._coralOrange,
            size: 20,
          ),
        ),
        const SizedBox(width: 12),
        const Expanded(
          child: Text(
            'គណនីរបស់ខ្ញុំ',
            style: TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 19,
              color: ProfileScreen._textDark,
            ),
          ),
        ),
        if (isAuthenticated)
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
              border: Border.all(color: ProfileScreen._borderColor),
            ),
            child: IconButton(
              padding: EdgeInsets.zero,
              icon: const Icon(
                Icons.logout_rounded,
                size: 19,
                color: ProfileScreen._textDark,
              ),
              tooltip: 'ចាកចេញពីគណនី',
              onPressed: onLogoutTap,
            ),
          ),
      ],
    );
  }
}

class _ProfileHeaderCard extends StatelessWidget {
  final CustomerAuthState customerAuth;
  final VoidCallback onLoginTap;
  final VoidCallback onRegisterTap;
  final VoidCallback? onEditTap;

  const _ProfileHeaderCard({
    required this.customerAuth,
    required this.onLoginTap,
    required this.onRegisterTap,
    this.onEditTap,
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
            colors: [
              Color(0xFFFF6A2B),
              ProfileScreen._coralOrange,
              ProfileScreen._coralOrangeDark,
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          boxShadow: [
            BoxShadow(
              color: ProfileScreen._coralOrange.withValues(alpha: 0.26),
              blurRadius: 18,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Stack(
          children: [
            Positioned(
              right: -28,
              top: -28,
              child: Container(
                width: 120,
                height: 120,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withValues(alpha: 0.14),
                ),
              ),
            ),
            Positioned(
              right: 26,
              bottom: -36,
              child: Container(
                width: 84,
                height: 84,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withValues(alpha: 0.08),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(18),
              child: !customerAuth.isAuthenticated || user == null
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 54,
                              height: 54,
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.2),
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.55),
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
                            const Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'សូមស្វាគមន៍មកកាន់ ភូមិយើង',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w700,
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
                                  backgroundColor: Colors.white,
                                  foregroundColor: ProfileScreen._coralOrange,
                                  elevation: 0,
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 11),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                ),
                                onPressed: onLoginTap,
                                icon: const Icon(Icons.login_rounded, size: 17),
                                label: const Text(
                                  'ចូលគណនី',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 13,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: OutlinedButton.icon(
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: Colors.white,
                                  side: const BorderSide(
                                    color: Colors.white70,
                                    width: 1.3,
                                  ),
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 11),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                ),
                                onPressed: onRegisterTap,
                                icon: const Icon(
                                  Icons.person_add_alt_1_rounded,
                                  size: 17,
                                ),
                                label: const Text(
                                  'ចុះឈ្មោះថ្មី',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 13,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    )
                  : Row(
                      children: [
                        _ProfileAvatarButton(avatar: user.avatar),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Flexible(
                                    child: Text(
                                      user.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 17,
                                        color: Colors.white,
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
                                      color: Colors.white.withValues(alpha: 0.22),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: const Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          Icons.verified_rounded,
                                          size: 12,
                                          color: Colors.white,
                                        ),
                                        SizedBox(width: 4),
                                        Text(
                                          'បានផ្ទៀងផ្ទាត់',
                                          style: TextStyle(
                                            color: Colors.white,
                                            fontSize: 10,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              if (user.email.isNotEmpty) ...[
                                const SizedBox(height: 3),
                                Text(
                                  user.email,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Colors.white70,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                              if (user.phone.isNotEmpty) ...[
                                const SizedBox(height: 3),
                                Text(
                                  user.phone,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        if (onEditTap != null)
                          Material(
                            color: Colors.white.withValues(alpha: 0.2),
                            shape: const CircleBorder(),
                            child: InkWell(
                              onTap: onEditTap,
                              customBorder: const CircleBorder(),
                              child: const SizedBox(
                                width: 38,
                                height: 38,
                                child: Icon(
                                  Icons.edit_rounded,
                                  color: Colors.white,
                                  size: 18,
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
    );
  }
}

class _ProfileAvatarButton extends ConsumerStatefulWidget {
  final String avatar;

  const _ProfileAvatarButton({required this.avatar});

  @override
  ConsumerState<_ProfileAvatarButton> createState() =>
      _ProfileAvatarButtonState();
}

class _ProfileAvatarButtonState extends ConsumerState<_ProfileAvatarButton> {
  final ImagePicker _picker = ImagePicker();
  final ValueNotifier<bool> _isUploadingNotifier = ValueNotifier<bool>(false);

  @override
  void dispose() {
    _isUploadingNotifier.dispose();
    super.dispose();
  }

  String _resolveMimeType(String filename) {
    final lower = filename.toLowerCase();
    if (lower.endsWith('.png')) return 'image/png';
    if (lower.endsWith('.webp')) return 'image/webp';
    return 'image/jpeg';
  }

  Future<void> _pickAndUpload(ImageSource source) async {
    if (_isUploadingNotifier.value) return;

    try {
      final picked = await _picker.pickImage(
        source: source,
        maxWidth: 400,
        maxHeight: 400,
        imageQuality: 75,
      );
      if (picked == null || !mounted) return;

      _isUploadingNotifier.value = true;
      final bytes = await picked.readAsBytes();
      if (!mounted) return;

      if (bytes.length > 250 * 1024) {
        _isUploadingNotifier.value = false;
        _showToast(
          'ទំហំរូបភាពធំពេក សូមជ្រើសរូបភាពតូចជាង 250KB',
          isError: true,
        );
        return;
      }

      final mime = _resolveMimeType(picked.name);
      final encoded = bytes.length >= 32768
          ? await Isolate.run(() => base64Encode(bytes))
          : base64Encode(bytes);
      if (!mounted) return;

      final ok = await ref
          .read(customerAuthProvider.notifier)
          .updateAvatar('data:$mime;base64,$encoded');
      if (!mounted) return;

      _isUploadingNotifier.value = false;
      if (ok) {
        HapticFeedback.lightImpact();
        _showToast('បានប្តូររូបភាពប្រវត្តិរូបដោយជោគជ័យ!');
      } else {
        final err = ref.read(customerAuthProvider).errorMessage;
        _showToast(
          err ?? 'មិនអាចផ្ទុករូបភាពប្រវត្តិរូបបានទេ',
          isError: true,
        );
      }
    } on PlatformException {
      if (!mounted) return;
      _isUploadingNotifier.value = false;
      _showToast('មិនមានសិទ្ធិចូលប្រើរូបភាព ឬកាមេរ៉ាទេ', isError: true);
    }
  }

  Future<void> _removeAvatar() async {
    if (_isUploadingNotifier.value) return;
    _isUploadingNotifier.value = true;
    final ok = await ref.read(customerAuthProvider.notifier).updateAvatar('');
    if (!mounted) return;
    _isUploadingNotifier.value = false;
    if (ok) {
      HapticFeedback.selectionClick();
      _showToast('បានលុបរូបភាពប្រវត្តិរូបរួចរាល់');
    }
  }

  void _showToast(String message, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor:
            isError ? const Color(0xFFDC2626) : ProfileScreen._successGreen,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  void _showAvatarOptions() {
    if (_isUploadingNotifier.value) return;
    HapticFeedback.selectionClick();

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: ProfileScreen._borderColor,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
              const SizedBox(height: 14),
              const Text(
                'រូបភាពប្រវត្តិរូប',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: ProfileScreen._textDark,
                ),
              ),
              const SizedBox(height: 10),
              ListTile(
                leading: Container(
                  width: 38,
                  height: 38,
                  decoration: const BoxDecoration(
                    color: Color(0xFFFFF4ED),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.photo_library_outlined,
                    color: ProfileScreen._coralOrange,
                    size: 20,
                  ),
                ),
                title: const Text(
                  'ជ្រើសរើសរូបភាពពីវិចិត្រសាល',
                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                ),
                onTap: () {
                  Navigator.pop(ctx);
                  _pickAndUpload(ImageSource.gallery);
                },
              ),
              ListTile(
                leading: Container(
                  width: 38,
                  height: 38,
                  decoration: const BoxDecoration(
                    color: Color(0xFFFFF4ED),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.camera_alt_outlined,
                    color: ProfileScreen._coralOrange,
                    size: 20,
                  ),
                ),
                title: const Text(
                  'ថតរូបថ្មី',
                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                ),
                onTap: () {
                  Navigator.pop(ctx);
                  _pickAndUpload(ImageSource.camera);
                },
              ),
              if (widget.avatar.isNotEmpty)
                ListTile(
                  leading: Container(
                    width: 38,
                    height: 38,
                    decoration: const BoxDecoration(
                      color: Color(0xFFFEF2F2),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.delete_outline_rounded,
                      color: Color(0xFFDC2626),
                      size: 20,
                    ),
                  ),
                  title: const Text(
                    'លុបរូបភាពប្រវត្តិរូប',
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 14,
                      color: Color(0xFFDC2626),
                    ),
                  ),
                  onTap: () {
                    Navigator.pop(ctx);
                    _removeAvatar();
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: _showAvatarOptions,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            width: 60,
            height: 60,
            decoration: BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 2),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.14),
                  blurRadius: 10,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: ClipOval(
              child: ProfileAvatarImage(
                avatar: widget.avatar,
                size: 56,
                fallback: const ColoredBox(
                  color: Colors.white,
                  child: Icon(
                    Icons.person_rounded,
                    color: ProfileScreen._coralOrange,
                    size: 32,
                  ),
                ),
              ),
            ),
          ),
          ValueListenableBuilder<bool>(
            valueListenable: _isUploadingNotifier,
            builder: (_, isUploading, _) {
              if (isUploading) {
                return Positioned.fill(
                  child: Container(
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.45),
                      shape: BoxShape.circle,
                    ),
                    child: const Center(
                      child: SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.2,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                );
              }
              return Positioned(
                right: -2,
                bottom: -2,
                child: Container(
                  width: 22,
                  height: 22,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: ProfileScreen._coralOrange.withValues(alpha: 0.25),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.12),
                        blurRadius: 4,
                      ),
                    ],
                  ),
                  child: const Icon(
                    Icons.camera_alt_rounded,
                    size: 12,
                    color: ProfileScreen._coralOrange,
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _ProfileQuickStatsRow extends ConsumerWidget {
  const _ProfileQuickStatsRow();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ordersCount = ref.watch(ordersProvider.select((list) => list.length));
    final wishlistCount =
        ref.watch(wishlistProvider.select((list) => list.length));
    final cartCount = ref.watch(cartProvider.select((c) => c.totalItemCount));

    return Row(
      children: [
        _ProfileStatCard(
          title: 'ការកុម្ម៉ង់',
          count: '$ordersCount',
          icon: Icons.receipt_long_rounded,
          iconColor: ProfileScreen._coralOrange,
          onTap: () => context.push('/orders'),
        ),
        const SizedBox(width: 10),
        _ProfileStatCard(
          title: 'ពេញចិត្ត',
          count: '$wishlistCount',
          icon: Icons.favorite_rounded,
          iconColor: const Color(0xFFEF4444),
          onTap: () => context.go('/wishlist'),
        ),
        const SizedBox(width: 10),
        _ProfileStatCard(
          title: 'ក្នុងកន្ត្រក',
          count: '$cartCount',
          icon: Icons.shopping_bag_rounded,
          iconColor: const Color(0xFFD97706),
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
            border: Border.all(color: ProfileScreen._borderColor),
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
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(icon, color: iconColor, size: 20),
              ),
              const SizedBox(height: 8),
              Text(
                count,
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 17,
                  color: ProfileScreen._textDark,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: ProfileScreen._textMuted,
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EditContactMenuRow extends StatelessWidget {
  final String phone;
  final String address;
  final VoidCallback onTap;

  const _EditContactMenuRow({
    required this.phone,
    required this.address,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final parts = [phone.trim(), address.trim()]
        .where((s) => s.isNotEmpty)
        .toList();
    final summary = parts.isNotEmpty
        ? parts.join('  •  ')
        : 'បន្ថែមលេខទូរស័ព្ទ និងអាសយដ្ឋានដឹកជញ្ជូន';

    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      leading: Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          color: ProfileScreen._coralOrange.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(11),
        ),
        child: const Icon(
          Icons.edit_location_alt_outlined,
          color: ProfileScreen._coralOrange,
          size: 20,
        ),
      ),
      title: const Text(
        'ព័ត៌មានទំនាក់ទំនង និងដឹកជញ្ជូន',
        style: TextStyle(
          color: ProfileScreen._textDark,
          fontSize: 13.5,
          fontWeight: FontWeight.w600,
        ),
      ),
      subtitle: Text(
        summary,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontSize: 11.5, color: ProfileScreen._textMuted),
      ),
      trailing: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: const Color(0xFFFFF4ED),
          borderRadius: BorderRadius.circular(14),
        ),
        child: const Text(
          'កែប្រែ',
          style: TextStyle(
            color: ProfileScreen._coralOrange,
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      onTap: onTap,
    );
  }
}

class _RestaurantInfoCard extends StatelessWidget {
  final VoidCallback onAboutTap;
  final VoidCallback onLocationTap;
  final VoidCallback onSupportTap;

  const _RestaurantInfoCard({
    required this.onAboutTap,
    required this.onLocationTap,
    required this.onSupportTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: ProfileScreen._borderColor),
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
        child: Column(
          children: [
            Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Container(
                  width: 50,
                  height: 50,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: ProfileScreen._coralOrange.withValues(alpha: 0.35),
                      width: 2,
                    ),
                  ),
                  child: ClipOval(
                    child: Image.asset(
                      'assets/images/phum_yeung_logo.jpg',
                      fit: BoxFit.cover,
                      cacheWidth: 150,
                      cacheHeight: 150,
                      errorBuilder: (_, _, _) => Container(
                        color: ProfileScreen._coralOrange,
                        child: const Icon(
                          Icons.restaurant_rounded,
                          color: Colors.white,
                          size: 24,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'ភោជនីយដ្ឋាន ភូមិយើង',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                          color: ProfileScreen._textDark,
                        ),
                      ),
                      SizedBox(height: 2),
                      Text(
                        'បើកបម្រើរៀងរាល់ថ្ងៃ • 07:00 ព្រឹក - 09:00 យប់',
                        style: TextStyle(
                          color: ProfileScreen._textMuted,
                          fontSize: 11.5,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFFECFDF3),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Text(
                    'កំពុងបើក',
                    style: TextStyle(
                      color: ProfileScreen._successGreen,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1, color: ProfileScreen._borderColor),
          _ModernMenuItem(
            icon: Icons.store_mall_directory_rounded,
            iconColor: ProfileScreen._coralOrange,
            title: 'អំពីហាង និងស្តង់ដារគុណភាព',
            subtitle: 'ផ្ទះបាយខ្មែរអនឡាញ បម្រើរសជាតិខ្មែរពិតៗ',
            onTap: onAboutTap,
          ),
          const Divider(
            height: 1,
            indent: 62,
            color: ProfileScreen._borderColor,
          ),
          _ModernMenuItem(
            icon: Icons.location_on_rounded,
            iconColor: const Color(0xFFEF4444),
            title: 'ទីតាំងផ្ទះបាយ',
            subtitle: 'ផ្លូវ 271 កែងផ្លូវ 371 សង្កាត់បឹងទំពុន រាជធានីភ្នំពេញ',
            onTap: onLocationTap,
          ),
          const Divider(
            height: 1,
            indent: 62,
            color: ProfileScreen._borderColor,
          ),
            _ModernMenuItem(
              icon: Icons.headset_mic_rounded,
              iconColor: const Color(0xFF0D9488),
              title: 'ផ្នែកបម្រើអតិថិជន',
              subtitle: 'Telegram: @phum_yeung_support | 012 345 678',
              onTap: onSupportTap,
            ),
          ],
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
          fontWeight: FontWeight.w700,
          color: ProfileScreen._textMuted,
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
        border: Border.all(color: ProfileScreen._borderColor),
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
          color: ProfileScreen._textDark,
          fontSize: 13.5,
          fontWeight: FontWeight.w600,
        ),
      ),
      subtitle: Text(
        subtitle,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontSize: 11.5, color: ProfileScreen._textMuted),
      ),
      trailing: const Icon(
        Icons.chevron_right_rounded,
        size: 20,
        color: Color(0xFFB4BAC6),
      ),
      onTap: onTap,
    );
  }
}

class _EditContactSheet extends StatefulWidget {
  final String initialPhone;
  final String initialAddress;
  final Future<bool> Function(String phone, String address) onSave;
  final String? Function()? getErrorMessage;

  const _EditContactSheet({
    required this.initialPhone,
    required this.initialAddress,
    required this.onSave,
    this.getErrorMessage,
  });

  @override
  State<_EditContactSheet> createState() => _EditContactSheetState();
}

class _EditContactSheetState extends State<_EditContactSheet> {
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
  void dispose() {
    _phoneController.dispose();
    _addressController.dispose();
    _isSavingNotifier.dispose();
    super.dispose();
  }

  InputDecoration _fieldDecoration(String hint, IconData icon) {
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(color: ProfileScreen._textMuted, fontSize: 13),
      prefixIcon: Icon(icon, size: 19, color: ProfileScreen._coralOrange),
      filled: true,
      fillColor: ProfileScreen._softSurface,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: ProfileScreen._borderColor),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(
          color: ProfileScreen._coralOrange,
          width: 1.4,
        ),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Color(0xFFDC2626), width: 1.2),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Color(0xFFDC2626), width: 1.4),
      ),
    );
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    if (_isSavingNotifier.value) return;

    _isSavingNotifier.value = true;
    final ok = await widget.onSave(
      _phoneController.text.trim(),
      _addressController.text.trim(),
    );
    if (!mounted) return;
    _isSavingNotifier.value = false;

    if (ok) {
      HapticFeedback.lightImpact();
      final messenger = ScaffoldMessenger.of(context);
      Navigator.pop(context);
      messenger.hideCurrentSnackBar();
      messenger.showSnackBar(
        SnackBar(
          content: const Text('បានរក្សាទុកលេខទូរស័ព្ទ និងអាសយដ្ឋានរួចរាល់!'),
          backgroundColor: ProfileScreen._successGreen,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          duration: const Duration(seconds: 2),
        ),
      );
    } else {
      final errMsg = widget.getErrorMessage?.call() ??
          'មិនអាចរក្សាទុកព័ត៌មានទៅ Firebase បានទេ សូមចូលគណនីម្តងទៀត';
      final messenger = ScaffoldMessenger.of(context);
      messenger.hideCurrentSnackBar();
      messenger.showSnackBar(
        SnackBar(
          content: Text(errMsg),
          backgroundColor: const Color(0xFFDC2626),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          duration: const Duration(seconds: 3),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        14,
        20,
        MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: ProfileScreen._borderColor,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'ព័ត៌មានទំនាក់ទំនង និងដឹកជញ្ជូន',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: ProfileScreen._textDark,
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'លេខទូរស័ព្ទ',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: ProfileScreen._textDark,
                ),
              ),
              const SizedBox(height: 6),
              TextFormField(
                controller: _phoneController,
                keyboardType: TextInputType.phone,
                autovalidateMode: AutovalidateMode.onUserInteraction,
                validator: (value) {
                  final trimmed = value?.trim() ?? '';
                  if (trimmed.isEmpty &&
                      _addressController.text.trim().isEmpty) {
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
                style: const TextStyle(
                  fontSize: 13.5,
                  color: ProfileScreen._textDark,
                ),
                decoration: _fieldDecoration('012 345 678', Icons.phone_outlined),
              ),
              const SizedBox(height: 14),
              const Text(
                'អាសយដ្ឋានដឹកជញ្ជូន',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: ProfileScreen._textDark,
                ),
              ),
              const SizedBox(height: 6),
              TextFormField(
                controller: _addressController,
                keyboardType: TextInputType.streetAddress,
                autovalidateMode: AutovalidateMode.onUserInteraction,
                maxLines: 2,
                minLines: 1,
                validator: (value) {
                  final trimmed = value?.trim() ?? '';
                  if (trimmed.isEmpty &&
                      _phoneController.text.trim().isEmpty) {
                    return 'សូមបញ្ចូលអាសយដ្ឋានដឹកជញ្ជូន ឬលេខទូរស័ព្ទ';
                  }
                  return null;
                },
                style: const TextStyle(
                  fontSize: 13.5,
                  color: ProfileScreen._textDark,
                ),
                decoration: _fieldDecoration(
                  'ផ្ទះលេខ..., ផ្លូវ..., សង្កាត់..., រាជធានីភ្នំពេញ',
                  Icons.location_on_outlined,
                ),
              ),
              const SizedBox(height: 20),
              SizedBox(
                height: 50,
                child: ValueListenableBuilder<bool>(
                  valueListenable: _isSavingNotifier,
                  builder: (_, isSaving, _) {
                    return ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: ProfileScreen._coralOrange,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(30),
                        ),
                      ),
                      onPressed: isSaving ? null : _submit,
                      icon: isSaving
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.save_outlined, size: 18),
                      label: Text(
                        isSaving ? 'កំពុងរក្សាទុក...' : 'រក្សាទុកព័ត៌មាន',
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 14.5,
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
