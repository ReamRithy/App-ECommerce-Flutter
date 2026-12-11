import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_app/core/network/dio_client.dart';
import 'package:flutter_app/features/auth/presentation/providers/customer_auth_provider.dart';
import 'package:flutter_app/features/cart/presentation/providers/cart_provider.dart';
import 'package:flutter_app/features/orders/domain/entities/order_entity.dart';
import 'package:flutter_app/features/orders/presentation/providers/orders_provider.dart';
import 'package:flutter_app/features/checkout/domain/models/checkout_models.dart';
import 'package:flutter_app/features/orders/data/order_submission.dart';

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
          street: user.address.isNotEmpty
              ? user.address
              : 'ផ្ទះលេខ ១២, ផ្លូវ ២៧១',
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
    final random = Random.secure();
    String secret() => List.generate(
      32,
      (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ).join();
    final checkoutKey = secret();
    final billNumber = 'PY-DRAFT-${checkoutKey.substring(0, 16)}';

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
      checkoutKey: checkoutKey,
      guestAccessToken: secret(),
      promoCode: promoCode,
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

    final pending = draftOrder.copyWith(
      khqrString: khqrString,
      khqrMd5: khqrMd5,
      promoCode: promoCode ?? draftOrder.promoCode,
      paymentStatus: PaymentStatus.unpaid,
      serverConfirmed: false,
    );
    final orders = ref.read(ordersProvider.notifier);
    // Keep a recoverable pending draft, never a locally invented paid order.
    try {
      await orders.addOrder(pending, isSyncedToServer: false);
      final confirmed = await submitOrder(ref.read(dioProvider), pending);
      await orders.replaceDraft(pending.id, confirmed);
      if (confirmed.paymentStatus != PaymentStatus.paid ||
          confirmed.status == OrderStatus.cancelled) {
        throw StateError(
          'The server has not confirmed payment for this order.',
        );
      }
      ref.read(cartProvider.notifier).clearCart();
      return confirmed;
    } finally {
      state = state.copyWith(isSubmitting: false);
    }
  }
}

final checkoutProvider = NotifierProvider<CheckoutNotifier, CheckoutState>(
  CheckoutNotifier.new,
);
