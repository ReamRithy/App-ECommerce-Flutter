import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_app/shared/models/money.dart';
import 'package:flutter_app/shared/widgets/app_back_button.dart';
import 'package:flutter_app/features/cart/presentation/providers/cart_provider.dart';
import 'package:flutter_app/features/orders/domain/entities/order_entity.dart';
import 'package:flutter_app/features/checkout/domain/models/checkout_models.dart';
import 'package:flutter_app/features/checkout/presentation/providers/checkout_provider.dart';

class CheckoutScreen extends ConsumerWidget {
  const CheckoutScreen({super.key});

  static const Color _coralOrange = Color(0xFFF95620);
  static const Color _bgColor = Color(0xFFFBFBFC);
  static const Color _borderColor = Color(0xFFECEEF2);
  static const Color _softSurface = Color(0xFFF4F5F7);
  static const Color _textDark = Color(0xFF1A1D26);
  static const Color _textMuted = Color(0xFF8E95A2);

  void _showValidationError(BuildContext context, String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: const Color(0xFFDC2626),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cartState = ref.watch(cartProvider);
    final checkoutState = ref.watch(checkoutProvider);
    final checkoutNotifier = ref.read(checkoutProvider.notifier);

    final subtotal = cartState.subtotal;
    final discount = cartState.discountAmount;
    final shippingFee = checkoutState.shippingOption.fee;
    final rawTotal = subtotal - discount + shippingFee;
    final finalTotal = rawTotal > 0 ? rawTotal : 0.0;
    final totalMoney = Money(amount: finalTotal);
    final hasItems = cartState.itemList.isNotEmpty;
    final isPickup = checkoutState.shippingOption.id == 'pickup';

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
          'បញ្ជាក់ការកុម្ម៉ង់',
          style: TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: 18,
            color: _textDark,
          ),
        ),
      ),
      body: !hasItems
          ? const _CheckoutEmptyCartState()
          : SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 1. Delivery / Contact Card
                  _CheckoutSectionHeader(
                    text: isPickup ? 'ព័ត៌មានអ្នកទទួល' : 'អាសយដ្ឋានដឹកជញ្ជូន',
                  ),
                  const SizedBox(height: 10),
                  _CheckoutAddressCard(
                    address: checkoutState.address,
                    isPickup: isPickup,
                    onEdit: () => _showEditAddressSheet(
                      context,
                      ref,
                      checkoutState.address,
                    ),
                  ),
                  const SizedBox(height: 22),

                  // 2. Order Items Preview Card
                  _CheckoutSectionHeader(
                    text: 'មុខម្ហូបដែលបានជ្រើសរើស (${cartState.itemList.length})',
                  ),
                  const SizedBox(height: 10),
                  _CheckoutItemsPreviewCard(cartState: cartState),
                  const SizedBox(height: 22),

                  // 3. Delivery Options
                  const _CheckoutSectionHeader(text: 'ជម្រើសសេវាទទួលអាហារ'),
                  const SizedBox(height: 10),
                  _ShippingOptionTile(
                    icon: Icons.delivery_dining_rounded,
                    option: const ShippingOption(
                      id: 'standard',
                      title: 'ដឹកជញ្ជូនធម្មតា',
                      description: 'ដឹកជញ្ជូនជូនដល់ទីតាំង (30 - 45 នាទី)',
                      fee: 0.00,
                      estimatedTime: '30 - 45 នាទី',
                    ),
                    isSelected: checkoutState.shippingOption.id == 'standard',
                    onSelect: (opt) {
                      HapticFeedback.selectionClick();
                      checkoutNotifier.selectShippingOption(opt);
                    },
                  ),
                  const SizedBox(height: 10),
                  _ShippingOptionTile(
                    icon: Icons.flash_on_rounded,
                    option: const ShippingOption(
                      id: 'express',
                      title: 'ដឹកជញ្ជូនរហ័សទាន់ចិត្ត',
                      description: 'ដឹកជូនភ្លាមៗក្នុងរាជធានីភ្នំពេញ (15 - 25 នាទី)',
                      fee: 3.00,
                      estimatedTime: '15 - 25 នាទី',
                    ),
                    isSelected: checkoutState.shippingOption.id == 'express',
                    onSelect: (opt) {
                      HapticFeedback.selectionClick();
                      checkoutNotifier.selectShippingOption(opt);
                    },
                  ),
                  const SizedBox(height: 10),
                  _ShippingOptionTile(
                    icon: Icons.storefront_rounded,
                    option: const ShippingOption(
                      id: 'pickup',
                      title: 'មកទទួលផ្ទាល់នៅហាង',
                      description: 'ត្រៀមរួចរាល់ក្នុងរយៈពេល 15 នាទី (Central Kitchen)',
                      fee: 0.00,
                      estimatedTime: '15 នាទី',
                    ),
                    isSelected: isPickup,
                    onSelect: (opt) {
                      HapticFeedback.selectionClick();
                      checkoutNotifier.selectShippingOption(opt);
                    },
                  ),
                  const SizedBox(height: 22),

                  // 4. Payment Method (Bakong KHQR enforced by E-Restaurant backend)
                  const _CheckoutSectionHeader(text: 'វិធីសាស្រ្តទូទាត់ប្រាក់'),
                  const SizedBox(height: 10),
                  const _CheckoutPaymentMethodCard(),
                  const SizedBox(height: 22),

                  // 5. Cost Breakdown
                  const _CheckoutSectionHeader(text: 'សង្ខេបការចំណាយ'),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: _borderColor),
                    ),
                    child: Column(
                      children: [
                        _CheckoutSummaryRow(
                          label: 'តម្លៃមុខម្ហូបសរុប',
                          value: Money(amount: subtotal)
                              .format(targetCurrency: Currency.usd),
                        ),
                        if (discount > 0) ...[
                          const SizedBox(height: 10),
                          _CheckoutSummaryRow(
                            label: 'បញ្ចុះតម្លៃ (${cartState.promoCode})',
                            value:
                                '-${Money(amount: discount).format(targetCurrency: Currency.usd)}',
                            color: const Color(0xFF16A34A),
                          ),
                        ],
                        const SizedBox(height: 10),
                        _CheckoutSummaryRow(
                          label: 'ថ្លៃដឹកជញ្ជូន',
                          value: shippingFee == 0
                              ? 'ឥតគិតថ្លៃ'
                              : Money(amount: shippingFee)
                                  .format(targetCurrency: Currency.usd),
                          color: shippingFee == 0
                              ? const Color(0xFF16A34A)
                              : _textDark,
                        ),
                        const Divider(height: 24, color: _borderColor),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              'ទឹកប្រាក់សរុបត្រូវបង់',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 15,
                                color: _textDark,
                              ),
                            ),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  totalMoney.format(targetCurrency: Currency.usd),
                                  style: const TextStyle(
                                    fontSize: 19,
                                    fontWeight: FontWeight.w800,
                                    color: _coralOrange,
                                  ),
                                ),
                                Text(
                                  totalMoney.format(targetCurrency: Currency.khr),
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: _textMuted,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
      bottomNavigationBar: !hasItems
          ? null
          : _CheckoutStickyBottomBar(
              cartState: cartState,
              checkoutState: checkoutState,
              checkoutNotifier: checkoutNotifier,
              subtotal: subtotal,
              discount: discount,
              finalTotal: finalTotal,
              onValidationError: (msg) => _showValidationError(context, msg),
            ),
    );
  }

  void _showEditAddressSheet(
    BuildContext context,
    WidgetRef ref,
    ShippingAddress current,
  ) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => _EditAddressSheet(
        current: current,
        onSave: (updated) {
          ref.read(checkoutProvider.notifier).updateAddress(updated);
          Navigator.pop(ctx);
        },
      ),
    );
  }
}

