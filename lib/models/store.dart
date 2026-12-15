class StoreProfile {
  final String id;
  final String name;
  final String slug;
  final String description;
  final String? logoUrl;
  final String? bannerUrl;
  final String contactEmail;
  final String contactPhone;
  final String address;
  final String status; // pending | approved | suspended
  final double? commissionRate;
  final int productCount;

  const StoreProfile({
    required this.id,
    required this.name,
    this.slug = '',
    this.description = '',
    this.logoUrl,
    this.bannerUrl,
    this.contactEmail = '',
    this.contactPhone = '',
    this.address = '',
    this.status = 'pending',
    this.commissionRate,
    this.productCount = 0,
  });

  factory StoreProfile.fromJson(Map<String, dynamic> json) => StoreProfile(
        id: (json['_id'] ?? json['id'] ?? '').toString(),
        name: json['name']?.toString() ?? '',
        slug: json['slug']?.toString() ?? '',
        description: json['description']?.toString() ?? '',
        logoUrl: json['logoUrl']?.toString(),
        bannerUrl: json['bannerUrl']?.toString(),
        contactEmail: json['contactEmail']?.toString() ?? '',
        contactPhone: json['contactPhone']?.toString() ?? '',
        address: json['address']?.toString() ?? '',
        status: json['status']?.toString() ?? 'pending',
        commissionRate: (json['commissionRate'] as num?)?.toDouble(),
        productCount: (json['productCount'] as num?)?.toInt() ?? 0,
      );

  Map<String, dynamic> toJson() => {
        'name': name,
        'description': description,
        'contactEmail': contactEmail,
        'contactPhone': contactPhone,
        'address': address,
        if (logoUrl != null) 'logoUrl': logoUrl,
        if (bannerUrl != null) 'bannerUrl': bannerUrl,
      };
}
