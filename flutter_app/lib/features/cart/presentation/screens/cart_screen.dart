import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_app/features/cart/presentation/providers/cart_provider.dart';
import 'package:flutter_app/shared/models/money.dart';
import 'package:flutter_app/shared/widgets/app_back_button.dart';

class CartScreen extends ConsumerStatefulWidget {
  const CartScreen({super.key});

  @override
  ConsumerState<CartScreen> createState() => _CartScreenState();
}

class _CartScreenState extends ConsumerState<CartScreen> {
  static const Color _coralOrange = Color(0xFFF95620);
  static const Color _bgColor = Color(0xFFFBFBFC);
  static const Color _borderColor = Color(0xFFECEEF2);
  static const Color _softSurface = Color(0xFFF4F5F7);
  static const Color _textDark = Color(0xFF1A1D26);
  static const Color _textMuted = Color(0xFF8E95A2);
  static const Color _successGreen = Color(0xFF16A34A);

  final _promoFormKey = GlobalKey<FormState>();
  final TextEditingController _promoController = TextEditingController();
  bool _isApplyingPromo = false;

  @override
  void dispose() {
    _promoController.dispose();
    super.dispose();
  }

  Future<void> _applyPromo(String code) async {
    final cleanCode = code.trim().toUpperCase();
    if (cleanCode.isEmpty || _isApplyingPromo) return;

    _promoController.text = cleanCode;
    setState(() => _isApplyingPromo = true);

    final success =
        await ref.read(cartProvider.notifier).applyPromoCode(cleanCode);
    if (!mounted) return;
    setState(() => _isApplyingPromo = false);

    final appliedCode = ref.read(cartProvider).promoCode;
    FocusScope.of(context).unfocus();
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          success
              ? 'អនុវត្តកូដបញ្ចុះតម្លៃ ${appliedCode ?? cleanCode} បានជោគជ័យ!'
              : 'កូដមិនត្រឹមត្រូវទេ (សាកល្បង PHUM10 ឬ KHMER20)',
        ),
        backgroundColor: success ? _successGreen : const Color(0xFFDC2626),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  void _confirmClearCart() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text(
          'សម្អាតកន្ត្រកកុម្ម៉ង់',
          style: TextStyle(fontWeight: FontWeight.w700, color: _textDark),
        ),
        content: const Text(
          'តើអ្នកពិតជាចង់លុបមុខម្ហូបទាំងអស់ចេញពីកន្ត្រកមែនទេ?',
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
              ref.read(cartProvider.notifier).clearCart();
            },
            child: const Text(
              'សម្អាតទាំងអស់',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cartState = ref.watch(cartProvider);
    final cartNotifier = ref.read(cartProvider.notifier);

    return Scaffold(
      backgroundColor: _bgColor,
      appBar: AppBar(
        backgroundColor: _bgColor,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        leadingWidth: 64,
        leading: const AppBackButton(),
        title: const Text(
          'កន្ត្រកកុម្ម៉ង់',
          style: TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: 18,
            color: _textDark,
          ),
        ),
        actions: [
          if (!cartState.isEmpty)
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                  border: Border.all(color: _borderColor),
                ),
                child: IconButton(
                  icon: const Icon(
                    Icons.delete_outline_rounded,
                    size: 20,
                    color: _textDark,
                  ),
                  tooltip: 'សម្អាតកន្ត្រក',
                  onPressed: _confirmClearCart,
                ),
              ),
            ),
        ],
      ),
      body: cartState.isEmpty
          ? _buildEmptyState(context)
          : SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Section header + Add more link
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'មុខម្ហូបក្នុងកន្ត្រក (${cartState.totalItemCount})',
                        style: const TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w700,
                          color: _textDark,
                        ),
                      ),
                      TextButton(
                        onPressed: () => context.go('/catalog'),
                        style: TextButton.styleFrom(
                          foregroundColor: _coralOrange,
                          padding: EdgeInsets.zero,
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        child: const Text(
                          'បន្ថែមមុខម្ហូប +',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),

                  // Modern Cart Items Card
                  Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: _borderColor),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.025),
                          blurRadius: 10,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    padding: const EdgeInsets.all(14),
                    child: ListView.separated(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: cartState.itemList.length,
                      separatorBuilder: (_, _) =>
                          const Divider(height: 22, color: _borderColor),
                      itemBuilder: (context, index) {
                        final item = cartState.itemList[index];
                        final itemMoney = Money(amount: item.product.price);

                        return RepaintBoundary(
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              GestureDetector(
                                onTap: () =>
                                    context.push('/product/${item.product.id}'),
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(14),
                                  child: CachedNetworkImage(
                                    imageUrl: item.product.primaryImage,
                                    width: 76,
                                    height: 76,
                                    fit: BoxFit.cover,
                                    memCacheWidth: 180,
                                    fadeInDuration:
                                        const Duration(milliseconds: 90),
                                    placeholder: (_, _) =>
                                        const ColoredBox(color: _softSurface),
                                    errorWidget: (_, _, _) => Container(
                                      width: 76,
                                      height: 76,
                                      color: _softSurface,
                                      child: const Icon(
                                        Icons.restaurant,
                                        color: _textMuted,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: GestureDetector(
                                  onTap: () => context
                                      .push('/product/${item.product.id}'),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        item.product.displayName,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 14.5,
                                          color: _textDark,
                                        ),
                                      ),
                                      if (item.product.displaySubtitle
                                          .isNotEmpty) ...[
                                        const SizedBox(height: 2),
                                        Text(
                                          item.product.displaySubtitle,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontSize: 11.5,
                                            color: _textMuted,
                                          ),
                                        ),
                                      ],
                                      const SizedBox(height: 6),
                                      Text(
                                        itemMoney.format(
                                            targetCurrency: Currency.usd),
                                        style: const TextStyle(
                                          color: _coralOrange,
                                          fontWeight: FontWeight.w800,
                                          fontSize: 15,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),

                              // Clean Circular +/- Quantity Controls
                              Container(
                                padding: const EdgeInsets.all(3),
                                decoration: BoxDecoration(
                                  color: _softSurface,
                                  borderRadius: BorderRadius.circular(24),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    InkWell(
                                      onTap: () => cartNotifier.updateQuantity(
                                        item.product.id,
                                        item.quantity - 1,
                                      ),
                                      borderRadius: BorderRadius.circular(18),
                                      child: Container(
                                        width: 30,
                                        height: 30,
                                        decoration: const BoxDecoration(
                                          color: Colors.white,
                                          shape: BoxShape.circle,
                                        ),
                                        child: Icon(
                                          item.quantity <= 1
                                              ? Icons.delete_outline_rounded
                                              : Icons.remove_rounded,
                                          size: 16,
                                          color: item.quantity <= 1
                                              ? const Color(0xFFDC2626)
                                              : _textDark,
                                        ),
                                      ),
                                    ),
                                    Padding(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 10),
                                      child: Text(
                                        '${item.quantity}',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 14,
                                          color: _textDark,
                                        ),
                                      ),
                                    ),
                                    InkWell(
                                      onTap: () => cartNotifier.updateQuantity(
                                        item.product.id,
                                        item.quantity + 1,
                                      ),
                                      borderRadius: BorderRadius.circular(18),
                                      child: Container(
                                        width: 30,
                                        height: 30,
                                        decoration: const BoxDecoration(
                                          color: _coralOrange,
                                          shape: BoxShape.circle,
                                        ),
                                        child: const Icon(
                                          Icons.add_rounded,
                                          size: 17,
                                          color: Colors.white,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),

                  const SizedBox(height: 18),

                  // Modern Promo Code Card
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: _borderColor),
                    ),
                    child: Form(
                      key: _promoFormKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: TextFormField(
                                  controller: _promoController,
                                  textCapitalization:
                                      TextCapitalization.characters,
                                  validator: (value) {
                                    if (value == null || value.trim().isEmpty) {
                                      return 'សូមបញ្ចូលកូដបញ្ចុះតម្លៃ';
                                    }
                                    return null;
                                  },
                                  style: const TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w600,
                                    color: _textDark,
                                  ),
                                  decoration: InputDecoration(
                                    hintText: 'បញ្ចូលកូដបញ្ចុះតម្លៃ...',
                                    hintStyle: const TextStyle(
                                      fontSize: 13,
                                      color: _textMuted,
                                    ),
                                    prefixIcon: const Icon(
                                      Icons.confirmation_number_outlined,
                                      size: 19,
                                      color: _coralOrange,
                                    ),
                                    filled: true,
                                    fillColor: _softSurface,
                                    contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                      vertical: 12,
                                    ),
                                    border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(30),
                                      borderSide: BorderSide.none,
                                    ),
                                    enabledBorder: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(30),
                                      borderSide: const BorderSide(
                                          color: _borderColor),
                                    ),
                                    focusedBorder: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(30),
                                      borderSide: const BorderSide(
                                          color: _coralOrange),
                                    ),
                                    suffixIcon: cartState.promoCode != null
                                        ? IconButton(
                                            icon: const Icon(
                                              Icons.close_rounded,
                                              size: 18,
                                              color: _textMuted,
                                            ),
                                            onPressed: () {
                                              cartNotifier.removePromoCode();
                                              _promoController.clear();
                                            },
                                          )
                                        : null,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              SizedBox(
                                height: 46,
                                child: ElevatedButton(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: _coralOrange,
                                    foregroundColor: Colors.white,
                                    elevation: 0,
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 20),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(30),
                                    ),
                                  ),
                                  onPressed: _isApplyingPromo
                                      ? null
                                      : () {
                                          if (!(_promoFormKey.currentState
                                                  ?.validate() ??
                                              false)) {
                                            return;
                                          }
                                          _applyPromo(_promoController.text);
                                        },
                                  child: _isApplyingPromo
                                      ? const SizedBox(
                                          width: 18,
                                          height: 18,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            color: Colors.white,
                                          ),
                                        )
                                      : const Text(
                                          'អនុវត្ត',
                                          style: TextStyle(
                                            fontWeight: FontWeight.w700,
                                            fontSize: 13.5,
                                          ),
                                        ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          if (cartState.promoCode != null)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 6),
                              decoration: BoxDecoration(
                                color: const Color(0xFFECFDF3),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Icons.check_circle_rounded,
                                    size: 15,
                                    color: _successGreen,
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    'កំពុងប្រើប្រាស់កូដ៖ ${cartState.promoCode}',
                                    style: const TextStyle(
                                      color: _successGreen,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            )
                          else
                            Wrap(
                              spacing: 8,
                              runSpacing: 6,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                const Text(
                                  'កូដណែនាំ៖',
                                  style: TextStyle(
                                      fontSize: 11.5, color: _textMuted),
                                ),
                                _promoChip('PHUM10'),
                                _promoChip('KHMER20'),
                              ],
                            ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 18),

                  // Order Summary Card
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: _borderColor),
                    ),
                    child: Column(
                      children: [
                        _costRow(
                          'តម្លៃមុខម្ហូបសរុប',
                          Money(amount: cartState.subtotal)
                              .format(targetCurrency: Currency.usd),
                        ),
                        if (cartState.discountAmount > 0) ...[
                          const SizedBox(height: 10),
                          _costRow(
                            'បញ្ចុះតម្លៃ (${cartState.promoCode})',
                            '-${Money(amount: cartState.discountAmount).format(targetCurrency: Currency.usd)}',
                            color: _successGreen,
                          ),
                        ],
                        const SizedBox(height: 10),
                        _costRow(
                          'ថ្លៃសេវាដឹកជញ្ជូន',
                          'ឥតគិតថ្លៃ',
                          color: _successGreen,
                        ),
                        const Divider(height: 24, color: _borderColor),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'ទឹកប្រាក់សរុប',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 15,
                                    color: _textDark,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '≈ ${Money(amount: cartState.totalPrice).format(targetCurrency: Currency.khr)}',
                                  style: const TextStyle(
                                    color: _textMuted,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                            Text(
                              Money(amount: cartState.totalPrice)
                                  .format(targetCurrency: Currency.usd),
                              style: const TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.w800,
                                color: _coralOrange,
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
      bottomNavigationBar: cartState.isEmpty
          ? null
          : Container(
              decoration: BoxDecoration(
                color: Colors.white,
                border: const Border(top: BorderSide(color: _borderColor)),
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
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                  child: SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _coralOrange,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(30),
                        ),
                      ),
                      onPressed: () => context.push('/checkout'),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            'បន្តទៅកាន់ការទូទាត់ប្រាក់  •  ${Money(amount: cartState.totalPrice).format(targetCurrency: Currency.usd)}',
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 15,
                            ),
                          ),
                          const SizedBox(width: 8),
                          const Icon(Icons.arrow_forward_rounded, size: 19),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
    );
  }

  Widget _promoChip(String code) {
    return InkWell(
      onTap: () => _applyPromo(code),
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: const Color(0xFFFFF4ED),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: _coralOrange.withValues(alpha: 0.25)),
        ),
        child: Text(
          code,
          style: const TextStyle(
            color: _coralOrange,
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 88,
              height: 88,
              decoration: const BoxDecoration(
                color: Color(0xFFFFF4ED),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.shopping_bag_outlined,
                size: 42,
                color: _coralOrange,
              ),
            ),
            const SizedBox(height: 18),
            const Text(
              'កន្ត្រករបស់អ្នកទទេស្អាត',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: _textDark,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'សូមជ្រើសរើសមុខម្ហូបឆ្ងាញ់ៗដែលអ្នកចូលចិត្ត',
              textAlign: TextAlign.center,
              style: TextStyle(color: _textMuted, fontSize: 13.5),
            ),
            const SizedBox(height: 24),
            SizedBox(
              height: 50,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: _coralOrange,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(horizontal: 26),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(30),
                  ),
                ),
                onPressed: () => context.go('/catalog'),
                icon: const Icon(Icons.restaurant_menu_rounded, size: 19),
                label: const Text(
                  'មើលបញ្ជីមុខម្ហូប',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _costRow(String label, String value, {Color? color}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: const TextStyle(color: _textMuted, fontSize: 13.5),
        ),
        Text(
          value,
          style: TextStyle(
            fontWeight: FontWeight.w700,
            color: color ?? _textDark,
            fontSize: 13.5,
          ),
        ),
      ],
    );
  }
}