class _CheckoutEmptyCartState extends StatelessWidget {
  const _CheckoutEmptyCartState();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 76,
              height: 76,
              decoration: const BoxDecoration(
                color: CheckoutScreen._softSurface,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.shopping_bag_outlined,
                size: 36,
                color: CheckoutScreen._coralOrange,
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'កន្ត្រកទំនិញទទេ',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: CheckoutScreen._textDark,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'សូមជ្រើសរើសមុខម្ហូបជាមុនសិន មុននឹងធ្វើការបញ្ជាទិញ។',
              textAlign: TextAlign.center,
              style: TextStyle(color: CheckoutScreen._textMuted, fontSize: 13),
            ),
            const SizedBox(height: 22),
            SizedBox(
              height: 48,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: CheckoutScreen._coralOrange,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(horizontal: 28),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(30),
                  ),
                ),
                onPressed: () => context.go('/catalog'),
                child: const Text(
                  'ទៅជ្រើសរើសមុខម្ហូប',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CheckoutAddressCard extends StatelessWidget {
  final ShippingAddress address;
  final bool isPickup;
  final VoidCallback onEdit;

  const _CheckoutAddressCard({
    required this.address,
    required this.isPickup,
    required this.onEdit,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: CheckoutScreen._borderColor),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.025),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: const BoxDecoration(
              color: Color(0xFFFFF4ED),
              shape: BoxShape.circle,
            ),
            child: Icon(
              isPickup ? Icons.person_pin_circle_rounded : Icons.location_on_rounded,
              color: CheckoutScreen._coralOrange,
              size: 22,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${address.name}  •  ${address.phone}',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 14.5,
                    color: CheckoutScreen._textDark,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  isPickup
                      ? 'មកទទួលនៅហាង Phum Yeung Restaurant'
                      : '${address.street}, ${address.city}',
                  style: const TextStyle(
                    color: CheckoutScreen._textMuted,
                    fontSize: 12.5,
                    height: 1.35,
                  ),
                ),
                if (address.note != null && address.note!.trim().isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    'ចំណាំ៖ ${address.note}',
                    style: const TextStyle(
                      color: CheckoutScreen._coralOrange,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ],
            ),
          ),
          TextButton(
            onPressed: onEdit,
            style: TextButton.styleFrom(
              foregroundColor: CheckoutScreen._coralOrange,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: const Text(
              'កែប្រែ',
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }
}

class _CheckoutItemsPreviewCard extends StatelessWidget {
  final CartState cartState;

  const _CheckoutItemsPreviewCard({required this.cartState});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: CheckoutScreen._borderColor),
      ),
      child: ListView.separated(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: cartState.itemList.length,
        separatorBuilder: (_, _) =>
            const Divider(height: 18, color: CheckoutScreen._borderColor),
        itemBuilder: (context, index) {
          final item = cartState.itemList[index];
          return Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: item.product.primaryImage.isNotEmpty
                    ? CachedNetworkImage(
                        imageUrl: item.product.primaryImage,
                        width: 52,
                        height: 52,
                        fit: BoxFit.cover,
                        memCacheWidth: 140,
                        memCacheHeight: 140,
                        fadeInDuration: const Duration(milliseconds: 90),
                        placeholder: (_, _) => Container(
                          width: 52,
                          height: 52,
                          color: CheckoutScreen._softSurface,
                        ),
                        errorWidget: (_, _, _) => Container(
                          width: 52,
                          height: 52,
                          color: CheckoutScreen._softSurface,
                          child: const Icon(
                            Icons.restaurant,
                            color: CheckoutScreen._textMuted,
                          ),
                        ),
                      )
                    : Container(
                        width: 52,
                        height: 52,
                        color: CheckoutScreen._softSurface,
                        child: const Icon(
                          Icons.fastfood_rounded,
                          color: CheckoutScreen._coralOrange,
                        ),
                      ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.product.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13.5,
                        color: CheckoutScreen._textDark,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '\$${item.product.price.toStringAsFixed(2)}  x  ${item.quantity}',
                      style: const TextStyle(
                        color: CheckoutScreen._textMuted,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                '\$${item.subtotal.toStringAsFixed(2)}',
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 14,
                  color: CheckoutScreen._textDark,
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _CheckoutPaymentMethodCard extends StatelessWidget {
  const _CheckoutPaymentMethodCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF8F5),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: CheckoutScreen._coralOrange, width: 1.5),
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: const Color(0xFFE1192A).withValues(alpha: 0.1),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.qr_code_2_rounded,
              color: Color(0xFFE1192A),
              size: 24,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Text(
                      'Bakong KHQR',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                        color: CheckoutScreen._textDark,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFEF2F2),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Text(
                        'ផ្លូវការ NBC',
                        style: TextStyle(
                          color: Color(0xFFE1192A),
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                const Text(
                  'ស្កេនទូទាត់ភ្លាមៗជាមួយ ABA, ACLEDA, Wing, Chip Mong និង Bakong',
                  style: TextStyle(
                      color: CheckoutScreen._textMuted, fontSize: 11.5),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Container(
            width: 22,
            height: 22,
            decoration: const BoxDecoration(
              color: CheckoutScreen._coralOrange,
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.check_rounded, size: 14, color: Colors.white),
          ),
        ],
      ),
    );
  }
}

class _CheckoutStickyBottomBar extends StatelessWidget {
  final CartState cartState;
  final CheckoutState checkoutState;
  final CheckoutNotifier checkoutNotifier;
  final double subtotal;
  final double discount;
  final double finalTotal;
  final ValueChanged<String> onValidationError;

  const _CheckoutStickyBottomBar({
    required this.cartState,
    required this.checkoutState,
    required this.checkoutNotifier,
    required this.subtotal,
    required this.discount,
    required this.finalTotal,
    required this.onValidationError,
  });

  @override
  Widget build(BuildContext context) {
    final formattedTotal = finalTotal.toStringAsFixed(2);

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        border: const Border(top: BorderSide(color: CheckoutScreen._borderColor)),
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
                backgroundColor: CheckoutScreen._coralOrange,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(30),
                ),
              ),
              onPressed: checkoutState.isSubmitting
                  ? null
                  : () {
                      final addr = checkoutState.address;
                      final phoneDigits = addr.phone.replaceAll(RegExp(r'\D'), '');
                      final isPickup = checkoutState.shippingOption.id == 'pickup';

                      if (addr.name.trim().length < 2) {
                        onValidationError('សូមបញ្ចូលឈ្មោះអ្នកទទួលយ៉ាងតិច ២ តួអក្សរ');
                        return;
                      }
                      if (phoneDigits.length < 8) {
                        onValidationError('សូមបញ្ចូលលេខទូរស័ព្ទត្រឹមត្រូវ (យ៉ាងតិច ៨ ខ្ទង់)');
                        return;
                      }
                      if (!isPickup && addr.street.trim().length < 3) {
                        onValidationError('សូមបញ្ចូលអាសយដ្ឋានដឹកជញ្ជូនឱ្យបានត្រឹមត្រូវ');
                        return;
                      }

                      final orderItems = cartState.itemList
                          .map((item) => OrderItemEntity(
                                productId: item.product.id,
                                name: item.product.name,
                                price: item.product.price,
                                image: item.product.primaryImage,
                                quantity: item.quantity,
                                subtotal: item.subtotal,
                              ))
                          .toList();

                      final draftOrder = checkoutNotifier.prepareKhqrDraftOrder(
                        items: orderItems,
                        subtotal: subtotal,
                        discount: discount,
                        promoCode: cartState.promoCode,
                      );

                      context.push('/khqr-payment', extra: draftOrder);
                    },
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.qr_code_2_rounded, size: 20),
                  const SizedBox(width: 8),
                  Text(
                    'បន្តទៅទូទាត់ Bakong KHQR  •  \$$formattedTotal',
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CheckoutSectionHeader extends StatelessWidget {
  final String text;

  const _CheckoutSectionHeader({required this.text});

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(
        fontSize: 15.5,
        fontWeight: FontWeight.w700,
        color: CheckoutScreen._textDark,
      ),
    );
  }
}

