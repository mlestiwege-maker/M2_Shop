import '../utils/category_image_resolver.dart';

class Product {
  final String id;
  final String name;
  final String description;
  final double price;
  final double? originalPrice;
  final int? discountPercent;
  final bool isDeal;
  final String? dealEndsAt;
  final String imageUrl;
  final String category;

  Product({
    required this.id,
    required this.name,
    this.description = '',
    required this.price,
    this.originalPrice,
    this.discountPercent,
    this.isDeal = false,
    this.dealEndsAt,
    this.imageUrl = 'https://via.placeholder.com/150',
    this.category = 'General',
  });

  /// Create Product object from JSON (API → App)
  factory Product.fromJson(Map<String, dynamic> json) {
    final category = json['category']?.toString() ?? 'General';
    final imageUrl = CategoryImageResolver.resolveProductImage(
      rawImageUrl: json['imageUrl']?.toString(),
      category: category,
    );

    final id = json['_id'] ?? json['id'];
    final parsedId = id?.toString() ?? '';

    return Product(
      id: parsedId,
      name: json['name']?.toString() ?? '',
      description: json['description']?.toString() ?? '',
      price: (json['price'] is num)
          ? (json['price'] as num).toDouble()
          : double.tryParse('${json['price']}') ?? 0.0,
        originalPrice: (json['originalPrice'] is num)
          ? (json['originalPrice'] as num).toDouble()
          : double.tryParse('${json['originalPrice']}'),
        discountPercent: (json['discountPercent'] is num)
          ? (json['discountPercent'] as num).toInt()
          : int.tryParse('${json['discountPercent']}'),
        isDeal: json['isDeal'] == true,
        dealEndsAt: json['dealEndsAt']?.toString(),
        imageUrl: imageUrl,
        category: category,
    );
  }

  /// Convert Product object to JSON (App → API)
  Map<String, dynamic> toJson() => {
        'name': name,
        'description': description,
        'price': price,
        'originalPrice': originalPrice,
        'discountPercent': discountPercent,
        'isDeal': isDeal,
        'dealEndsAt': dealEndsAt,
        'imageUrl': imageUrl,
        'category': category,
      };

  Product copyWith({
    String? id,
    String? name,
    String? description,
    double? price,
    double? originalPrice,
    int? discountPercent,
    bool? isDeal,
    String? dealEndsAt,
    String? imageUrl,
    String? category,
  }) {
    return Product(
      id: id ?? this.id,
      name: name ?? this.name,
      description: description ?? this.description,
      price: price ?? this.price,
      originalPrice: originalPrice ?? this.originalPrice,
      discountPercent: discountPercent ?? this.discountPercent,
      isDeal: isDeal ?? this.isDeal,
      dealEndsAt: dealEndsAt ?? this.dealEndsAt,
      imageUrl: imageUrl ?? this.imageUrl,
      category: category ?? this.category,
    );
  }

  @override
  String toString() =>
      'Product(id: $id, name: $name, category: $category, price: $price)';
}
