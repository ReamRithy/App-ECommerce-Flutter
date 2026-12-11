import 'package:flutter_app/core/config/app_config.dart';

enum OrderStatus {
  pending,
  preparing,
  processing,
  delivering,
  shipped,
  delivered,
  cancelled,
}

enum PaymentStatus { unpaid, paid, failed, refunded }

enum PaymentMethod { khqr, cod, card }

String? _resolveImageUrl(dynamic raw) {
  final str = raw?.toString().trim();
  if (str == null || str.isEmpty) return null;
  if (str.startsWith('http://') || str.startsWith('https://')) return str;
  final baseHost = AppConfig.cloudApiBaseUrl.replaceFirst(
    RegExp(r'/api/?$'),
    '',
  );
  return str.startsWith('/') ? '$baseHost$str' : '$baseHost/$str';
}

class OrderItemEntity {
  final String productId;
  final String name;
  final double price;
  final String? image;
  final int quantity;
  final double subtotal;

  const OrderItemEntity({
    required this.productId,
    required this.name,
    required this.price,
    this.image,
    required this.quantity,
    required this.subtotal,
  });

  factory OrderItemEntity.fromJson(Map<String, dynamic> json) {
    final price = (json['price'] as num?)?.toDouble() ?? 0.0;
    final quantity = (json['quantity'] as num?)?.toInt() ?? 1;
    final nameKm = json['name_km']?.toString() ?? '';
    final nameEn = json['name_en']?.toString() ?? '';
    final resolvedName =
        json['name']?.toString() ??
        (nameKm.isNotEmpty
            ? nameKm
            : (nameEn.isNotEmpty ? nameEn : 'មុខម្ហូប'));

    return OrderItemEntity(
      productId:
          json['product_id']?.toString() ??
          json['dishId']?.toString() ??
          json['_id']?.toString() ??
          '',
      name: resolvedName,
      price: price,
      image: _resolveImageUrl(json['image']),
      quantity: quantity,
      subtotal: (json['subtotal'] as num?)?.toDouble() ?? (price * quantity),
    );
  }

  Map<String, dynamic> toJson() => {
    'product_id': productId,
    'dishId': productId,
    'name': name,
    'price': price,
    'image': image,
    'quantity': quantity,
    'subtotal': subtotal,
  };
}

class OrderEntity {
  final String id;
  final String userId;
  final List<OrderItemEntity> items;
  final double subtotal;
  final double discount;
  final double shippingFee;
  final double totalAmount;
  final OrderStatus status;
  final PaymentStatus paymentStatus;
  final PaymentMethod paymentMethod;
  final Map<String, dynamic> shippingAddress;
  final String? khqrString;
  final String? khqrMd5;
  final String deliveryType;
  final String? notes;
  final DateTime? paidAt;
  final DateTime createdAt;
  final String? checkoutKey;
  final String? guestAccessToken;
  final String? promoCode;
  final bool serverConfirmed;

  const OrderEntity({
    required this.id,
    required this.userId,
    required this.items,
    required this.subtotal,
    this.discount = 0.0,
    this.shippingFee = 0.0,
    required this.totalAmount,
    this.status = OrderStatus.pending,
    this.paymentStatus = PaymentStatus.unpaid,
    required this.paymentMethod,
    required this.shippingAddress,
    this.khqrString,
    this.khqrMd5,
    this.deliveryType = 'delivery',
    this.notes,
    this.paidAt,
    required this.createdAt,
    this.checkoutKey,
    this.guestAccessToken,
    this.promoCode,
    this.serverConfirmed = false,
  });

  static OrderStatus parseStatus(String? status) {
    switch (status?.toLowerCase()) {
      case 'preparing':
        return OrderStatus.preparing;
      case 'processing':
        return OrderStatus.processing;
      case 'delivering':
        return OrderStatus.delivering;
      case 'shipped':
        return OrderStatus.shipped;
      case 'delivered':
      case 'completed':
        return OrderStatus.delivered;
      case 'cancelled':
        return OrderStatus.cancelled;
      default:
        return OrderStatus.pending;
    }
  }

  static PaymentStatus parsePaymentStatus(String? status) {
    switch (status?.toLowerCase()) {
      case 'paid':
        return PaymentStatus.paid;
      case 'failed':
        return PaymentStatus.failed;
      case 'refunded':
        return PaymentStatus.refunded;
      default:
        return PaymentStatus.unpaid;
    }
  }

  static PaymentMethod parsePaymentMethod(String? method) {
    switch (method?.toLowerCase()) {
      case 'cod':
        return PaymentMethod.cod;
      case 'card':
        return PaymentMethod.card;
      default:
        return PaymentMethod.khqr;
    }
  }

