import 'user.dart';

class OrderItem {
  final String productId;
  final String name;
  final String? imageUrl;
  final String variantLabel;
  final double priceAtPurchase;
  final int quantity;

  const OrderItem({
    required this.productId,
    required this.name,
    this.imageUrl,
    this.variantLabel = '',
    required this.priceAtPurchase,
    required this.quantity,
  });

  factory OrderItem.fromJson(Map<String, dynamic> json) => OrderItem(
        productId: (json['product'] ?? json['productId'] ?? '').toString(),
        name: json['name']?.toString() ?? '',
        imageUrl: json['imageUrl']?.toString(),
        variantLabel: json['variantLabel']?.toString() ?? '',
        priceAtPurchase: (json['priceAtPurchase'] as num?)?.toDouble() ?? 0,
        quantity: (json['quantity'] as num?)?.toInt() ?? 1,
      );

  double get lineTotal => priceAtPurchase * quantity;
}

class ShopOrder {
  final String id;
  final List<OrderItem> items;
  final Address shippingAddress;
  final double subtotal;
  final double discountAmount;
  final double deliveryFee;
  final double total;
  final String? couponCode;
  final int loyaltyPointsRedeemed;
  final double loyaltyDiscount;
  final String paymentMethod; // cod | card | ecocash | onemoney | innbucks | bank_transfer
  final String paymentStatus; // pending | paid | failed | refunded
  final String status; // confirmed|packed|shipped|delivered|cancelled
  final String? trackingNumber;
  final DateTime? estimatedDeliveryAt;
  final DateTime? createdAt;

  const ShopOrder({
    required this.id,
    required this.items,
    required this.shippingAddress,
    required this.subtotal,
    this.discountAmount = 0,
    required this.deliveryFee,
    required this.total,
    this.couponCode,
    this.loyaltyPointsRedeemed = 0,
    this.loyaltyDiscount = 0,
    required this.paymentMethod,
    required this.paymentStatus,
    required this.status,
    this.trackingNumber,
    this.estimatedDeliveryAt,
    this.createdAt,
  });

  factory ShopOrder.fromJson(Map<String, dynamic> json) => ShopOrder(
        id: (json['_id'] ?? json['id'] ?? '').toString(),
        items: (json['items'] as List<dynamic>? ?? const [])
            .whereType<Map<String, dynamic>>()
            .map(OrderItem.fromJson)
            .toList(),
        shippingAddress: Address.fromJson(
          (json['shippingAddress'] as Map<String, dynamic>?) ?? const {},
        ),
        subtotal: (json['subtotal'] as num?)?.toDouble() ?? 0,
        discountAmount: (json['discountAmount'] as num?)?.toDouble() ?? 0,
        deliveryFee: (json['deliveryFee'] as num?)?.toDouble() ?? 0,
        total: (json['total'] as num?)?.toDouble() ?? 0,
        couponCode: json['couponCode']?.toString(),
        loyaltyPointsRedeemed: (json['loyaltyPointsRedeemed'] as num?)?.toInt() ?? 0,
        loyaltyDiscount: (json['loyaltyDiscount'] as num?)?.toDouble() ?? 0,
        paymentMethod: json['paymentMethod']?.toString() ?? 'cod',
        paymentStatus: json['paymentStatus']?.toString() ?? 'pending',
        status: json['status']?.toString() ?? 'confirmed',
        trackingNumber: json['trackingNumber']?.toString(),
        estimatedDeliveryAt: json['estimatedDeliveryAt'] != null
            ? DateTime.tryParse(json['estimatedDeliveryAt'].toString())
            : null,
        createdAt: json['createdAt'] != null
            ? DateTime.tryParse(json['createdAt'].toString())
            : null,
      );

  int get itemCount => items.fold(0, (s, i) => s + i.quantity);

  static const statusSteps = ['confirmed', 'packed', 'shipped', 'delivered'];
}
