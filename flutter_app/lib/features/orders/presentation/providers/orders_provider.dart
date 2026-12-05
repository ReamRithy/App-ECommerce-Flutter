import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_app/core/network/dio_client.dart';
import 'package:flutter_app/features/auth/presentation/providers/customer_auth_provider.dart';
import 'package:flutter_app/features/orders/domain/entities/order_entity.dart';

class OrdersNotifier extends Notifier<List<OrderEntity>> {
  @override
  List<OrderEntity> build() {
    final isAuthenticated = ref.watch(
      customerAuthProvider.select((s) => s.isAuthenticated),
    );
    if (isAuthenticated) {
      _fetchOrders();
    }
    return [];
  }

  Future<void> refreshOrders() async {
    await _fetchOrders();
  }

  Future<OrderEntity?> refreshOrderById(String orderId) async {
    try {
      final dio = ref.read(dioProvider);
      final response = await dio.get('/orders/$orderId');
      if (response.statusCode == 200 && response.data['data'] != null) {
        final updated = OrderEntity.fromJson(response.data['data']);
        state = [
          updated,
          ...state.where((o) => o.id != updated.id),
        ];
        return updated;
      }
    } catch (_) {
      // Keep cached order if offline or backend unavailable
    }
    return findById(orderId);
  }

  Future<void> _fetchOrders() async {
    final isAuthenticated = ref.read(customerAuthProvider).isAuthenticated;
    if (!isAuthenticated) return;

    try {
      final storage = ref.read(secureStorageServiceProvider);
      final token = await storage.getAuthToken();
      if (token == null || token.isEmpty) return;

      final dio = ref.read(dioProvider);
      final myRes = await dio.get('/orders/my-orders');
      if (myRes.statusCode == 200) {
        final List raw = myRes.data['data'] ?? [];
        state = raw.map((json) => OrderEntity.fromJson(json)).toList();
      }
    } catch (_) {
      // Keep existing local orders cleanly when offline
    }
  }

  void addOrder(OrderEntity order) {
    state = [order, ...state.where((o) => o.id != order.id)];
  }

  void updateOrderStatus(String orderId, OrderStatus status) {
    state = [
      for (final o in state)
        if (o.id == orderId) o.copyWith(status: status) else o
    ];
  }

  void markOrderAsPaid(String orderId) {
    state = [
      for (final o in state)
        if (o.id == orderId)
          o.copyWith(
            paymentStatus: PaymentStatus.paid,
            status: OrderStatus.preparing,
            paidAt: DateTime.now(),
          )
        else
          o
    ];
  }

  OrderEntity? findById(String orderId) {
    try {
      return state.firstWhere((o) => o.id == orderId);
    } catch (_) {
      return null;
    }
  }
}

final ordersProvider =
    NotifierProvider<OrdersNotifier, List<OrderEntity>>(OrdersNotifier.new);

final orderDetailProvider =
    Provider.family<OrderEntity?, String>((ref, orderId) {
  final orders = ref.watch(ordersProvider);
  try {
    return orders.firstWhere((o) => o.id == orderId);
  } catch (_) {
    return null;
  }
});