  factory OrderEntity.fromJson(Map<String, dynamic> json) {
    final rawItems = json['items'] as List<dynamic>? ?? [];
    final itemsList = rawItems
        .whereType<Map<String, dynamic>>()
        .map(OrderItemEntity.fromJson)
        .toList();

    final rawShipping = json['shipping_address'];
    final Map<String, dynamic> resolvedAddress =
        rawShipping is Map<String, dynamic>
        ? rawShipping
        : {
            'name': json['customerName']?.toString() ?? 'អតិថិជន',
            'phone': json['phone']?.toString() ?? '',
            'street': json['address']?.toString() ?? '',
            'city': json['deliveryDistrict']?.toString() ?? 'ភ្នំពេញ',
            if (json['email'] != null) 'email': json['email']?.toString(),
          };

    final resolvedPaymentStatus = json['isPaid'] == true
        ? PaymentStatus.paid
        : parsePaymentStatus(json['payment_status']?.toString());

    return OrderEntity(
      id:
          json['orderId']?.toString() ??
          json['order_id']?.toString() ??
          json['id']?.toString() ??
          json['_id']?.toString() ??
          '',
      checkoutKey: json['checkout_key']?.toString(),
      guestAccessToken: json['guest_access_token']?.toString(),
      promoCode: json['promoCode']?.toString(),
      serverConfirmed: json['server_confirmed'] as bool? ?? true,
      userId:
          json['customer_id']?.toString() ?? json['user_id']?.toString() ?? '',
      items: itemsList,
      subtotal: (json['subtotal'] as num?)?.toDouble() ?? 0.0,
      discount: (json['discount'] as num?)?.toDouble() ?? 0.0,
      shippingFee:
          (json['deliveryFee'] as num?)?.toDouble() ??
          (json['shipping_fee'] as num?)?.toDouble() ??
          (json['delivery_fee'] as num?)?.toDouble() ??
          0.0,
      totalAmount:
          (json['total'] as num?)?.toDouble() ??
          (json['total_amount'] as num?)?.toDouble() ??
          0.0,
      status: parseStatus(json['status']?.toString()),
      paymentStatus: resolvedPaymentStatus,
      paymentMethod: parsePaymentMethod(
        json['paymentMethod']?.toString() ?? json['payment_method']?.toString(),
      ),
      shippingAddress: resolvedAddress,
      khqrString: json['khqr_string']?.toString(),
      khqrMd5: json['khqr_md5']?.toString(),
      deliveryType:
          json['orderType']?.toString() ??
          json['order_type']?.toString() ??
          json['delivery_type']?.toString() ??
          'delivery',
      notes: json['notes']?.toString(),
      paidAt: json['paid_at'] != null
          ? DateTime.tryParse(json['paid_at'].toString())
          : (json['isPaid'] == true && json['createdAt'] != null
                ? DateTime.tryParse(json['createdAt'].toString())
                : null),
      createdAt: (json['createdAt'] ?? json['created_at']) != null
          ? DateTime.tryParse(
                  (json['createdAt'] ?? json['created_at']).toString(),
                ) ??
                DateTime.now()
          : DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'orderId': id,
    'user_id': userId,
    'items': items.map((i) => i.toJson()).toList(),
    'subtotal': subtotal,
    'discount': discount,
    'shipping_fee': shippingFee,
    'total_amount': totalAmount,
    'status': status.name,
    'payment_status': paymentStatus.name,
    'payment_method': paymentMethod.name,
    'shipping_address': shippingAddress,
    'khqr_string': khqrString,
    'khqr_md5': khqrMd5,
    'delivery_type': deliveryType,
    'notes': notes,
    'paid_at': paidAt?.toIso8601String(),
    'created_at': createdAt.toIso8601String(),
    'checkout_key': checkoutKey,
    'guest_access_token': guestAccessToken,
    'promoCode': promoCode,
    'server_confirmed': serverConfirmed,
  };

  String get statusDisplay {
    switch (status) {
      case OrderStatus.pending:
        return 'រង់ចាំការបញ្ជាក់';
      case OrderStatus.preparing:
      case OrderStatus.processing:
        return 'ផ្ទះបាយកំពុងចម្អិន';
      case OrderStatus.delivering:
      case OrderStatus.shipped:
        return 'កំពុងដឹកជញ្ជូន';
      case OrderStatus.delivered:
        return 'បានប្រគល់ជូនជោគជ័យ';
      case OrderStatus.cancelled:
        return 'បានលុបចោល';
    }
  }

  String get paymentMethodDisplay {
    switch (paymentMethod) {
      case PaymentMethod.khqr:
        return 'Bakong KHQR (ABA / ACLEDA / Wing)';
      case PaymentMethod.cod:
        return 'ទូទាត់ប្រាក់ពេលទំនិញមកដល់';
      case PaymentMethod.card:
        return 'កាតធនាគារ';
    }
  }

  OrderEntity copyWith({
    String? id,
    OrderStatus? status,
    PaymentStatus? paymentStatus,
    String? khqrString,
    String? khqrMd5,
    DateTime? paidAt,
    String? checkoutKey,
    String? guestAccessToken,
    String? promoCode,
    bool? serverConfirmed,
  }) {
    return OrderEntity(
      id: id ?? this.id,
      userId: userId,
      items: items,
      subtotal: subtotal,
      discount: discount,
      shippingFee: shippingFee,
      totalAmount: totalAmount,
      status: status ?? this.status,
      paymentStatus: paymentStatus ?? this.paymentStatus,
      paymentMethod: paymentMethod,
      shippingAddress: shippingAddress,
      khqrString: khqrString ?? this.khqrString,
      khqrMd5: khqrMd5 ?? this.khqrMd5,
      deliveryType: deliveryType,
      notes: notes,
      paidAt: paidAt ?? this.paidAt,
      createdAt: createdAt,
      checkoutKey: checkoutKey ?? this.checkoutKey,
      guestAccessToken: guestAccessToken ?? this.guestAccessToken,
      promoCode: promoCode ?? this.promoCode,
      serverConfirmed: serverConfirmed ?? this.serverConfirmed,
    );
  }
}
