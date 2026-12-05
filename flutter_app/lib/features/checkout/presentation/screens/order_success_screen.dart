import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_app/shared/models/money.dart';
import 'package:flutter_app/features/orders/presentation/providers/orders_provider.dart';

class OrderSuccessScreen extends ConsumerWidget {
  final String orderId;

  const OrderSuccessScreen({super.key, required this.orderId});

  static const Color _coralOrange = Color(0xFFF95620);
  static const Color _bgColor = Color(0xFFFBFBFC);
  static const Color _borderColor = Color(0xFFECEEF2);
  static const Color _textDark = Color(0xFF1A1D26);
  static const Color _textMuted = Color(0xFF8E95A2);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final order = ref.watch(orderDetailProvider(orderId));

    return Scaffold(
      backgroundColor: _bgColor,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Spacer(),

              Container(
                width: 96,
                height: 96,
                decoration: const BoxDecoration(
                  color: Color(0xFFECFDF3),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.check_circle_rounded,
                  size: 64,
                  color: Color(0xFF16A34A),
                ),
              ),

              const SizedBox(height: 24),

              const Text(
                'ការបញ្ជាទិញបានជោគជ័យ!',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: _textDark,
                ),
              ),

              const SizedBox(height: 8),

              const Text(
                'សូមអរគុណសម្រាប់ការគាំទ្រ។ យើងខ្ញុំកំពុងរៀបចំមុខម្ហូបដើម្បីដឹកជញ្ជូនជូនអ្នក។',
                textAlign: TextAlign.center,
                style: TextStyle(color: _textMuted, fontSize: 13.5, height: 1.5),
              ),

              const SizedBox(height: 28),

              if (order != null)
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: _borderColor),
                  ),
                  child: Column(
                    children: [
                      _rowInfo('លេខបញ្ជាទិញ', '#${order.id}'),
                      const Divider(height: 22, color: _borderColor),
                      _rowInfo('វិធីទូទាត់ប្រាក់', order.paymentMethodDisplay),
                      const Divider(height: 22, color: _borderColor),
                      _rowInfo(
                        'ចំនួនទឹកប្រាក់សរុប',
                        Money(amount: order.totalAmount)
                            .format(targetCurrency: Currency.usd),
                        isHighlight: true,
                      ),
                      const Divider(height: 22, color: _borderColor),
                      _rowInfo(
                        'ស្ថានភាពទូទាត់',
                        order.paymentStatus.name.toUpperCase(),
                      ),
                    ],
                  ),
                ),

              const Spacer(),

              SizedBox(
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
                  onPressed: () => context.push('/order-detail/$orderId'),
                  child: const Text(
                    'តាមដានការកុម្ម៉ង់',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15.5),
                  ),
                ),
              ),

              const SizedBox(height: 12),

              SizedBox(
                width: double.infinity,
                height: 50,
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: _textDark,
                    side: const BorderSide(color: _borderColor, width: 1.5),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(30),
                    ),
                  ),
                  onPressed: () => context.go('/'),
                  child: const Text(
                    'ត្រឡប់ទៅទំព័រដើម',
                    style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14.5),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _rowInfo(String label, String value, {bool isHighlight = false}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: const TextStyle(color: _textMuted, fontSize: 13)),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: TextStyle(
              fontWeight: isHighlight ? FontWeight.w800 : FontWeight.w600,
              color: isHighlight ? _coralOrange : _textDark,
              fontSize: isHighlight ? 16 : 13,
            ),
          ),
        ),
      ],
    );
  }
}
