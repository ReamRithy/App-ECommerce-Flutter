import 'dart:async';
import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_app/core/network/dio_client.dart';
import 'package:flutter_app/features/auth/presentation/providers/customer_auth_provider.dart';
import 'package:flutter_app/features/orders/domain/entities/order_entity.dart';

class OrdersNotifier extends Notifier<List<OrderEntity>> {
  final Set<String> _unsyncedOrderIds = <String>{};
  int _activeRequestEpoch = 0;

  String get _cacheScopeKey {
    final userId = ref.read(customerAuthProvider).user?.id;
    return (userId != null && userId.isNotEmpty) ? userId : 'guest';
  }

  @override
  List<OrderEntity> build() {
    final authIdentity = ref.watch(
      customerAuthProvider.select((s) => (s.isAuthenticated, s.user?.id)),
    );
    _activeRequestEpoch++;
    final epoch = _activeRequestEpoch;
    final scopeKey =
        (authIdentity.$1 && authIdentity.$2 != null && authIdentity.$2!.isNotEmpty)
            ? authIdentity.$2!
            : 'guest';

    Future.microtask(() async {
      await _loadCachedOrders(scopeKey, epoch);
      if (authIdentity.$1) {
        await _fetchOrders(epoch: epoch);
      }
    });

    return [];
  }

  Future<void> _loadCachedOrders(String scopeKey, int epoch) async {
    try {
      final storage = ref.read(secureStorageServiceProvider);
      final rawJson = await storage.getOrdersCache(scopeKey);
      if (rawJson == null || rawJson.isEmpty) return;
      final decoded = jsonDecode(rawJson);
      if (decoded is! List) return;
      final cached = decoded
          .whereType<Map>()
          .map((m) => OrderEntity.fromJson(Map<String, dynamic>.from(m)))
          .where((o) => o.id.isNotEmpty)
          .toList();
      if (epoch != _activeRequestEpoch || cached.isEmpty) return;
      if (state.isEmpty) {
        state = cached;
      } else {
        final existingIds = state.map((o) => o.id).toSet();
        state = [
          ...state,
          ...cached.where((o) => !existingIds.contains(o.id)),
        ];
      }
    } catch (e) {
      if (kDebugMode) debugPrint('Failed to load cached orders: $e');
    }
  }

  Future<void> _persistOrdersCache(
    String scopeKey,
    List<OrderEntity> orders,
  ) async {
    try {
      final storage = ref.read(secureStorageServiceProvider);
      final encoded = jsonEncode(orders.map((o) => o.toJson()).toList());
      await storage.saveOrdersCache(scopeKey, encoded);
    } catch (e) {
      if (kDebugMode) debugPrint('Failed to persist cached orders: $e');
    }
  }

  Future<void> refreshOrders() async {
    await _syncPendingOrders();
    await _fetchOrders(epoch: _activeRequestEpoch);
  }

  Future<void> _syncPendingOrders() async {
    if (_unsyncedOrderIds.isEmpty) return;
    final pendingList =
        state.where((o) => _unsyncedOrderIds.contains(o.id)).toList();
    if (pendingList.isEmpty) return;

    final dio = ref.read(dioProvider);
    final authState = ref.read(customerAuthProvider);
    final token = authState.user?.token ?? '';

    for (final order in pendingList) {
      try {
        final isPickup = order.deliveryType == 'pickup';
        final city = order.shippingAddress['city']?.toString().trim() ?? 'Phnom Penh';
        final street = order.shippingAddress['street']?.toString().trim() ?? '';
        final payload = {
          if (authState.user?.id != null && authState.user!.id.isNotEmpty)
            'customer_id': authState.user!.id,
          'customerName': order.shippingAddress['name']?.toString() ?? 'អតិថិជន',
          'phone': order.shippingAddress['phone']?.toString() ?? '',
          'email': order.shippingAddress['email']?.toString() ??
              authState.user?.email ??
              '',
          'orderType': isPickup ? 'pickup' : 'delivery',
          'deliveryDistrict': isPickup ? null : city,
          'address': isPickup ? 'Central Kitchen Hub Pickup' : '$city, $street',
          'notes': order.notes ?? '',
          'paymentMethod': order.paymentMethod.name,
          'isPaid': order.paymentStatus == PaymentStatus.paid,
          'items': order.items
              .map((item) => {
                    'dishId': item.productId,
                    'name_km': item.name,
                    'name_en': item.name,
                    'price': item.price,
                    'quantity': item.quantity,
                    'image': item.image ?? '',
                  })
              .toList(),
          'subtotal': order.subtotal,
          'deliveryFee': order.shippingFee,
          'discount': order.discount,
          'total': order.totalAmount,
          if (order.khqrString != null) 'khqr_string': order.khqrString,
          if (order.khqrMd5 != null) 'khqr_md5': order.khqrMd5,
        };

        final response = await dio.post(
          '/orders',
          data: payload,
          options: Options(
            headers: token.isNotEmpty
                ? {'Authorization': 'Bearer $token'}
                : null,
          ),
        );

        if ((response.statusCode == 201 || response.statusCode == 200) &&
            response.data is Map &&
            response.data['data'] is Map) {
          final synced = OrderEntity.fromJson(
            Map<String, dynamic>.from(response.data['data'] as Map),
          );
          _unsyncedOrderIds.remove(order.id);
          state = [
            synced,
            ...state.where((o) => o.id != order.id && o.id != synced.id),
          ];
          await _persistOrdersCache(_cacheScopeKey, state);
        }
      } catch (e) {
        if (kDebugMode) debugPrint('Pending order retry failed (${order.id}): $e');
      }
    }
  }

