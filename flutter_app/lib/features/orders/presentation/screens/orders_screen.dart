import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_app/core/network/dio_client.dart';
import 'package:flutter_app/shared/models/money.dart';
import 'package:flutter_app/shared/widgets/app_back_button.dart';
import 'package:flutter_app/features/orders/domain/entities/order_entity.dart';
import 'package:flutter_app/features/orders/presentation/providers/orders_provider.dart';

class OrdersScreen extends ConsumerStatefulWidget {
  const OrdersScreen({super.key});

  @override
  ConsumerState<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends ConsumerState<OrdersScreen> {
  static const Color _coralOrange = Color(0xFFF95620);
  static const Color _bgColor = Color(0xFFFBFBFC);
  static const Color _borderColor = Color(0xFFECEEF2);
  static const Color _softSurface = Color(0xFFF4F5F7);
  static const Color _textDark = Color(0xFF1A1D26);
  static const Color _textMuted = Color(0xFF8E95A2);

  final TextEditingController _searchController = TextEditingController();
  bool _isSearching = false;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _handleSearch() async {
    final query = _searchController.text.trim();
    if (query.isEmpty) return;

    setState(() => _isSearching = true);

    try {
      // 1. Check local orders state first
      final orders = ref.read(ordersProvider);
      final foundLocal =
          orders.where((o) => o.id.toLowerCase() == query.toLowerCase()).firstOrNull;

      if (foundLocal != null) {
        if (mounted) {
          context.push('/order-detail/${foundLocal.id}');
        }
        return;
      }

      // 2. Fetch from Node.js API backend
      final dio = ref.read(dioProvider);
      final response = await dio.get('/orders/$query');

      if (response.statusCode == 200 && response.data['data'] != null) {
        final orderData = response.data['data'];
        final fetchedOrder = OrderEntity.fromJson(orderData);
        ref.read(ordersProvider.notifier).addOrder(fetchedOrder);

        if (mounted) {
          context.push('/order-detail/${fetchedOrder.id}');
        }
      } else {
        _showNotFoundToast(query);
      }
    } catch (_) {
      _showNotFoundToast(query);
    } finally {
      if (mounted) setState(() => _isSearching = false);
    }
  }

  void _showNotFoundToast(String query) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('រកមិនឃើញវិក្កយបត្រ "$query" ឡើយ។ សូមពិនិត្យលេខសម្គាល់ម្តងទៀត។'),
        backgroundColor: _textDark,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final orders = ref.watch(ordersProvider);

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
        onRefresh: () => ref.read(ordersProvider.notifier).refreshOrders(),
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Search Order ID Card
              Container(
                padding: const EdgeInsets.all(16),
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
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 38,
                          height: 38,
                          decoration: const BoxDecoration(
                            color: _softSurface,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.assignment_outlined,
                            color: _coralOrange,
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: 12),
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'ស្វែងរកការកុម្ម៉ង់របស់អ្នក',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 15,
                                  color: _textDark,
                                ),
                              ),
                              SizedBox(height: 2),
                              Text(
                                'បញ្ចូលលេខកូដវិក្កយបត្រ ដើម្បីតាមដានដំណើរការដឹកជញ្ជូន',
                                style: TextStyle(
                                  color: _textMuted,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _searchController,
                            textInputAction: TextInputAction.search,
                            onSubmitted: (_) => _handleSearch(),
                            decoration: InputDecoration(
                              hintText: 'ឧ. PY-ORD-6286',
                              hintStyle: const TextStyle(
                                color: _textMuted,
                                fontSize: 13.5,
                              ),
                              filled: true,
                              fillColor: _softSurface,
                              prefixIcon: const Icon(
                                Icons.receipt_long_outlined,
                                color: _textMuted,
                                size: 20,
                              ),
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 13,
                              ),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(30),
                                borderSide: BorderSide.none,
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(30),
                                borderSide: const BorderSide(color: _borderColor),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(30),
                                borderSide: const BorderSide(color: _coralOrange),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        SizedBox(
                          height: 48,
                          child: ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: _coralOrange,
                              foregroundColor: Colors.white,
                              elevation: 0,
                              padding: const EdgeInsets.symmetric(horizontal: 20),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(30),
                              ),
                            ),
                            onPressed: _isSearching ? null : _handleSearch,
                            child: _isSearching
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      color: Colors.white,
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Text(
                                    'តាមដាន',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 14,
                                    ),
                                  ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 22),

