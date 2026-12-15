import 'order.dart';

class SellerOrder {
  final String id;
  final String customerOrderId;
  final String? storeId;
  final String storeName;
  final List<OrderItem> items;
  final double grossSubtotal;
  final double netSubtotal;
  final double commissionAmount;
  final double sellerEarnings;
  final String status;
  final String? trackingNumber;
  final String? buyerName;
  final DateTime? createdAt;

  const SellerOrder({
    required this.id,
    required this.customerOrderId,
    this.storeId,
    required this.storeName,
    required this.items,
    required this.grossSubtotal,
    required this.netSubtotal,
    required this.commissionAmount,
    required this.sellerEarnings,
    required this.status,
    this.trackingNumber,
    this.buyerName,
    this.createdAt,
  });

  factory SellerOrder.fromJson(Map<String, dynamic> json) {
    final buyer = json['buyer'];
    return SellerOrder(
      id: (json['_id'] ?? json['id'] ?? '').toString(),
      customerOrderId: json['customerOrder']?.toString() ?? '',
      storeId: json['store']?.toString(),
      storeName: json['storeName']?.toString() ?? 'M2 Official',
      items: (json['items'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(OrderItem.fromJson)
          .toList(),
      grossSubtotal: (json['grossSubtotal'] as num?)?.toDouble() ?? 0,
      netSubtotal: (json['netSubtotal'] as num?)?.toDouble() ?? 0,
      commissionAmount: (json['commissionAmount'] as num?)?.toDouble() ?? 0,
      sellerEarnings: (json['sellerEarnings'] as num?)?.toDouble() ?? 0,
      status: json['status']?.toString() ?? 'confirmed',
      trackingNumber: json['trackingNumber']?.toString(),
      buyerName: buyer is Map ? buyer['fullName']?.toString() : null,
      createdAt: json['createdAt'] != null
          ? DateTime.tryParse(json['createdAt'].toString())
          : null,
    );
  }

  int get itemCount => items.fold(0, (s, i) => s + i.quantity);
}

class SellerWallet {
  final double availableBalance;
  final double pendingBalance;
  final double totalEarned;
  final double totalCommission;
  final double totalWithdrawn;

  const SellerWallet({
    this.availableBalance = 0,
    this.pendingBalance = 0,
    this.totalEarned = 0,
    this.totalCommission = 0,
    this.totalWithdrawn = 0,
  });

  factory SellerWallet.fromJson(Map<String, dynamic> json) => SellerWallet(
        availableBalance: (json['availableBalance'] as num?)?.toDouble() ?? 0,
        pendingBalance: (json['pendingBalance'] as num?)?.toDouble() ?? 0,
        totalEarned: (json['totalEarned'] as num?)?.toDouble() ?? 0,
        totalCommission: (json['totalCommission'] as num?)?.toDouble() ?? 0,
        totalWithdrawn: (json['totalWithdrawn'] as num?)?.toDouble() ?? 0,
      );
}

class Payout {
  final String id;
  final double amount;
  final String method;
  final String status;
  final DateTime? createdAt;

  const Payout({
    required this.id,
    required this.amount,
    this.method = 'bank_transfer',
    required this.status,
    this.createdAt,
  });

  factory Payout.fromJson(Map<String, dynamic> json) => Payout(
        id: (json['_id'] ?? json['id'] ?? '').toString(),
        amount: (json['amount'] as num?)?.toDouble() ?? 0,
        method: json['method']?.toString() ?? 'bank_transfer',
        status: json['status']?.toString() ?? 'requested',
        createdAt: json['createdAt'] != null
            ? DateTime.tryParse(json['createdAt'].toString())
            : null,
      );
}