class _CheckoutSummaryRow extends StatelessWidget {
  final String label;
  final String value;
  final Color? color;

  const _CheckoutSummaryRow({
    required this.label,
    required this.value,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: const TextStyle(
              color: CheckoutScreen._textMuted, fontSize: 13),
        ),
        Text(
          value,
          style: TextStyle(
            fontWeight: FontWeight.w600,
            color: color ?? CheckoutScreen._textDark,
            fontSize: 13.5,
          ),
        ),
      ],
    );
  }
}

class _ShippingOptionTile extends StatelessWidget {
  final IconData icon;
  final ShippingOption option;
  final bool isSelected;
  final ValueChanged<ShippingOption> onSelect;

  const _ShippingOptionTile({
    required this.icon,
    required this.option,
    required this.isSelected,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () => onSelect(option),
      borderRadius: BorderRadius.circular(18),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFFFFF8F5) : Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: isSelected
                ? CheckoutScreen._coralOrange
                : CheckoutScreen._borderColor,
            width: isSelected ? 1.5 : 1.0,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: isSelected
                    ? CheckoutScreen._coralOrange.withValues(alpha: 0.12)
                    : CheckoutScreen._softSurface,
                shape: BoxShape.circle,
              ),
              child: Icon(
                icon,
                color: isSelected
                    ? CheckoutScreen._coralOrange
                    : CheckoutScreen._textMuted,
                size: 20,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    option.title,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 13.5,
                      color: CheckoutScreen._textDark,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    option.description,
                    style: const TextStyle(
                        color: CheckoutScreen._textMuted, fontSize: 11.5),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text(
              option.fee == 0 ? 'ឥតគិតថ្លៃ' : '\$${option.fee.toStringAsFixed(2)}',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 13,
                color: option.fee == 0
                    ? const Color(0xFF16A34A)
                    : CheckoutScreen._coralOrange,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EditAddressSheet extends StatefulWidget {
  final ShippingAddress current;
  final ValueChanged<ShippingAddress> onSave;

  const _EditAddressSheet({
    required this.current,
    required this.onSave,
  });

  @override
  State<_EditAddressSheet> createState() => _EditAddressSheetState();
}

class _EditAddressSheetState extends State<_EditAddressSheet> {
  static const Color _coralOrange = Color(0xFFF95620);
  static const Color _borderColor = Color(0xFFECEEF2);
  static const Color _softSurface = Color(0xFFF4F5F7);
  static const Color _textDark = Color(0xFF1A1D26);
  static const Color _textMuted = Color(0xFF8E95A2);

  static const List<String> _cities = [
    'Phnom Penh',
    'ភ្នំពេញ',
    'Siem Reap',
    'Sihanoukville',
    'Battambang',
    'Kampot',
  ];

  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameCtrl;
  late final TextEditingController _phoneCtrl;
  late final TextEditingController _streetCtrl;
  late final TextEditingController _noteCtrl;
  late String _selectedCity;
  late List<String> _cityOptions;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.current.name);
    _phoneCtrl = TextEditingController(text: widget.current.phone);
    _streetCtrl = TextEditingController(text: widget.current.street);
    _noteCtrl = TextEditingController(text: widget.current.note ?? '');
    final initialCity = widget.current.city.trim().isNotEmpty
        ? widget.current.city.trim()
        : _cities.first;
    _selectedCity = initialCity;
    _cityOptions = _cities.contains(initialCity)
        ? _cities
        : [initialCity, ..._cities];
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _streetCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  InputDecoration _fieldDecoration(String label, IconData icon) {
    return InputDecoration(
      labelText: label,
      prefixIcon: Icon(icon, size: 20, color: _textMuted),
      filled: true,
      fillColor: _softSurface,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: _borderColor),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: _coralOrange),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Colors.redAccent),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Colors.redAccent, width: 1.4),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        16,
        20,
        MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: _borderColor,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'កែប្រែអាសយដ្ឋានដឹកជញ្ជូន',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: _textDark,
                ),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _nameCtrl,
                decoration: _fieldDecoration('ឈ្មោះអ្នកទទួល', Icons.person_outline),
                validator: (value) {
                  if (value == null || value.trim().length < 2) {
                    return 'សូមបញ្ចូលឈ្មោះអ្នកទទួលយ៉ាងតិច ២ តួអក្សរ';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _phoneCtrl,
                keyboardType: TextInputType.phone,
                decoration: _fieldDecoration('លេខទូរស័ព្ទ', Icons.phone_outlined),
                validator: (value) {
                  final digits = (value ?? '').replaceAll(RegExp(r'\D'), '');
                  if (digits.length < 8) {
                    return 'សូមបញ្ចូលលេខទូរស័ព្ទត្រឹមត្រូវ (យ៉ាងតិច ៨ ខ្ទង់)';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: _selectedCity,
                decoration: _fieldDecoration('រាជធានី / ខេត្ត', Icons.location_city_outlined),
                items: _cityOptions
                    .map(
                      (c) => DropdownMenuItem<String>(
                        value: c,
                        child: Text(c, style: const TextStyle(fontSize: 14)),
                      ),
                    )
                    .toList(),
                onChanged: (val) {
                  if (val != null) setState(() => _selectedCity = val);
                },
                validator: (val) =>
                    (val == null || val.trim().isEmpty) ? 'សូមជ្រើសរើសរាជធានី ឬខេត្ត' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _streetCtrl,
                decoration: _fieldDecoration('ផ្ទះលេខ / ផ្លូវ / សង្កាត់', Icons.home_outlined),
                validator: (value) {
                  if (value == null || value.trim().length < 3) {
                    return 'សូមបញ្ចូលអាសយដ្ឋានលម្អិតយ៉ាងតិច ៣ តួអក្សរ';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _noteCtrl,
                decoration: _fieldDecoration(
                  'ចំណាំបន្ថែមសម្រាប់អ្នកដឹកជញ្ជូន (ស្រេចចិត្ត)',
                  Icons.note_alt_outlined,
                ),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _coralOrange,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(30),
                    ),
                  ),
                  onPressed: () {
                    if (!(_formKey.currentState?.validate() ?? false)) return;
                    widget.onSave(
                      ShippingAddress(
                        name: _nameCtrl.text.trim(),
                        phone: _phoneCtrl.text.trim(),
                        city: _selectedCity,
                        street: _streetCtrl.text.trim(),
                        note: _noteCtrl.text.trim().isEmpty
                            ? null
                            : _noteCtrl.text.trim(),
                      ),
                    );
                  },
                  child: const Text(
                    'រក្សាទុកអាសយដ្ឋាន',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
