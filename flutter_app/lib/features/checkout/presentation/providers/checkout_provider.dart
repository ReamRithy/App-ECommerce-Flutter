import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_app/core/network/dio_client.dart';
import 'package:flutter_app/features/auth/presentation/providers/customer_auth_provider.dart';
import 'package:flutter_app/features/cart/presentation/providers/cart_provider.dart';
import 'package:flutter_app/features/orders/domain/entities/order_entity.dart';
import 'package:flutter_app/features/orders/presentation/providers/orders_provider.dart';
import 'package:flutter_app/features/checkout/domain/models/checkout_models.dart';

class CheckoutNotifier extends Notifier<CheckoutState> {
  @override
  CheckoutState build() {
    final customerAuth = ref.watch(customerAuthProvider);
    if (customerAuth.isAuthenticated && customerAuth.user != null) {
      final user = customerAuth.user!;
      return CheckoutState(
        address: ShippingAddress(
          name: user.name,
          phone: user.phone.isNotEmpty ? user.phone : '012 889 977',
          street: user.address.isNotEmpty ? user.address : 'ផ្ទះលេខ ១២, ផ្លូវ ២៧១',
          city: 'Phnom Penh',
        ),
      );
    }
    return const CheckoutState();
  }

  void updateAddress(ShippingAddress address) {
    state = state.copyWith(address: address);
  }

  void selectShippingOption(ShippingOption option) {
    state = state.copyWith(shippingOption: option);
  }

  void selectPaymentMethod(PaymentMethod method) {
    state = state.copyWith(paymentMethod: method);
  }

  void setPromoCode(String? code, double discount) {
    state = state.copyWith(promoCode: code, discountAmount: discount);
  }

  /// Creates an in-memory draft order to initiate real Bakong KHQR scan BEFORE persisting to MongoDB.
  OrderEntity prepareKhqrDraftOrder({
    required List<OrderItemEntity> items,
    required double subtotal,
    required double discount,
    String? promoCode,
  }) {
    final user = ref.read(customerAuthProvider).user;
    final total = (subtotal - discount + state.shippingOption.fee) > 0
        ? (subtotal - discount + state.shippingOption.fee)
        : 0.0;
    final billNumber =
        'PY-ORD-${DateTime.now().millisecondsSinceEpoch.toString().substring(9)}';

    return OrderEntity(
      id: billNumber,
      userId: user?.id ?? 'guest',
      items: items,
      subtotal: subtotal,
      discount: discount,
      shippingFee: state.shippingOption.fee,
      totalAmount: total,
      status: OrderStatus.pending,
      paymentStatus: PaymentStatus.unpaid,
      paymentMethod: PaymentMethod.khqr,
      shippingAddress: {
        ...state.address.toJson(),
        if (user?.email != null && user!.email.isNotEmpty) 'email': user.email,
      },
      deliveryType: state.shippingOption.id == 'pickup' ? 'pickup' : 'delivery',
      notes: state.address.note,
      createdAt: DateTime.now(),
    );
  }

  /// Submits the verified Bakong KHQR order to the live E-Restaurant backend (`POST /orders`).
  Future<OrderEntity> submitPaidOrder({
    required OrderEntity draftOrder,
    String? promoCode,
    String? khqrString,
    String? khqrMd5,
  }) async {
    state = state.copyWith(isSubmitting: true);

    final customerAuth = ref.read(customerAuthProvider);
    final customerName = (draftOrder.shippingAddress['name']?.toString().trim() ??
        state.address.name.trim());
    final phone = (draftOrder.shippingAddress['phone']?.toString().trim() ??
        state.address.phone.trim());
    final email = draftOrder.shippingAddress['email']?.toString().trim() ??
        customerAuth.user?.email ??
        '';
    final city = (draftOrder.shippingAddress['city']?.toString().trim() ??
        state.address.city.trim());
    final street = (draftOrder.shippingAddress['street']?.toString().trim() ??
        state.address.street.trim());
    final isPickup = draftOrder.deliveryType == 'pickup';

    final token = customerAuth.user?.token ?? '';
    final payload = {
      if (customerAuth.user?.id != null && customerAuth.user!.id.isNotEmpty)
        'customer_id': customerAuth.user!.id,
      'customerName': customerName,
      'phone': phone,
      'email': email,
      'orderType': isPickup ? 'pickup' : 'delivery',
      'deliveryDistrict': isPickup ? null : city,
      'address': isPickup ? 'Central Kitchen Hub Pickup' : '$city, $street',
      'notes': draftOrder.notes ?? state.address.note ?? '',
      'paymentMethod': 'khqr',
      'isPaid': true,
      if (khqrString != null && khqrString.isNotEmpty) 'khqr_string': khqrString,
      if (khqrMd5 != null && khqrMd5.isNotEmpty) 'khqr_md5': khqrMd5,
      'items': draftOrder.items
          .map((item) => {
                'dishId': item.productId,
                'name_km': item.name,
                'name_en': item.name,
                'price': item.price,
                'quantity': item.quantity,
                'image': item.image ?? '',
              })
          .toList(),
      'subtotal': draftOrder.subtotal,
      'deliveryFee': draftOrder.shippingFee,
      'discount': draftOrder.discount,
      'total': draftOrder.totalAmount,
      if ((promoCode ?? state.promoCode) != null)
        'promoCode': promoCode ?? state.promoCode,
    };

    final dio = ref.read(dioProvider);
    final reqOptions = Options(
      connectTimeout: const Duration(seconds: 8),
      receiveTimeout: const Duration(seconds: 12),
      headers: token.isNotEmpty ? {'Authorization': 'Bearer $token'} : null,
    );

    for (var attempt = 0; attempt < 2; attempt++) {
      try {
        final response = await dio.post(
          '/orders',
          data: payload,
          options: reqOptions,
        );

        if ((response.statusCode == 201 || response.statusCode == 200) &&
            response.data is Map &&
            response.data['data'] is Map) {
          final orderData =
              Map<String, dynamic>.from(response.data['data'] as Map);
          final createdOrder = OrderEntity.fromJson(orderData).copyWith(
            paymentStatus: PaymentStatus.paid,
            khqrString: khqrString,
            khqrMd5: khqrMd5,
            paidAt: DateTime.now(),
          );

          ref.read(ordersProvider.notifier).addOrder(
                createdOrder,
                isSyncedToServer: true,
              );
          ref.read(cartProvider.notifier).clearCart();
          state = state.copyWith(isSubmitting: false);
          return createdOrder;
        }
      } catch (e) {
        if (kDebugMode) {
          debugPrint('submitPaidOrder attempt ${attempt + 1} failed: $e');
        }
        if (attempt == 0) {
          await Future<void>.delayed(const Duration(milliseconds: 500));
        }
      }
    }

    final fallbackPaid = draftOrder.copyWith(
      paymentStatus: PaymentStatus.paid,
      status: OrderStatus.preparing,
      khqrString: khqrString,
      khqrMd5: khqrMd5,
      paidAt: DateTime.now(),
    );
    ref.read(ordersProvider.notifier).addOrder(
          fallbackPaid,
          isSyncedToServer: false,
        );
    ref.read(cartProvider.notifier).clearCart();
    state = state.copyWith(isSubmitting: false);
    return fallbackPaid;
  }
}

final checkoutProvider =
    NotifierProvider<CheckoutNotifier, CheckoutState>(CheckoutNotifier.new);