              // Order History Header
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'ការកុម្ម៉ង់ថ្មីៗ (${orders.length})',
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 16,
                      color: _textDark,
                    ),
                  ),
                  if (orders.isNotEmpty)
                    TextButton(
                      onPressed: () => context.go('/catalog'),
                      style: TextButton.styleFrom(
                        foregroundColor: _coralOrange,
                      ),
                      child: const Text(
                        'កុម្ម៉ង់បន្ថែម +',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 10),

              if (orders.isEmpty)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(vertical: 42, horizontal: 20),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: _borderColor),
                  ),
                  child: Column(
                    children: [
                      Container(
                        width: 68,
                        height: 68,
                        decoration: const BoxDecoration(
                          color: _softSurface,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.receipt_long_outlined,
                          size: 32,
                          color: _coralOrange,
                        ),
                      ),
                      const SizedBox(height: 16),
                      const Text(
                        'មិនទាន់មានការកុម្ម៉ង់ទេ',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: _textDark,
                        ),
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'រាល់ការកុម្ម៉ង់របស់អ្នកនឹងបង្ហាញនៅទីនេះ។',
                        style: TextStyle(color: _textMuted, fontSize: 13),
                      ),
                      const SizedBox(height: 22),
                      SizedBox(
                        height: 48,
                        child: ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: _coralOrange,
                            foregroundColor: Colors.white,
                            elevation: 0,
                            padding: const EdgeInsets.symmetric(horizontal: 24),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(30),
                            ),
                          ),
                          onPressed: () => context.go('/catalog'),
                          icon: const Icon(Icons.restaurant_menu, size: 18),
                          label: const Text(
                            'ចាប់ផ្ដើមកុម្ម៉ង់អាហារ',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ),
                    ],
                  ),
                )
              else
                ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: orders.length,
                  separatorBuilder: (context, index) => const SizedBox(height: 12),
                  itemBuilder: (context, index) {
                    final order = orders[index];
                    final money = Money(amount: order.totalAmount);
                    final primaryItem =
                        order.items.isNotEmpty ? order.items.first : null;
                    final totalQty = order.items
                        .fold<int>(0, (sum, i) => sum + i.quantity);

                    return InkWell(
                      onTap: () => context.push('/order-detail/${order.id}'),
                      borderRadius: BorderRadius.circular(18),
                      child: Container(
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
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(14),
                                  child: primaryItem?.image != null &&
                                          primaryItem!.image!.isNotEmpty
                                      ? CachedNetworkImage(
                                          imageUrl: primaryItem.image!,
                                          width: 68,
                                          height: 68,
                                          fit: BoxFit.cover,
                                          memCacheWidth: 180,
                                          fadeInDuration: const Duration(milliseconds: 90),
                                          placeholder: (context, url) => Container(
                                            width: 68,
                                            height: 68,
                                            color: _softSurface,
                                            child: const Icon(
                                              Icons.restaurant,
                                              color: _textMuted,
                                            ),
                                          ),
                                          errorWidget: (context, url, error) =>
                                              Container(
                                            width: 68,
                                            height: 68,
                                            color: _softSurface,
                                            child: const Icon(
                                              Icons.restaurant,
                                              color: _textMuted,
                                            ),
                                          ),
                                        )
                                      : Container(
                                          width: 68,
                                          height: 68,
                                          color: _softSurface,
                                          child: const Icon(
                                            Icons.fastfood_rounded,
                                            color: _coralOrange,
                                            size: 26,
                                          ),
                                        ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Expanded(
                                            child: Text(
                                              primaryItem?.name ??
                                                  'វិក្កយបត្រ #${order.id}',
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                fontWeight: FontWeight.w700,
                                                fontSize: 15,
                                                color: _textDark,
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          _buildStatusBadge(order.status),
                                        ],
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        '#${order.id}  •  ${order.items.length} មុខ ($totalQty ចាន)',
                                        style: const TextStyle(
                                          color: _textMuted,
                                          fontSize: 12,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                      const SizedBox(height: 6),
                                      Text(
                                        '${order.createdAt.year}-${order.createdAt.month.toString().padLeft(2, '0')}-${order.createdAt.day.toString().padLeft(2, '0')}',
                                        style: const TextStyle(
                                          color: _textMuted,
                                          fontSize: 11.5,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const Divider(height: 22, color: _borderColor),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  money.formatDual(),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 15,
                                    color: _textDark,
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 7,
                                  ),
                                  decoration: BoxDecoration(
                                    color: _coralOrange.withValues(alpha: 0.1),
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: const Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        'តាមដានការកុម្ម៉ង់',
                                        style: TextStyle(
                                          color: _coralOrange,
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      SizedBox(width: 2),
                                      Icon(
                                        Icons.chevron_right_rounded,
                                        size: 16,
                                        color: _coralOrange,
                                      ),
                                    ],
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
          ),
        ),
      ),
    );
  }

  Widget _buildStatusBadge(OrderStatus status) {
    Color bg;
    Color fg;
    String label;

    switch (status) {
      case OrderStatus.pending:
        bg = const Color(0xFFFFF4ED);
        fg = _coralOrange;
        label = 'បានបញ្ជាទិញ';
        break;
      case OrderStatus.preparing:
      case OrderStatus.processing:
        bg = const Color(0xFFFFF4ED);
        fg = _coralOrange;
        label = 'កំពុងចម្អិន';
        break;
      case OrderStatus.delivering:
      case OrderStatus.shipped:
        bg = const Color(0xFFFFF4ED);
        fg = _coralOrange;
        label = 'កំពុងដឹកជញ្ជូន';
        break;
      case OrderStatus.delivered:
        bg = const Color(0xFFECFDF3);
        fg = const Color(0xFF15803D);
        label = 'បានទទួលរួច';
        break;
      case OrderStatus.cancelled:
        bg = const Color(0xFFFEF2F2);
        fg = const Color(0xFFDC2626);
        label = 'បានបោះបង់';
        break;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: fg,
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
