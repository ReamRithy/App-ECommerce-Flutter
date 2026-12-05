import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_app/shared/models/money.dart';
import 'package:flutter_app/shared/widgets/app_back_button.dart';
import 'package:flutter_app/features/orders/domain/entities/order_entity.dart';
import 'package:flutter_app/features/orders/presentation/providers/orders_provider.dart';

class OrderDetailScreen extends ConsumerStatefulWidget {
  final String orderId;

  const OrderDetailScreen({super.key, required this.orderId});

  @override
  ConsumerState<OrderDetailScreen> createState() => _OrderDetailScreenState();
}

class _OrderDetailScreenState extends ConsumerState<OrderDetailScreen> {
  static const Color _coralOrange = Color(0xFFF95620);
  static const Color _bgColor = Color(0xFFFBFBFC);
  static const Color _borderColor = Color(0xFFECEEF2);
  static const Color _softSurface = Color(0xFFF4F5F7);
  static const Color _textDark = Color(0xFF1A1D26);
  static const Color _textMuted = Color(0xFF8E95A2);

  bool _isRefreshing = false;

  Future<void> _refreshLiveStatus({bool showFeedback = true}) async {
    if (_isRefreshing) return;
    setState(() => _isRefreshing = true);
    final updated = await ref
        .read(ordersProvider.notifier)
        .refreshOrderById(widget.orderId);
    if (!mounted) return;
    setState(() => _isRefreshing = false);

    if (showFeedback && updated != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('ស្ថានភាពបច្ចុប្បន្ន៖ ${updated.statusDisplay}'),
          backgroundColor: _textDark,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  Future<void> _copyOrderId(String id) async {
    await Clipboard.setData(ClipboardData(text: id));
    if (!mounted) return;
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

  String _formatDateTime(DateTime dt) {
    final local = dt.toLocal();
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    final month = months[local.month - 1];
    final day = local.day.toString().padLeft(2, '0');
    final hour12 = local.hour == 0
        ? 12
        : (local.hour > 12 ? local.hour - 12 : local.hour);
    final minute = local.minute.toString().padLeft(2, '0');
    final period = local.hour >= 12 ? 'PM' : 'AM';
    return '$month $day, ${local.year} | ${hour12.toString().padLeft(2, '0')}:$minute $period';
  }

  @override
  Widget build(BuildContext context) {
    final order = ref.watch(orderDetailProvider(widget.orderId));

    if (order == null) {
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
            'តាមដានការកុម្ម៉ង់',
            style: TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 18,
              color: _textDark,
            ),
          ),
        ),
        body: const Center(
          child: Text(
            'រកមិនឃើញការកុម្ម៉ង់នេះទេ',
            style: TextStyle(fontSize: 15, color: _textMuted),
          ),
        ),
      );
    }