  Future<OrderEntity?> refreshOrderById(String orderId) async {
    try {
      final dio = ref.read(dioProvider);
      final response = await dio.get('/orders/$orderId');
      if (response.statusCode == 200 &&
          response.data is Map &&
          response.data['data'] is Map) {
        final updated = OrderEntity.fromJson(
          Map<String, dynamic>.from(response.data['data'] as Map),
        );
        state = [
          updated,
          ...state.where((o) => o.id != updated.id),
        ];
        await _persistOrdersCache(_cacheScopeKey, state);
        return updated;
      }
    } catch (_) {
      // Keep cached order if offline or backend unavailable
    }
    return findById(orderId);
  }

  Future<void> _fetchOrders({int? epoch}) async {
    final authState = ref.read(customerAuthProvider);
    if (!authState.isAuthenticated || authState.user == null) return;

    final scopeKey = authState.user!.id;
    try {
      final storage = ref.read(secureStorageServiceProvider);
      var token = await storage.getAuthToken();
      if (token == null || token.isEmpty) {
        token = authState.user!.token;
        if (token.isNotEmpty) {
          await storage.saveAuthToken(token);
        }
      }
      if (token.isEmpty) return;

      final dio = ref.read(dioProvider);
      final myRes = await dio.get(
        '/orders/my-orders',
        options: Options(headers: {'Authorization': 'Bearer $token'}),
      );
      if (epoch != null && epoch != _activeRequestEpoch) return;

      if (myRes.statusCode == 200 && myRes.data is Map) {
        final List raw = (myRes.data['data'] as List?) ?? [];
        final serverOrders = raw
            .whereType<Map>()
            .map((json) => OrderEntity.fromJson(Map<String, dynamic>.from(json)))
            .where((o) => o.id.isNotEmpty)
            .toList();

        // Keep any unsynced local orders belonging to this session while merging server orders
        final serverIds = serverOrders.map((o) => o.id).toSet();
        final remainingUnsynced = state
            .where(
              (o) => _unsyncedOrderIds.contains(o.id) && !serverIds.contains(o.id),
            )
            .toList();

        final merged = [...remainingUnsynced, ...serverOrders]
          ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

        state = merged;
        await _persistOrdersCache(scopeKey, merged);
      }
    } on DioException catch (e) {
      if (e.response?.statusCode == 401) {
        await ref.read(customerAuthProvider.notifier).handleSessionExpired();
      } else if (kDebugMode) {
        debugPrint('Failed to fetch /orders/my-orders: ${e.message}');
      }
    } catch (e) {
      if (kDebugMode) debugPrint('Unexpected _fetchOrders error: $e');
    }
  }

  void addOrder(OrderEntity order, {bool isSyncedToServer = true}) {
    if (isSyncedToServer) {
      _unsyncedOrderIds.remove(order.id);
    } else {
      _unsyncedOrderIds.add(order.id);
    }
    state = [order, ...state.where((o) => o.id != order.id)];
    _persistOrdersCache(_cacheScopeKey, state);
  }

  void updateOrderStatus(String orderId, OrderStatus status) {
    state = [
      for (final o in state)
        if (o.id == orderId) o.copyWith(status: status) else o
    ];
    _persistOrdersCache(_cacheScopeKey, state);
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
    _persistOrdersCache(_cacheScopeKey, state);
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
