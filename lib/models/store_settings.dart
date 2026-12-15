class StoreSettings {
  final String storeName;
  final String supportEmail;
  final String supportPhone;
  final String whatsappNumber;
  final double deliveryFee;
  final double freeDeliveryThreshold;
  final String bankTransferInstructions;

  const StoreSettings({
    this.storeName = 'M2 Shop',
    this.supportEmail = '',
    this.supportPhone = '',
    this.whatsappNumber = '',
    this.deliveryFee = 6.99,
    this.freeDeliveryThreshold = 100,
    this.bankTransferInstructions = '',
  });

  factory StoreSettings.fromJson(Map<String, dynamic> json) => StoreSettings(
        storeName: json['storeName']?.toString() ?? 'M2 Shop',
        supportEmail: json['supportEmail']?.toString() ?? '',
        supportPhone: json['supportPhone']?.toString() ?? '',
        whatsappNumber: json['whatsappNumber']?.toString() ?? '',
        deliveryFee: (json['deliveryFee'] as num?)?.toDouble() ?? 6.99,
        freeDeliveryThreshold:
            (json['freeDeliveryThreshold'] as num?)?.toDouble() ?? 100,
        bankTransferInstructions:
            json['bankTransferInstructions']?.toString() ?? '',
      );

  Map<String, dynamic> toJson() => {
        'storeName': storeName,
        'supportEmail': supportEmail,
        'supportPhone': supportPhone,
        'whatsappNumber': whatsappNumber,
        'deliveryFee': deliveryFee,
        'freeDeliveryThreshold': freeDeliveryThreshold,
        'bankTransferInstructions': bankTransferInstructions,
      };
}
