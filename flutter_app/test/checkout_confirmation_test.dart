import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_app/core/network/dio_client.dart';
import 'package:flutter_app/core/storage/secure_storage_service.dart';
import 'package:flutter_app/features/auth/presentation/providers/customer_auth_provider.dart';
import 'package:flutter_app/features/cart/presentation/providers/cart_provider.dart';
import 'package:flutter_app/features/catalog/domain/entities/product.dart';
import 'package:flutter_app/features/checkout/presentation/providers/checkout_provider.dart';
import 'package:flutter_app/features/orders/domain/entities/order_entity.dart';
import 'package:flutter_app/features/orders/presentation/providers/orders_provider.dart';

class GuestAuth extends CustomerAuthNotifier {
  @override
  CustomerAuthState build() => const CustomerAuthState();
}

class MemoryStorage extends SecureStorageService {
  final Map<String, String> values = {};
  @override
  Future<String?> getOrdersCache(String scopeKey) async => values[scopeKey];
  @override
  Future<void> saveOrdersCache(String scopeKey, String value) async {
    values[scopeKey] = value;
  }
}

class CheckoutAdapter implements HttpClientAdapter {
  final List<RequestOptions> requests = [];
  bool offline = true;
  bool paid = true;
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    if (offline) {
      throw DioException(
        requestOptions: options,
        type: DioExceptionType.connectionError,
      );
    }
    return ResponseBody.fromString(
      jsonEncode({
        'data': {
          'orderId': 'SERVER-ORDER',
          'customer_id': 'guest',
          'items': [],
          'subtotal': 5,
          'total': 5,
          'isPaid': paid,
          'payment_status': paid ? 'paid' : 'unpaid',
          'status': paid ? 'preparing' : 'pending',
          'createdAt': DateTime.now().toIso8601String(),
        },
      }),
      options.method == 'POST' ? 201 : 200,
      headers: {
        Headers.contentTypeHeader: ['application/json'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

const product = Product(
  id: 'dish',
  name: 'Meal',
  description: '',
  price: 5,
  stock: 10,
  images: [],
  categoryId: 'food',
);

ProviderContainer setup(CheckoutAdapter adapter) {
  final dio = Dio(BaseOptions(baseUrl: 'https://checkout.invalid/api'))
    ..httpClientAdapter = adapter;
  return ProviderContainer(
    overrides: [
      dioProvider.overrideWithValue(dio),
      secureStorageServiceProvider.overrideWithValue(MemoryStorage()),
      customerAuthProvider.overrideWith(GuestAuth.new),
    ],
  );
}

Future<OrderEntity> draft(ProviderContainer container) async {
  container.read(ordersProvider);
  await Future<void>.delayed(Duration.zero);
  container.read(cartProvider.notifier).addToCart(product);
  return container
      .read(checkoutProvider.notifier)
      .prepareKhqrDraftOrder(
        items: const [
          OrderItemEntity(
            productId: 'dish',
            name: 'Meal',
            price: 5,
            quantity: 1,
            subtotal: 5,
          ),
        ],
        subtotal: 5,
        discount: 0,
      );
}

void main() {
  test('failed confirmation keeps unpaid draft and cart; retry reuses checkout identity', () async {
    final adapter = CheckoutAdapter();
    final container = setup(adapter);
    addTearDown(container.dispose);
    final pending = await draft(container);
    final checkout = container.read(checkoutProvider.notifier);
    await expectLater(
      checkout.submitPaidOrder(draftOrder: pending, khqrMd5: 'a' * 32),
      throwsA(isA<DioException>()),
    );
    expect(container.read(cartProvider).totalItemCount, 1);
    expect(container.read(checkoutProvider).isSubmitting, false);
    final cached = container.read(ordersProvider).single;
    expect(cached.paymentStatus, PaymentStatus.unpaid);
    expect(cached.serverConfirmed, false);
    expect(cached.checkoutKey, pending.checkoutKey);

    adapter.offline = false;
    final confirmed = await checkout.submitPaidOrder(
      draftOrder: pending,
      khqrMd5: 'a' * 32,
    );
    expect(confirmed.serverConfirmed, true);
    expect(confirmed.paymentStatus, PaymentStatus.paid);
    expect(container.read(cartProvider).isEmpty, true);
    expect(container.read(ordersProvider).single.id, 'SERVER-ORDER');
    expect(
      adapter.requests[0].headers['Idempotency-Key'],
      adapter.requests[1].headers['Idempotency-Key'],
    );
    expect(adapter.requests[0].data, adapter.requests[1].data);
    expect(adapter.requests.last.data.containsKey('isPaid'), false);
    expect(confirmed.guestAccessToken, pending.guestAccessToken);
    final restored = OrderEntity.fromJson(
      jsonDecode(jsonEncode(confirmed.toJson())) as Map<String, dynamic>,
    );
    expect(restored.guestAccessToken, pending.guestAccessToken);
    await container
        .read(ordersProvider.notifier)
        .refreshOrderById(confirmed.id);
    expect(
      adapter.requests.last.headers['X-Order-Access-Token'],
      pending.guestAccessToken,
    );
  });

  test(
    'unpaid server response cannot clear cart or become a paid local order',
    () async {
      final adapter = CheckoutAdapter()
        ..offline = false
        ..paid = false;
      final container = setup(adapter);
      addTearDown(container.dispose);
      final pending = await draft(container);
      await expectLater(
        container
            .read(checkoutProvider.notifier)
            .submitPaidOrder(draftOrder: pending, khqrMd5: 'b' * 32),
        throwsStateError,
      );
      expect(container.read(cartProvider).totalItemCount, 1);
      expect(
        container.read(ordersProvider).single.paymentStatus,
        PaymentStatus.unpaid,
      );
      expect(container.read(checkoutProvider).isSubmitting, false);
    },
  );

  test(
    'each checkout has a separate unpredictable key and guest token',
    () async {
      final container = setup(CheckoutAdapter());
      addTearDown(container.dispose);
      final first = await draft(container);
      final second = await draft(container);
      expect(first.checkoutKey, hasLength(64));
      expect(first.guestAccessToken, hasLength(64));
      expect(first.checkoutKey, isNot(first.guestAccessToken));
      expect(first.checkoutKey, isNot(second.checkoutKey));
      expect(first.guestAccessToken, isNot(second.guestAccessToken));
    },
  );
}
