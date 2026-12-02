import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../shared/models/money.dart';
import '../../../cart/presentation/providers/cart_provider.dart';
import '../../../catalog/domain/entities/product.dart';
import '../../../catalog/presentation/providers/catalog_provider.dart';
import '../../../wishlist/presentation/providers/wishlist_provider.dart';

/// Dedicated unfiltered catalog provider so scanning can always match any dish
/// regardless of active search/category filters on the Catalog tab.
final _scanProductsProvider = FutureProvider<List<Product>>((ref) async {
  final repository = ref.watch(catalogRepositoryProvider);
  return repository.getProducts();
});

enum _ScanTabMode { scanner, menuQr }

class ProductScanScreen extends ConsumerStatefulWidget {
  const ProductScanScreen({super.key});

  @override
  ConsumerState<ProductScanScreen> createState() => _ProductScanScreenState();
}

class _ProductScanScreenState extends ConsumerState<ProductScanScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _animController;
  late final Animation<double> _laserAnimation;
  final TextEditingController _codeController = TextEditingController();
  final TextEditingController _qrSearchController = TextEditingController();

  _ScanTabMode _mode = _ScanTabMode.scanner;
  bool _isTorchOn = false;
  bool _isScanningPulse = false;
  String _typedQuery = '';
  String _qrFilterQuery = '';
  String? _errorMessage;
  final List<Product> _recentScans = [];

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    )..repeat(reverse: true);

    _laserAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _animController, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _animController.dispose();
    _codeController.dispose();
    _qrSearchController.dispose();
    super.dispose();
  }

  String _normalizeScanInput(String raw) {
    final trimmed = raw.trim().toLowerCase();
    const prefix = 'phumyeung:dish:';
    if (trimmed.startsWith(prefix)) {
      return trimmed.substring(prefix.length).trim();
    }
    return trimmed;
  }

  Product? _findMatchingProduct(String rawCode, List<Product> products) {
    final query = _normalizeScanInput(rawCode);
    if (query.isEmpty) return null;

    for (final p in products) {
      if (p.id.toLowerCase() == query) return p;
    }
    for (final p in products) {
      if (query.contains(p.id.toLowerCase()) ||
          p.nameKm.toLowerCase().contains(query) ||
          p.nameEn.toLowerCase().contains(query) ||
          p.name.toLowerCase().contains(query)) {
        return p;
      }
    }
    return null;
  }

  List<Product> _filterSuggestions(String rawQuery, List<Product> products) {
    final query = _normalizeScanInput(rawQuery);
    if (query.isEmpty) return const [];
    return products
        .where(
          (p) =>
              p.id.toLowerCase().contains(query) ||
              p.nameKm.toLowerCase().contains(query) ||
              p.nameEn.toLowerCase().contains(query) ||
              p.name.toLowerCase().contains(query),
        )
        .take(5)
        .toList();
  }

  void _recordRecentScan(Product product) {
    _recentScans.removeWhere((item) => item.id == product.id);
    _recentScans.insert(0, product);
    if (_recentScans.length > 8) {
      _recentScans.removeLast();
    }
  }

  void _processScanCode(String rawCode, List<Product> products) {
    final trimmed = rawCode.trim();
    if (trimmed.isEmpty) {
      setState(() => _errorMessage = 'សូមបញ្ចូលលេខកូដ ឬឈ្មោះមុខម្ហូបជាមុនសិន');
      return;
    }

    final matched = _findMatchingProduct(trimmed, products);
    setState(() {
      if (matched != null) {
        _errorMessage = null;
        _recordRecentScan(matched);
      } else {
        _errorMessage = 'រកមិនឃើញមុខម្ហូបជាមួយកូដ "$trimmed" ទេ!';
      }
    });

    if (matched != null) {
      FocusScope.of(context).unfocus();
      _showProductResultModal(matched);
    }
  }

  Future<void> _simulateCameraScan(List<Product> products) async {
    if (_isScanningPulse || products.isEmpty) return;
    setState(() {
      _isScanningPulse = true;
      _errorMessage = null;
    });

    await Future.delayed(const Duration(milliseconds: 650));
    if (!mounted) return;

    final featuredPool = products.where((p) => p.isFeatured).toList();
    final pool = featuredPool.isNotEmpty ? featuredPool : products;
    final nextIndex = _recentScans.length % pool.length;
    final target = pool[nextIndex];

    setState(() {
      _isScanningPulse = false;
      _codeController.text = target.id;
      _typedQuery = target.id;
      _recordRecentScan(target);
    });
    _showProductResultModal(target);
  }

  void _showScanGuideDialog() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: Row(
          children: const [
            Icon(Icons.qr_code_scanner_rounded, color: AppTheme.primaryColor),
            SizedBox(width: 10),
            Expanded(
              child: Text(
                'របៀបប្រើប្រាស់មុខងារស្កេន',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: const [
            _GuideStepRow(
              step: '១',
              text: 'ចុចលើស៊ុមស្កេនដើម្បីសាកល្បងស្កេនមុខម្ហូបពិសេសភ្លាមៗ។',
            ),
            SizedBox(height: 10),
            _GuideStepRow(
              step: '២',
              text: 'វាយលេខកូដ ID ឬឈ្មោះម្ហូប (ខ្មែរ/អង់គ្លេស) ក្នុងប្រអប់ស្វែងរកដើម្បីរកឃើញរហ័ស។',
            ),
            SizedBox(height: 10),
            _GuideStepRow(
              step: '៣',
              text: 'ប្តូរទៅផ្ទាំង "កូដ QR មុខម្ហូប" ដើម្បីបង្កើត និងមើល QR Code របស់មុខម្ហូបនីមួយៗ។',
            ),
          ],
        ),
        actions: [
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('យល់ព្រម'),
          ),
        ],
      ),
    );
  }

  void _showDishQrDialog(Product product, List<Product> allProducts) {
    final qrPayload = 'phumyeung:dish:${product.id}';
    final money = Money(amount: product.price);

    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        backgroundColor: Colors.white,
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: AppTheme.primarySubtle,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(Icons.qr_code_2_rounded, color: AppTheme.primaryColor),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          product.displayName,
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          '${money.format(targetCurrency: Currency.usd)} • ${money.format(targetCurrency: Currency.khr)}',
                          style: const TextStyle(
                            color: AppTheme.secondaryDark,
                            fontWeight: FontWeight.w600,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, color: AppTheme.textMuted),
                    onPressed: () => Navigator.pop(ctx),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppTheme.backgroundColor,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: AppTheme.secondaryColor.withValues(alpha: 0.45)),
                ),
                child: QrImageView(
                  data: qrPayload,
                  version: QrVersions.auto,
                  size: 190,
                  backgroundColor: Colors.white,
                  eyeStyle: const QrEyeStyle(
                    eyeShape: QrEyeShape.square,
                    color: AppTheme.primaryColor,
                  ),
                  dataModuleStyle: const QrDataModuleStyle(
                    dataModuleShape: QrDataModuleShape.square,
                    color: AppTheme.textDark,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  qrPayload,
                  style: const TextStyle(fontSize: 11, color: AppTheme.textMuted),
                  textAlign: TextAlign.center,
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  icon: const Icon(Icons.qr_code_scanner_rounded, size: 18),
                  label: const Text('សាកល្បងស្កេន QR នេះ'),
                  onPressed: () {
                    Navigator.pop(ctx);
                    setState(() {
                      _mode = _ScanTabMode.scanner;
                      _codeController.text = qrPayload;
                      _typedQuery = qrPayload;
                    });
                    _processScanCode(qrPayload, allProducts);
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showProductResultModal(Product product) {
    final money = Money(amount: product.price);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Consumer(
        builder: (context, sheetRef, _) {
          final wishlist = sheetRef.watch(wishlistProvider);
          final isSaved = wishlist.any((item) => item.id == product.id);

          return Container(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
            ),
            child: SafeArea(
              top: false,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 42,
                      height: 4,
                      margin: const EdgeInsets.only(bottom: 14),
                      decoration: BoxDecoration(
                        color: Colors.grey.shade300,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: const BoxDecoration(
                          color: AppTheme.accentSubtle,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.check_circle_rounded,
                          color: AppTheme.accentColor,
                          size: 22,
                        ),
                      ),
                      const SizedBox(width: 10),
                      const Expanded(
                        child: Text(
                          'ស្កេនឃើញមុខម្ហូបជោគជ័យ!',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 15.5,
                            color: AppTheme.accentColor,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: isSaved ? 'ដកចេញពីចូលចិត្ត' : 'រក្សាទុកចូលចិត្ត',
                        onPressed: () {
                          sheetRef.read(wishlistProvider.notifier).toggleWishlist(product);
                        },
                        icon: Icon(
                          isSaved ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                          color: isSaved ? Colors.red : AppTheme.textMuted,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppTheme.backgroundColor,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: AppTheme.borderColor),
                    ),
                    child: Row(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(14),
                          child: CachedNetworkImage(
                            imageUrl: product.primaryImage,
                            width: 86,
                            height: 86,
                            fit: BoxFit.cover,
                            memCacheWidth: 240,
                            fadeInDuration: const Duration(milliseconds: 120),
                            placeholder: (context, url) => Container(color: Colors.grey.shade100),
                            errorWidget: (context, url, error) => Container(
                              width: 86,
                              height: 86,
                              color: AppTheme.primarySubtle,
                              child: const Icon(Icons.restaurant, color: AppTheme.primaryColor),
                            ),
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                product.displayName,
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 15.5,
                                  color: AppTheme.textDark,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              if (product.displaySubtitle.isNotEmpty) ...[
                                const SizedBox(height: 2),
                                Text(
                                  product.displaySubtitle,
                                  style: const TextStyle(color: AppTheme.textMuted, fontSize: 12),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  Text(
                                    money.format(targetCurrency: Currency.usd),
                                    style: const TextStyle(
                                      color: AppTheme.primaryColor,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 16.5,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: AppTheme.secondarySubtle,
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Text(
                                      money.format(targetCurrency: Currency.khr),
                                      style: const TextStyle(
                                        color: AppTheme.secondaryDark,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 11.5,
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
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 13),
                            foregroundColor: AppTheme.primaryColor,
                            side: const BorderSide(color: AppTheme.primaryColor),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                          icon: const Icon(Icons.visibility_outlined, size: 18),
                          onPressed: () {
                            Navigator.pop(ctx);
                            this.context.push('/product/${product.id}');
                          },
                          label: const Text('មើលលម្អិត', style: TextStyle(fontWeight: FontWeight.bold)),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppTheme.primaryColor,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 13),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                          icon: const Icon(Icons.add_shopping_cart_rounded, size: 18),
                          onPressed: product.isOutOfStock
                              ? null
                              : () {
                                  ref.read(cartProvider.notifier).addToCart(product);
                                  Navigator.pop(ctx);
                                  ScaffoldMessenger.of(this.context).showSnackBar(
                                    SnackBar(
                                      content: Text('បានបន្ថែម ${product.displayName} ទៅកន្ត្រក!'),
                                      backgroundColor: AppTheme.primaryColor,
                                      duration: const Duration(seconds: 2),
                                    ),
                                  );
                                },
                          label: Text(
                            product.isOutOfStock ? 'អស់ស្តុក' : 'ដាក់ក្នុងកន្ត្រក',
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final productsAsync = ref.watch(_scanProductsProvider);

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
                Icons.qr_code_scanner_rounded,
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
                  'ស្កេនម៉ឺនុយ និងកូដម្ហូប',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15.5, color: AppTheme.textDark),
                ),
                Text(
                  'QR & Smart Dish Lookup',
                  style: TextStyle(fontSize: 11, color: AppTheme.textMuted, fontWeight: FontWeight.w600),
                ),
              ],
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.help_outline_rounded, color: AppTheme.textDark),
            tooltip: 'របៀបប្រើប្រាស់',
            onPressed: _showScanGuideDialog,
          ),
          const _ScanCartButton(),
          const SizedBox(width: 6),
        ],
      ),
      body: productsAsync.when(
        loading: () => const Center(
          child: CircularProgressIndicator(color: AppTheme.primaryColor),
        ),
        error: (err, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.wifi_off_rounded, size: 48, color: AppTheme.textMuted),
                const SizedBox(height: 12),
                Text(
                  'មិនអាចទាញបញ្ជីមុខម្ហូបបានទេ: $err',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: AppTheme.textMuted),
                ),
                const SizedBox(height: 14),
                ElevatedButton.icon(
                  onPressed: () => ref.invalidate(_scanProductsProvider),
                  icon: const Icon(Icons.refresh),
                  label: const Text('ព្យាយាមម្តងទៀត'),
                ),
              ],
            ),
          ),
        ),
        data: (products) {
          return RefreshIndicator(
            color: AppTheme.primaryColor,
            onRefresh: () async {
              ref.read(catalogRepositoryProvider).clearCache();
              ref.invalidate(_scanProductsProvider);
            },
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _ModeToggleBar(
                    mode: _mode,
                    onChanged: (next) => setState(() => _mode = next),
                  ),
                  const SizedBox(height: 16),
                  if (_mode == _ScanTabMode.scanner)
                    _buildScannerBody(products)
                  else
                    _buildMenuQrBody(products),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildScannerBody(List<Product> products) {
    final suggestions = _filterSuggestions(_typedQuery, products);
    final quickSamples = _pickQuickSamples(products);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Hero Studio Viewfinder Card
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF280B12), Color(0xFF171015), Color(0xFF10131C)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: AppTheme.secondaryColor.withValues(alpha: 0.4),
              width: 1.2,
            ),
            boxShadow: [
              BoxShadow(
                color: AppTheme.primaryDark.withValues(alpha: 0.22),
                blurRadius: 18,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: Colors.white12),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: _isScanningPulse
                                ? AppTheme.secondaryLight
                                : const Color(0xFF4ADE80),
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          _isScanningPulse
                              ? 'កំពុងស្កេន...'
                              : _isTorchOn
                                  ? 'ភ្លើងពិលកំពុងបើក'
                                  : 'រួចរាល់សម្រាប់ស្កេន',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                  InkWell(
                    onTap: () => setState(() => _isTorchOn = !_isTorchOn),
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: _isTorchOn
                            ? AppTheme.secondaryColor.withValues(alpha: 0.25)
                            : Colors.white.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: _isTorchOn ? AppTheme.secondaryColor : Colors.white24,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            _isTorchOn ? Icons.flash_on_rounded : Icons.flash_off_rounded,
                            size: 16,
                            color: _isTorchOn ? AppTheme.secondaryLight : Colors.white70,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            _isTorchOn ? 'បិទភ្លើង' : 'ភ្លើងពិល',
                            style: TextStyle(
                              color: _isTorchOn ? AppTheme.secondaryLight : Colors.white70,
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              GestureDetector(
                onTap: () => _simulateCameraScan(products),
                child: Container(
                  width: 224,
                  height: 224,
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.42),
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(color: Colors.white12),
                    gradient: _isTorchOn
                        ? RadialGradient(
                            colors: [
                              AppTheme.secondaryLight.withValues(alpha: 0.22),
                              Colors.black.withValues(alpha: 0.45),
                            ],
                          )
                        : null,
                  ),
                  child: Stack(
                    children: [
                      const _CornerBracket(top: 12, left: 12, isTop: true, isLeft: true),
                      const _CornerBracket(top: 12, right: 12, isTop: true, isLeft: false),
                      const _CornerBracket(bottom: 12, left: 12, isTop: false, isLeft: true),
                      const _CornerBracket(bottom: 12, right: 12, isTop: false, isLeft: false),
                      Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              _isScanningPulse
                                  ? Icons.center_focus_strong_rounded
                                  : Icons.qr_code_2_rounded,
                              size: 88,
                              color: Colors.white.withValues(alpha: _isScanningPulse ? 0.35 : 0.16),
                            ),
                            const SizedBox(height: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: const Text(
                                'ចុចដើម្បីស្កេនសាកល្បង',
                                style: TextStyle(
                                  color: AppTheme.secondaryLight,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      AnimatedBuilder(
                        animation: _laserAnimation,
                        builder: (context, child) {
                          return Positioned(
                            top: 20 + (_laserAnimation.value * 180),
                            left: 20,
                            right: 20,
                            child: Container(
                              height: 3,
                              decoration: BoxDecoration(
                                gradient: const LinearGradient(
                                  colors: [
                                    Colors.transparent,
                                    AppTheme.secondaryColor,
                                    Colors.white,
                                    AppTheme.secondaryColor,
                                    Colors.transparent,
                                  ],
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: AppTheme.secondaryColor.withValues(alpha: 0.85),
                                    blurRadius: 10,
                                    spreadRadius: 2,
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
              const Text(
                'ដាក់ QR Code មុខម្ហូបក្នុងស៊ុម ឬវាយកូដខាងក្រោមដើម្បីមើលតម្លៃ និងកុម្ម៉ង់ភ្លាមៗ',
                style: TextStyle(color: Colors.white70, fontSize: 12, height: 1.4),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),

        const SizedBox(height: 18),

        // Smart Search & Code Input Card
        Container(
          padding: const EdgeInsets.all(14),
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
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'ស្វែងរកតាមលេខកូដ ឬឈ្មោះម្ហូប',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 13.5,
                  color: AppTheme.textDark,
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _codeController,
                      onChanged: (val) => setState(() {
                        _typedQuery = val;
                        if (_errorMessage != null) _errorMessage = null;
                      }),
                      onSubmitted: (val) => _processScanCode(val, products),
                      decoration: InputDecoration(
                        hintText: 'ឧ. កកូរ, មាន់, ឬកូដ ID...',
                        hintStyle: const TextStyle(color: AppTheme.textLight, fontSize: 12.5),
                        prefixIcon: const Icon(Icons.qr_code_rounded, color: AppTheme.primaryColor),
                        suffixIcon: _typedQuery.isNotEmpty
                            ? IconButton(
                                icon: const Icon(Icons.close, size: 18, color: AppTheme.textMuted),
                                onPressed: () {
                                  _codeController.clear();
                                  setState(() {
                                    _typedQuery = '';
                                    _errorMessage = null;
                                  });
                                },
                              )
                            : null,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.primaryColor,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    onPressed: () => _processScanCode(_codeController.text, products),
                    child: const Icon(Icons.search_rounded, size: 22),
                  ),
                ],
              ),
              if (_errorMessage != null) ...[
                const SizedBox(height: 10),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: AppTheme.primarySubtle,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AppTheme.primaryLight.withValues(alpha: 0.4)),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.error_outline, color: AppTheme.primaryColor, size: 18),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _errorMessage!,
                          style: const TextStyle(color: AppTheme.primaryDark, fontSize: 12),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              if (suggestions.isNotEmpty) ...[
                const SizedBox(height: 12),
                const Text(
                  'លទ្ធផលរហ័ស:',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.textMuted,
                  ),
                ),
                const SizedBox(height: 6),
                ...suggestions.map(
                  (item) => Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: _DishCompactTile(
                      product: item,
                      onTap: () {
                        setState(() => _recordRecentScan(item));
                        _showProductResultModal(item);
                      },
                      trailing: IconButton(
                        tooltip: 'មើល QR Code',
                        icon: const Icon(Icons.qr_code_2_rounded, color: AppTheme.secondaryDark),
                        onPressed: () => _showDishQrDialog(item, products),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),

        // Recent Scans Section
        if (_recentScans.isNotEmpty) ...[
          const SizedBox(height: 20),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'ប្រវត្តិស្កេនថ្មីៗ',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 15,
                  color: AppTheme.textDark,
                ),
              ),
              TextButton(
                onPressed: () => setState(() => _recentScans.clear()),
                child: const Text('សម្អាត', style: TextStyle(color: AppTheme.primaryColor)),
              ),
            ],
          ),
          const SizedBox(height: 6),
          SizedBox(
            height: 126,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: _recentScans.length,
              separatorBuilder: (_, _) => const SizedBox(width: 10),
              itemBuilder: (context, index) {
                final dish = _recentScans[index];
                final money = Money(amount: dish.price);
                return InkWell(
                  onTap: () => _showProductResultModal(dish),
                  borderRadius: BorderRadius.circular(16),
                  child: Container(
                    width: 220,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: AppTheme.borderColor),
                    ),
                    child: Row(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: CachedNetworkImage(
                            imageUrl: dish.primaryImage,
                            width: 72,
                            height: 104,
                            fit: BoxFit.cover,
                            memCacheWidth: 220,
                            fadeInDuration: const Duration(milliseconds: 120),
                            errorWidget: (_, _, _) => Container(
                              width: 72,
                              color: AppTheme.primarySubtle,
                              child: const Icon(Icons.restaurant, color: AppTheme.primaryColor),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                dish.displayName,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 12.5,
                                  color: AppTheme.textDark,
                                ),
                              ),
                              Text(
                                money.format(targetCurrency: Currency.usd),
                                style: const TextStyle(
                                  color: AppTheme.primaryColor,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 13.5,
                                ),
                              ),
                              Align(
                                alignment: Alignment.centerRight,
                                child: InkWell(
                                  onTap: () {
                                    ref.read(cartProvider.notifier).addToCart(dish);
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text('បានបន្ថែម ${dish.displayName} ទៅកន្ត្រក!'),
                                        backgroundColor: AppTheme.primaryColor,
                                        duration: const Duration(seconds: 2),
                                      ),
                                    );
                                  },
                                  borderRadius: BorderRadius.circular(8),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                                    decoration: BoxDecoration(
                                      color: AppTheme.primarySubtle,
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: const Text(
                                      '+ កន្ត្រក',
                                      style: TextStyle(
                                        color: AppTheme.primaryColor,
                                        fontSize: 11,
                                        fontWeight: FontWeight.bold,
                                      ),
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
              },
            ),
          ),
        ],

        const SizedBox(height: 20),

        // Dynamic Quick Scan Samples from real catalog
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              'មុខម្ហូបពេញនិយមសម្រាប់តេស្តស្កេន',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 15,
                color: AppTheme.textDark,
              ),
            ),
            TextButton(
              onPressed: () => setState(() => _mode = _ScanTabMode.menuQr),
              child: const Text('មើល QR ទាំងអស់', style: TextStyle(color: AppTheme.secondaryDark)),
            ),
          ],
        ),
        const SizedBox(height: 6),
        ...quickSamples.map(
          (dish) => Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _DishCompactTile(
              product: dish,
              onTap: () {
                _codeController.text = dish.id;
                setState(() => _typedQuery = dish.id);
                _processScanCode(dish.id, products);
              },
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    tooltip: 'បង្ហាញ QR Code',
                    icon: const Icon(Icons.qr_code_2_rounded, color: AppTheme.secondaryDark),
                    onPressed: () => _showDishQrDialog(dish, products),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: AppTheme.primaryColor,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Text(
                      'ស្កេន',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 11.5,
                        fontWeight: FontWeight.bold,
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
  }

  Widget _buildMenuQrBody(List<Product> products) {
    final filtered = _qrFilterQuery.trim().isEmpty
        ? products.take(24).toList()
        : _filterSuggestions(_qrFilterQuery, products);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppTheme.secondarySubtle,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppTheme.secondaryColor.withValues(alpha: 0.45)),
          ),
          child: Row(
            children: const [
              Icon(Icons.qr_code_2_rounded, color: AppTheme.secondaryDark, size: 28),
              SizedBox(width: 12),
              Expanded(
                child: Text(
                  'ចុចលើមុខម្ហូបណាមួយដើម្បីបង្ហាញកូដ QR ផ្ទាល់ខ្លួនរបស់មុខម្ហូប និងសាកល្បងស្កេនភ្លាមៗ។',
                  style: TextStyle(fontSize: 12.5, color: AppTheme.textDark, height: 1.4),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        TextField(
          controller: _qrSearchController,
          onChanged: (val) => setState(() => _qrFilterQuery = val),
          decoration: InputDecoration(
            hintText: 'ស្វែងរកមុខម្ហូបដើម្បីបង្កើត QR...',
            prefixIcon: const Icon(Icons.search, color: AppTheme.primaryColor),
            suffixIcon: _qrFilterQuery.isNotEmpty
                ? IconButton(
                    icon: const Icon(Icons.close, size: 18),
                    onPressed: () {
                      _qrSearchController.clear();
                      setState(() => _qrFilterQuery = '');
                    },
                  )
                : null,
          ),
        ),
        const SizedBox(height: 14),
        if (filtered.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(28),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppTheme.borderColor),
            ),
            child: Column(
              children: const [
                Icon(Icons.search_off_rounded, size: 40, color: AppTheme.textMuted),
                SizedBox(height: 8),
                Text('រកមិនឃើញមុខម្ហូបត្រូវនឹងការស្វែងរកទេ', style: TextStyle(color: AppTheme.textMuted)),
              ],
            ),
          )
        else
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
              childAspectRatio: 0.78,
            ),
            itemCount: filtered.length,
            itemBuilder: (context, index) {
              final dish = filtered[index];
              final money = Money(amount: dish.price);

              return InkWell(
                onTap: () => _showDishQrDialog(dish, products),
                borderRadius: BorderRadius.circular(18),
                child: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: AppTheme.borderColor),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.03),
                        blurRadius: 8,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Center(
                          child: Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: AppTheme.backgroundColor,
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: QrImageView(
                              data: 'phumyeung:dish:${dish.id}',
                              version: QrVersions.auto,
                              backgroundColor: Colors.white,
                              eyeStyle: const QrEyeStyle(
                                eyeShape: QrEyeShape.square,
                                color: AppTheme.primaryColor,
                              ),
                              dataModuleStyle: const QrDataModuleStyle(
                                dataModuleShape: QrDataModuleShape.square,
                                color: AppTheme.textDark,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        dish.displayName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                          color: AppTheme.textDark,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            money.format(targetCurrency: Currency.usd),
                            style: const TextStyle(
                              color: AppTheme.primaryColor,
                              fontWeight: FontWeight.bold,
                              fontSize: 12.5,
                            ),
                          ),
                          Text(
                            money.format(targetCurrency: Currency.khr),
                            style: const TextStyle(
                              color: AppTheme.secondaryDark,
                              fontWeight: FontWeight.w600,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
      ],
    );
  }

  List<Product> _pickQuickSamples(List<Product> products) {
    final featured = products.where((p) => p.isFeatured).toList();
    if (featured.length >= 4) return featured.take(4).toList();
    return products.take(4).toList();
  }
}

class _ModeToggleBar extends StatelessWidget {
  final _ScanTabMode mode;
  final ValueChanged<_ScanTabMode> onChanged;

  const _ModeToggleBar({required this.mode, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.borderColor),
      ),
      child: Row(
        children: [
          _ModeTabButton(
            label: 'ស្កេនកូដម្ហូប',
            icon: Icons.qr_code_scanner_rounded,
            selected: mode == _ScanTabMode.scanner,
            onTap: () => onChanged(_ScanTabMode.scanner),
          ),
          _ModeTabButton(
            label: 'កូដ QR មុខម្ហូប',
            icon: Icons.qr_code_2_rounded,
            selected: mode == _ScanTabMode.menuQr,
            onTap: () => onChanged(_ScanTabMode.menuQr),
          ),
        ],
      ),
    );
  }
}

class _ModeTabButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  const _ModeTabButton({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: selected ? AppTheme.primaryColor : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 17, color: selected ? Colors.white : AppTheme.textMuted),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.bold,
                  color: selected ? Colors.white : AppTheme.textMuted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CornerBracket extends StatelessWidget {
  final double? top;
  final double? bottom;
  final double? left;
  final double? right;
  final bool isTop;
  final bool isLeft;

  const _CornerBracket({
    this.top,
    this.bottom,
    this.left,
    this.right,
    required this.isTop,
    required this.isLeft,
  });

  @override
  Widget build(BuildContext context) {
    const side = BorderSide(color: AppTheme.secondaryColor, width: 4);
    return Positioned(
      top: top,
      bottom: bottom,
      left: left,
      right: right,
      child: Container(
        width: 28,
        height: 28,
        decoration: BoxDecoration(
          border: Border(
            top: isTop ? side : BorderSide.none,
            bottom: isTop ? BorderSide.none : side,
            left: isLeft ? side : BorderSide.none,
            right: isLeft ? BorderSide.none : side,
          ),
        ),
      ),
    );
  }
}

class _DishCompactTile extends StatelessWidget {
  final Product product;
  final VoidCallback onTap;
  final Widget? trailing;

  const _DishCompactTile({
    required this.product,
    required this.onTap,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final money = Money(amount: product.price);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppTheme.borderColor),
        ),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: CachedNetworkImage(
                imageUrl: product.primaryImage,
                width: 54,
                height: 54,
                fit: BoxFit.cover,
                memCacheWidth: 160,
                fadeInDuration: const Duration(milliseconds: 120),
                errorWidget: (_, _, _) => Container(
                  width: 54,
                  height: 54,
                  color: AppTheme.primarySubtle,
                  child: const Icon(Icons.restaurant, color: AppTheme.primaryColor),
                ),
              ),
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
                      fontSize: 13.5,
                      color: AppTheme.textDark,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${money.format(targetCurrency: Currency.usd)} • ${money.format(targetCurrency: Currency.khr)}',
                    style: const TextStyle(
                      color: AppTheme.primaryColor,
                      fontWeight: FontWeight.w600,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
            ?trailing,
          ],
        ),
      ),
    );
  }
}

class _GuideStepRow extends StatelessWidget {
  final String step;
  final String text;

  const _GuideStepRow({required this.step, required this.text});

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CircleAvatar(
          radius: 12,
          backgroundColor: AppTheme.primarySubtle,
          child: Text(
            step,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.bold,
              color: AppTheme.primaryColor,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(fontSize: 12.5, height: 1.4, color: AppTheme.textDark),
          ),
        ),
      ],
    );
  }
}

class _ScanCartButton extends ConsumerWidget {
  const _ScanCartButton();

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
