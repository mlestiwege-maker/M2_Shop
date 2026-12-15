class PaymentTransaction {
  final String id;
  final String orderId;
  final String provider; // cod | stripe | paynow | bank_transfer
  final String method; // ecocash | onemoney | innbucks | card | cod …
  final double amount;
  final String currency;
  final String status; // pending | initiated | paid | failed | refunded | cancelled
  final DateTime? createdAt;

  const PaymentTransaction({
    required this.id,
    required this.orderId,
    required this.provider,
    required this.method,
    required this.amount,
    this.currency = 'USD',
    required this.status,
    this.createdAt,
  });

  factory PaymentTransaction.fromJson(Map<String, dynamic> json) => PaymentTransaction(
        id: (json['_id'] ?? json['id'] ?? '').toString(),
        orderId: json['order']?.toString() ?? '',
        provider: json['provider']?.toString() ?? '',
        method: json['method']?.toString() ?? '',
        amount: (json['amount'] as num?)?.toDouble() ?? 0,
        currency: json['currency']?.toString() ?? 'USD',
        status: json['status']?.toString() ?? 'pending',
        createdAt: json['createdAt'] != null
            ? DateTime.tryParse(json['createdAt'].toString())
            : null,
      );

  String get label {
    switch (method) {
      case 'ecocash':
        return 'EcoCash';
      case 'onemoney':
        return 'OneMoney';
      case 'innbucks':
        return 'InnBucks';
      case 'card':
        return 'Card';
      case 'bank_transfer':
        return 'Bank Transfer';
      case 'cod':
        return 'Cash on Delivery';
      default:
        return provider.isNotEmpty ? provider : method;
    }
  }
}