    final money = Money(amount: order.totalAmount);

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
          'តាមដានការកុម្ម៉ង់',
          style: TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: 18,
            color: _textDark,
          ),
        ),
      ),
      body: RefreshIndicator(
        color: _coralOrange,
        onRefresh: () => _refreshLiveStatus(showFeedback: false),
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 1. Top Ordered Item Card
              _buildOrderedSummaryCard(order, money),
              const SizedBox(height: 22),

              // 2. Order Details Section
              const Text(
                'ព័ត៌មានការកុម្ម៉ង់',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: _textDark,
                ),
              ),
              const SizedBox(height: 10),
              _buildOrderIdCard(order),
              const SizedBox(height: 22),

              // 3. Order Status Section
              const Text(
                'ស្ថានភាពការកុម្ម៉ង់',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: _textDark,
                ),
              ),
              const SizedBox(height: 10),
              _buildOrderStatusTimeline(order),
              const SizedBox(height: 22),

              // 4. Additional Details (Address, Full Item Breakdown, Payment)
              const Text(
                'អាសយដ្ឋាន និងការទូទាត់',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: _textDark,
                ),
              ),
              const SizedBox(height: 10),
              _buildShippingAndPaymentCard(order, money),
            ],
          ),
        ),
      ),
      bottomNavigationBar: _buildBottomBar(context, order),
    );
  }

  Widget _buildOrderedSummaryCard(OrderEntity order, Money money) {
    final primaryItem = order.items.isNotEmpty ? order.items.first : null;
    final totalQty = order.items.fold<int>(0, (sum, i) => sum + i.quantity);
    final deliveryLabel =
        order.deliveryType == 'pickup' ? 'មកទទួលនៅហាង' : 'ដឹកជញ្ជូនដល់ទីកន្លែង';

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _borderColor),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Left square rounded photo
          Stack(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: primaryItem?.image != null && primaryItem!.image!.isNotEmpty
                    ? CachedNetworkImage(
                        imageUrl: primaryItem.image!,
                        width: 92,
                        height: 92,
                        fit: BoxFit.cover,
                        memCacheWidth: 240,
                        fadeInDuration: const Duration(milliseconds: 90),
                        placeholder: (context, url) => Container(
                          width: 92,
                          height: 92,
                          color: _softSurface,
                          child: const Icon(Icons.restaurant, color: _textMuted),
                        ),
                        errorWidget: (context, url, error) => Container(
                          width: 92,
                          height: 92,
                          color: _softSurface,
                          child: const Icon(Icons.restaurant, color: _textMuted),
                        ),
                      )
                    : Container(
                        width: 92,
                        height: 92,
                        color: _softSurface,
                        child: const Icon(
                          Icons.fastfood_rounded,
                          size: 32,
                          color: _coralOrange,
                        ),
                      ),
              ),
              if (order.items.length > 1)
                Positioned(
                  right: 6,
                  bottom: 6,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.72),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      '+${order.items.length - 1}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(width: 14),

          // Right details
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  primaryItem?.name ?? 'ការកុម្ម៉ង់ម្ហូប #${order.id}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w700,
                    color: _textDark,
                    height: 1.25,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  '$deliveryLabel  •  ចំនួន : $totalQty',
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: _textMuted,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 7),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Text(
                      money.format(targetCurrency: Currency.usd),
                      style: const TextStyle(
                        fontSize: 16.5,
                        fontWeight: FontWeight.w800,
                        color: _textDark,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      '(${money.format(targetCurrency: Currency.khr)})',
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: _textMuted,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                const Text(
                  'មុខម្ហូប និងព័ត៌មាន',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: _textDark,
                  ),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final item in order.items.take(3))
                      _buildTagPill('${item.name} x${item.quantity}'),
                    if (order.items.length > 3)
                      _buildTagPill('+${order.items.length - 3} មុខទៀត'),
                    _buildTagPill(
                      order.paymentMethod == PaymentMethod.khqr
                          ? 'Bakong KHQR'
                          : (order.paymentMethod == PaymentMethod.cod
                              ? 'ទូទាត់ពេលទទួល'
                              : 'កាតធនាគារ'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTagPill(String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: _softSurface,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w500,
          color: Color(0xFF4B5563),
        ),
      ),
    );
  }

  Widget _buildOrderIdCard(OrderEntity order) {
    return Container(
      padding: const EdgeInsets.all(14),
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
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: const BoxDecoration(
              color: _softSurface,
              shape: BoxShape.circle,
            ),
            child: Stack(
              alignment: Alignment.center,
              children: [
                const Icon(
                  Icons.assignment_outlined,
                  color: _textDark,
                  size: 22,
                ),
                Positioned(
                  top: 10,
                  right: 11,
                  child: Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: _coralOrange,
                      shape: BoxShape.circle,
                      border: Border.all(color: _softSurface, width: 1.5),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'លេខកូដវិក្កយបត្រ',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: _textDark,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  '#${order.id}',
                  style: const TextStyle(
                    fontSize: 13,
                    color: _textMuted,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: () => _copyOrderId(order.id),
            tooltip: 'ចម្លងលេខកូដ',
            icon: const Icon(
              Icons.copy_rounded,
              size: 18,
              color: _textMuted,
            ),
          ),
        ],
      ),
    );
  }

  int _resolveStepIndex(OrderStatus status) {
    switch (status) {
      case OrderStatus.pending:
        return 0;
      case OrderStatus.preparing:
      case OrderStatus.processing:
        return 1;
      case OrderStatus.delivering:
      case OrderStatus.shipped:
        return 2;
      case OrderStatus.delivered:
        return 3;
      case OrderStatus.cancelled:
        return -1;
    }
  }

  Widget _buildOrderStatusTimeline(OrderEntity order) {
    if (order.status == OrderStatus.cancelled) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: const Color(0xFFFECACA)),
        ),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: const BoxDecoration(
                color: Color(0xFFFEF2F2),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.cancel_outlined,
                color: Color(0xFFDC2626),
                size: 24,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'ការកុម្ម៉ង់ត្រូវបានបោះបង់',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFFDC2626),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _formatDateTime(order.createdAt),
                    style: const TextStyle(fontSize: 12.5, color: _textMuted),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    final currentStep = _resolveStepIndex(order.status);
    final baseTime = order.paidAt ?? order.createdAt;

    final steps = [
      (
        title: 'បានបញ្ជាទិញ',
        subtitle: _formatDateTime(order.createdAt),
        icon: Icons.assignment_turned_in_outlined,
      ),
      (
        title: 'កំពុងចម្អិន',
        subtitle: currentStep >= 1
            ? _formatDateTime(baseTime.add(const Duration(minutes: 5)))
            : 'រង់ចាំផ្ទះបាយទទួល',
        icon: Icons.inventory_2_outlined,
      ),
      (
        title: 'កំពុងដឹកជញ្ជូន',
        subtitle: currentStep >= 2
            ? _formatDateTime(baseTime.add(const Duration(minutes: 15)))
            : 'រង់ចាំអ្នកដឹកជញ្ជូន',
        icon: Icons.delivery_dining_rounded,
      ),
      (
        title: 'បានទទួលរួចរាល់',
        subtitle: currentStep >= 3
            ? _formatDateTime(baseTime.add(const Duration(minutes: 30)))
            : 'កំពុងរង់ចាំការប្រគល់ជូន',
        icon: Icons.check_circle_outline_rounded,
      ),
    ];

    return Container(
      padding: const EdgeInsets.fromLTRB(18, 20, 18, 20),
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
      child: Column(
        children: List.generate(steps.length, (index) {
          final step = steps[index];
          final isDone = index <= currentStep;
          final isLast = index == steps.length - 1;
          final isConnectorPassed = index < currentStep;

          return IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Left circle + vertical connector
                SizedBox(
                  width: 24,
                  child: Column(
                    children: [
                      Container(
                        width: 24,
                        height: 24,
                        decoration: BoxDecoration(
                          color: isDone
                              ? _coralOrange
                              : const Color(0xFFD9DCE3),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.check_rounded,
                          size: 14,
                          color: Colors.white,
                        ),
                      ),
                      if (!isLast)
                        Expanded(
                          child: Container(
                            width: 2.5,
                            color: isConnectorPassed
                                ? _coralOrange
                                : const Color(0xFFE5E7EB),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 14),

                // Step text
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(bottom: isLast ? 0 : 28),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          step.title,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: isDone ? _textDark : const Color(0xFF9CA3AF),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          step.subtitle,
                          style: const TextStyle(
                            fontSize: 12.5,
                            color: _textMuted,
                            fontWeight: FontWeight.w400,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                // Right circular icon badge
                Padding(
                  padding: EdgeInsets.only(bottom: isLast ? 0 : 22),
                  child: Align(
                    alignment: Alignment.topCenter,
                    child: Container(
                      width: 42,
                      height: 42,
                      decoration: const BoxDecoration(
                        color: _softSurface,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        step.icon,
                        size: 20,
                        color: isDone
                            ? _textDark
                            : const Color(0xFF9CA3AF),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
        }),
      ),
    );
  }

  Widget _buildShippingAndPaymentCard(OrderEntity order, Money money) {
    final name = order.shippingAddress['name']?.toString() ?? 'អតិថិជន';
    final phone = order.shippingAddress['phone']?.toString() ?? '-';
    final street = order.shippingAddress['street']?.toString() ?? '';
    final city = order.shippingAddress['city']?.toString() ?? '';
    final addressText = [street, city].where((s) => s.isNotEmpty).join(', ');

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: const BoxDecoration(
                  color: _softSurface,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.location_on_outlined,
                  size: 18,
                  color: _coralOrange,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '$name ($phone)',
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13.5,
                        color: _textDark,
                      ),
                    ),
                    if (addressText.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        addressText,
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: _textMuted,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          const Divider(height: 24, color: _borderColor),
          _infoRow('វិធីទូទាត់ប្រាក់', order.paymentMethodDisplay),
          const SizedBox(height: 10),
          _infoRow(
            'ស្ថានភាពបង់ប្រាក់',
            order.paymentStatus == PaymentStatus.paid
                ? 'បានបង់ប្រាក់រួច'
                : 'មិនទាន់បង់ប្រាក់',
            valueColor: order.paymentStatus == PaymentStatus.paid
                ? const Color(0xFF16A34A)
                : _coralOrange,
          ),
          const SizedBox(height: 10),
          _infoRow('តម្លៃមុខម្ហូបសរុប', '\$${order.subtotal.toStringAsFixed(2)}'),
          if (order.discount > 0) ...[
            const SizedBox(height: 10),
            _infoRow(
              'បញ្ចុះតម្លៃ',
              '-\$${order.discount.toStringAsFixed(2)}',
              valueColor: const Color(0xFF16A34A),
            ),
          ],
          const SizedBox(height: 10),
          _infoRow('ថ្លៃដឹកជញ្ជូន', '\$${order.shippingFee.toStringAsFixed(2)}'),
          const Divider(height: 22, color: _borderColor),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'ទឹកប្រាក់សរុប',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 15,
                  color: _textDark,
                ),
              ),
              Text(
                money.format(targetCurrency: Currency.usd),
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: _coralOrange,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _infoRow(String label, String value, {Color? valueColor}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: const TextStyle(color: _textMuted, fontSize: 13),
        ),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: TextStyle(
              fontWeight: FontWeight.w600,
              color: valueColor ?? _textDark,
              fontSize: 13,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildBottomBar(BuildContext context, OrderEntity order) {
    final showKhqrPay = order.paymentStatus == PaymentStatus.unpaid &&
        order.paymentMethod == PaymentMethod.khqr;

    return Container(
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
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (showKhqrPay) ...[
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFE1192A),
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(30),
                      ),
                    ),
                    icon: const Icon(Icons.qr_code_scanner, size: 20),
                    label: const Text(
                      'បង់ប្រាក់ជាមួយ Bakong KHQR ឥឡូវនេះ',
                      style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                    ),
                    onPressed: () => context.push('/khqr-payment', extra: order),
                  ),
                ),
                const SizedBox(height: 10),
              ],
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
                  onPressed: _isRefreshing ? null : _refreshLiveStatus,
                  child: _isRefreshing
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                            color: Colors.white,
                            strokeWidth: 2.2,
                          ),
                        )
                      : const Text(
                          'តាមដានស្ថានភាពផ្ទាល់',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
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
