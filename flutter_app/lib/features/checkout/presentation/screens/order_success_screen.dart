import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_app/shared/models/money.dart';
import 'package:flutter_app/features/orders/domain/entities/order_entity.dart';
import 'package:flutter_app/features/orders/presentation/providers/orders_provider.dart';

class OrderSuccessScreen extends ConsumerWidget {
  final String orderId;

  const OrderSuccessScreen({super.key, required this.orderId});

  static const Color _coralOrange = Color(0xFFF95620);
  static const Color _successGreen = Color(0xFF16A34A);
  static const Color _bgColor = Color(0xFFFBFBFC);
  static const Color _borderColor = Color(0xFFECEEF2);
  static const Color _softSurface = Color(0xFFF4F5F7);
  static const Color _textDark = Color(0xFF1A1D26);
  static const Color _textMuted = Color(0xFF8E95A2);

  String _formatDateTime(DateTime dt) {
    final local = dt.toLocal();
    final y = local.year;
    final m = local.month.toString().padLeft(2, '0');
    final d = local.day.toString().padLeft(2, '0');
    final hh = local.hour.toString().padLeft(2, '0');
    final mm = local.minute.toString().padLeft(2, '0');
    return '$d/$m/$y • $hh:$mm';
  }

  Future<void> _copyOrderId(BuildContext context, String id) async {
    HapticFeedback.selectionClick();
    await Clipboard.setData(ClipboardData(text: id));
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('បានចម្លងលេខកូដវិក្កយបត្រ #$id'),
        backgroundColor: _textDark,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final order = ref.watch(orderDetailProvider(orderId));
    if (order == null ||
        !order.serverConfirmed ||
        order.paymentStatus != PaymentStatus.paid ||
        order.status == OrderStatus.cancelled) {
      return Scaffold(
        appBar: AppBar(title: const Text('ការបញ្ជាក់ការបញ្ជាទិញ')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'មិនទាន់មានការបញ្ជាក់ការបង់ប្រាក់ពីប្រព័ន្ធទេ។ សូមពិនិត្យស្ថានភាពម្ដងទៀត។',
                  textAlign: TextAlign.center,
                ),
                TextButton(
                  onPressed: () => context.go('/orders'),
                  child: const Text('មើលការបញ្ជាទិញ'),
                ),
              ],
            ),
          ),
        ),
      );
    }
    final disableAnimations = MediaQuery.disableAnimationsOf(context);

    return Scaffold(
      backgroundColor: _bgColor,
      body: SafeArea(
        bottom: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 28, 20, 28),
          child: Column(
            children: [
              // Animated Modern Celebratory Emblem
              TweenAnimationBuilder<double>(
                tween: Tween(begin: disableAnimations ? 1.0 : 0.72, end: 1.0),
                duration: disableAnimations
                    ? Duration.zero
                    : const Duration(milliseconds: 520),
                curve: Curves.elasticOut,
                builder: (context, scale, child) {
                  return Transform.scale(scale: scale, child: child);
                },
                child: Container(
                  width: 104,
                  height: 104,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: _successGreen.withValues(alpha: 0.08),
                  ),
                  padding: const EdgeInsets.all(12),
                  child: Container(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: _successGreen.withValues(alpha: 0.14),
                    ),
                    padding: const EdgeInsets.all(10),
                    child: Container(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: const LinearGradient(
                          colors: [Color(0xFF22C55E), Color(0xFF16A34A)],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: _successGreen.withValues(alpha: 0.28),
                            blurRadius: 16,
                            offset: const Offset(0, 6),
                          ),
                        ],
                      ),
                      child: const Icon(
                        Icons.check_rounded,
                        size: 36,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 18),

              const Text(
                'ការបញ្ជាទិញបានជោគជ័យ!',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 23,
                  fontWeight: FontWeight.w800,
                  color: _textDark,
                  letterSpacing: -0.2,
                ),
              ),

              const SizedBox(height: 6),

              const Text(
                'សូមអរគុណសម្រាប់ការគាំទ្រ។ ផ្ទះបាយកំពុងរៀបចំអាហារដ៏ឈ្ងុយឆ្ងាញ់ជូនអ្នក។',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: _textMuted,
                  fontSize: 13.5,
                  height: 1.5,
                ),
              ),

              const SizedBox(height: 14),

              // ETA pill
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF4ED),
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(
                    color: _coralOrange.withValues(alpha: 0.2),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.soup_kitchen_rounded,
                      size: 16,
                      color: _coralOrange,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      order.deliveryType == 'pickup'
                          ? 'រៀបចំរួចរាល់ក្នុង ~១៥ នាទី (មកទទួលនៅហាង)'
                          : 'ប៉ាន់ស្មានដឹកជញ្ជូន ~២០–៣៥ នាទី',
                      style: const TextStyle(
                        color: _coralOrange,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 24),

              // Digital E-Receipt Ticket Card
              _DigitalReceiptCard(
                orderId: orderId,
                order: order,
                formattedDateTime: _formatDateTime(order.createdAt),
                onCopyOrderId: (id) => _copyOrderId(context, id),
              ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: _SuccessBottomActions(orderId: orderId),
    );
  }
}

