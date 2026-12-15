class Address {
  final String? id;
  final String label;
  final String fullName;
  final String phone;
  final String street;
  final String city;
  final String state;
  final String postalCode;
  final String country;

  const Address({
    this.id,
    this.label = 'Home',
    this.fullName = '',
    this.phone = '',
    required this.street,
    required this.city,
    this.state = '',
    this.postalCode = '',
    this.country = '',
  });

  factory Address.fromJson(Map<String, dynamic> json) => Address(
        id: (json['_id'] ?? json['id'])?.toString(),
        label: json['label']?.toString() ?? 'Home',
        fullName: json['fullName']?.toString() ?? '',
        phone: json['phone']?.toString() ?? '',
        street: json['street']?.toString() ?? '',
        city: json['city']?.toString() ?? '',
        state: json['state']?.toString() ?? '',
        postalCode: json['postalCode']?.toString() ?? '',
        country: json['country']?.toString() ?? '',
      );

  Map<String, dynamic> toJson() => {
        'label': label,
        'fullName': fullName,
        'phone': phone,
        'street': street,
        'city': city,
        'state': state,
        'postalCode': postalCode,
        'country': country,
      };

  String get summary => '$street, $city${country.isNotEmpty ? ', $country' : ''}';
}

class User {
  final String id;
  final String fullName;
  final String email;
  final String? profilePicUrl;
  final String role;
  final List<Address> addresses;
  final int loyaltyPoints;
  final String? referralCode;

  const User({
    required this.id,
    required this.fullName,
    required this.email,
    this.profilePicUrl,
    this.role = 'buyer',
    this.addresses = const [],
    this.loyaltyPoints = 0,
    this.referralCode,
  });

  factory User.fromJson(Map<String, dynamic> json) => User(
        id: (json['_id'] ?? json['id'] ?? '').toString(),
        fullName: json['fullName']?.toString() ?? '',
        email: json['email']?.toString() ?? '',
        profilePicUrl: json['profilePicUrl']?.toString(),
        role: json['role']?.toString() ?? 'buyer',
        addresses: (json['addresses'] as List<dynamic>? ?? const [])
            .whereType<Map<String, dynamic>>()
            .map(Address.fromJson)
            .toList(),
        loyaltyPoints: (json['loyaltyPoints'] as num?)?.toInt() ?? 0,
        referralCode: json['referralCode']?.toString(),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'fullName': fullName,
        'email': email,
        'profilePicUrl': profilePicUrl,
        'role': role,
        'addresses': addresses.map((a) => a.toJson()).toList(),
        'loyaltyPoints': loyaltyPoints,
        if (referralCode != null) 'referralCode': referralCode,
      };
}
