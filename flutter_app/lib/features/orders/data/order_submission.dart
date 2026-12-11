import 'package:dio/dio.dart';

import '../domain/entities/order_entity.dart';

/// Retries reuse the same checkout identity and body, even after a lost response.
Future<OrderEntity> submitOrder(Dio dio, OrderEntity draft) async {
  if (draft.checkoutKey == null ||
      (draft.userId == 'guest' && draft.guestAccessToken == null)) {
    throw StateError('Please start a new checkout to confirm this order.');
  }
  final address = draft.shippingAddress;
  final pickup = draft.deliveryType == 'pickup';
  final city = address['city']?.toString().trim() ?? 'Phnom Penh';
  final street = address['street']?.toString().trim() ?? '';
  final response = await dio.post(
    '/orders',
    data: {
      'customerName': address['name']?.toString() ?? 'Customer',
      'phone': address['phone']?.toString() ?? '',
      'email': address['email']?.toString() ?? '',
      'orderType': pickup ? 'pickup' : 'delivery',
      'shippingOptionId': pickup
          ? 'pickup'
          : draft.shippingFee > 0
          ? 'express'
          : 'standard',
      'deliveryDistrict': pickup ? null : city,
      'address': pickup ? 'Central Kitchen Hub Pickup' : '$city, $street',
      'notes': draft.notes ?? '',
      'items': draft.items
          .map((item) => {'dishId': item.productId, 'quantity': item.quantity})
          .toList(),
      if (draft.promoCode != null) 'promoCode': draft.promoCode,
      if (draft.guestAccessToken != null)
        'guestAccessToken': draft.guestAccessToken,
      if (draft.khqrString != null) 'khqr_string': draft.khqrString,
      if (draft.khqrMd5 != null) 'khqr_md5': draft.khqrMd5,
    },
    options: Options(
      headers: {'Idempotency-Key': draft.checkoutKey},
      connectTimeout: const Duration(seconds: 8),
      receiveTimeout: const Duration(seconds: 12),
    ),
  );
  final payload = response.data;
  if ((response.statusCode != 200 && response.statusCode != 201) ||
      payload is! Map ||
      payload['data'] is! Map) {
    throw StateError('The server has not confirmed this order.');
  }
  return OrderEntity.fromJson(Map<String, dynamic>.from(payload['data'] as Map))
      .copyWith(
        checkoutKey: draft.checkoutKey,
        guestAccessToken: draft.guestAccessToken,
        serverConfirmed: true,
      );
}