class _DigitalReceiptCard extends StatelessWidget {
  final String orderId;
  final OrderEntity? order;
  final String? formattedDateTime;
  final ValueChanged<String> onCopyOrderId;

  const _DigitalReceiptCard({
    required this.orderId,
    required this.order,
    required this.formattedDateTime,
    required this.onCopyOrderId,
  });

  @override
  Widget build(BuildContext context) {
    final displayId = order?.id ?? orderId;
    final totalAmount = order?.totalAmount ?? 0.0;
    final money = Money(amount: totalAmount);
    final isPaid = order == null || order!.paymentStatus == PaymentStatus.paid;
    final itemCount = order?.items.length ?? 0;
    final totalQty = order?.items.fold<int>(0, (s, i) => s + i.quantity) ?? 0;

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: OrderSuccessScreen._borderColor),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.045),
            blurRadius: 24,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Image.asset(
                    'assets/images/phum_yeung_logo.jpg',
                    width: 38,
                    height: 38,
                    cacheWidth: 114,
                    cacheHeight: 114,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => Container(
                      width: 38,
                      height: 38,
                      color: const Color(0xFFFFF4ED),
                      child: const Icon(
                        Icons.restaurant,
                        color: OrderSuccessScreen._coralOrange,
                        size: 20,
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
                          fontSize: 14,
                          color: OrderSuccessScreen._textDark,
                        ),
                      ),
                      SizedBox(height: 1),
                      Text(
                        'វិក្កយបត្រអេឡិចត្រូនិក',
                        style: TextStyle(
                          color: OrderSuccessScreen._textMuted,
                          fontSize: 11.5,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: isPaid
                        ? const Color(0xFFECFDF3)
                        : const Color(0xFFFFF4ED),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        isPaid
                            ? Icons.verified_rounded
                            : Icons.schedule_rounded,
                        size: 14,
                        color: isPaid
                            ? OrderSuccessScreen._successGreen
                            : OrderSuccessScreen._coralOrange,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        isPaid ? 'បានទូទាត់រួច' : 'រង់ចាំបង់ប្រាក់',
                        style: TextStyle(
                          color: isPaid
                              ? OrderSuccessScreen._successGreen
                              : OrderSuccessScreen._coralOrange,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (order != null) ...[
            Container(
              width: double.infinity,
              margin: const EdgeInsets.symmetric(horizontal: 18),
              padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
              decoration: BoxDecoration(
                color: OrderSuccessScreen._softSurface,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                children: [
                  const Text(
                    'ចំនួនទឹកប្រាក់សរុប',
                    style: TextStyle(
                      fontSize: 12,
                      color: OrderSuccessScreen._textMuted,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    money.format(targetCurrency: Currency.usd),
                    style: const TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.w800,
                      color: OrderSuccessScreen._coralOrange,
                      height: 1.15,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '≈ ${money.format(targetCurrency: Currency.khr)}',
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: OrderSuccessScreen._textMuted,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
          ],
          const _TicketTearDivider(),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 18),
            child: Column(
              children: [
                _ReceiptRow(
                  label: 'លេខកូដវិក្កយបត្រ',
                  trailing: InkWell(
                    onTap: () => onCopyOrderId(displayId),
                    borderRadius: BorderRadius.circular(8),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '#$displayId',
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 13.5,
                            color: OrderSuccessScreen._textDark,
                          ),
                        ),
                        const SizedBox(width: 6),
                        const Icon(
                          Icons.copy_rounded,
                          size: 14,
                          color: OrderSuccessScreen._textMuted,
                        ),
                      ],
                    ),
                  ),
                ),
                if (order != null) ...[
                  const SizedBox(height: 12),
                  _ReceiptRow(label: 'កាលបរិច្ឆេទ', value: formattedDateTime),
                  const SizedBox(height: 12),
                  _ReceiptRow(
                    label: 'វិធីទូទាត់ប្រាក់',
                    value: order!.paymentMethodDisplay,
                  ),
                  const SizedBox(height: 12),
                  _ReceiptRow(
                    label: 'ការទទួលអាហារ',
                    value: order!.deliveryType == 'pickup'
                        ? 'មកទទួលផ្ទាល់នៅហាង'
                        : 'ដឹកជញ្ជូនដល់ទីតាំង',
                  ),
                  if (itemCount > 0) ...[
                    const SizedBox(height: 12),
                    _ReceiptRow(
                      label: 'មុខម្ហូបសរុប',
                      value: '$itemCount មុខ ($totalQty ចាន)',
                    ),
                  ],
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TicketTearDivider extends StatelessWidget {
  const _TicketTearDivider();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 20,
      child: Row(
        children: [
          Container(
            width: 10,
            height: 20,
            decoration: const BoxDecoration(
              color: OrderSuccessScreen._bgColor,
              borderRadius: BorderRadius.horizontal(right: Radius.circular(10)),
            ),
          ),
          const Expanded(
            child: RepaintBoundary(
              child: SizedBox(
                height: 2,
                child: CustomPaint(
                  painter: _ReceiptDashedLinePainter(
                    OrderSuccessScreen._borderColor,
                  ),
                ),
              ),
            ),
          ),
          Container(
            width: 10,
            height: 20,
            decoration: const BoxDecoration(
              color: OrderSuccessScreen._bgColor,
              borderRadius: BorderRadius.horizontal(left: Radius.circular(10)),
            ),
          ),
        ],
      ),
    );
  }
}

class _ReceiptDashedLinePainter extends CustomPainter {
  final Color color;

  const _ReceiptDashedLinePainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.2
      ..style = PaintingStyle.stroke;

    const dashW = 6.0;
    const spaceW = 5.0;
    final y = size.height / 2;
    double x = 0;

    while (x < size.width) {
      final endX = math.min(x + dashW, size.width);
      canvas.drawLine(Offset(x, y), Offset(endX, y), paint);
      x += dashW + spaceW;
    }
  }

  @override
  bool shouldRepaint(covariant _ReceiptDashedLinePainter oldDelegate) =>
      oldDelegate.color != color;
}

class _ReceiptRow extends StatelessWidget {
  final String label;
  final String? value;
  final Widget? trailing;

  const _ReceiptRow({required this.label, this.value, this.trailing});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            color: OrderSuccessScreen._textMuted,
            fontSize: 13,
          ),
        ),
        const SizedBox(width: 12),
        if (trailing != null)
          trailing!
        else
          Flexible(
            child: Text(
              value ?? '',
              textAlign: TextAlign.end,
              style: const TextStyle(
                fontWeight: FontWeight.w600,
                color: OrderSuccessScreen._textDark,
                fontSize: 13,
              ),
            ),
          ),
      ],
    );
  }
}

class _SuccessBottomActions extends StatelessWidget {
  final String orderId;

  const _SuccessBottomActions({required this.orderId});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        border: const Border(
          top: BorderSide(color: OrderSuccessScreen._borderColor),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 14,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: OrderSuccessScreen._coralOrange,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(30),
                    ),
                  ),
                  onPressed: () => context.push('/order-detail/$orderId'),
                  icon: const Icon(Icons.local_shipping_outlined, size: 20),
                  label: const Text(
                    'តាមដានការកុម្ម៉ង់',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 15.5,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: TextButton(
                  style: TextButton.styleFrom(
                    foregroundColor: OrderSuccessScreen._textDark,
                    backgroundColor: OrderSuccessScreen._softSurface,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(30),
                    ),
                  ),
                  onPressed: () => context.go('/'),
                  child: const Text(
                    'ត្រឡប់ទៅទំព័រដើម',
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 14.5,
                    ),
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
