import '../utils/category_image_resolver.dart';

/// A purchasable option group, e.g. Size → [40, 41, 42].
class ProductVariant {
  final String name;
  final List<String> options;

  const ProductVariant({required this.name, required this.options});

  factory ProductVariant.fromJson(Map<String, dynamic> json) => ProductVariant(
        name: json['name']?.toString() ?? '',
        options: (json['options'] as List<dynamic>? ?? const [])
            .map((e) => e.toString())
            .toList(),
      );

  Map<String, dynamic> toJson() => {'name': name, 'options': options};
}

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
  final List<String> images;
  final Map<String, String> specifications;
  final List<ProductVariant> variants;
  final String category;
  final int stock;
  final double ratingAverage;
  final int ratingCount;
  final int soldCount;
  final bool isFeatured;
  final String? sellerName;
  final String? storeId;
  final String? storeName;
  final String? storeSlug;

  const Product({
    required this.id,
    required this.name,
    this.description = '',
    required this.price,
    this.originalPrice,
    this.discountPercent,
    this.isDeal = false,
    this.dealEndsAt,
    this.imageUrl = '',
    this.images = const [],
    this.specifications = const {},
    this.variants = const [],
    this.category = 'General',
    this.stock = 0,
    this.ratingAverage = 0,
    this.ratingCount = 0,
    this.soldCount = 0,
    this.isFeatured = false,
    this.sellerName,
    this.storeId,
    this.storeName,
    this.storeSlug,
  });

  bool get inStock => stock > 0;

  /// Full gallery: explicit images, falling back to the cover image.
  List<String> get galleryImages {
    final resolved = images.where((i) => i.isNotEmpty).toList();
    if (resolved.isNotEmpty) return resolved;
    return imageUrl.isNotEmpty ? [imageUrl] : const [];
  }
  bool get hasDiscount =>
      originalPrice != null && originalPrice! > price && originalPrice! > 0;
  int get effectiveDiscountPercent {
    if (discountPercent != null) return discountPercent!;
    if (!hasDiscount) return 0;
    return ((1 - price / originalPrice!) * 100).round();
  }

  static double _num(dynamic v, [double fallback = 0]) {
    if (v is num) return v.toDouble();
    return double.tryParse('$v') ?? fallback;
  }

  factory Product.fromJson(Map<String, dynamic> json) {
    final category = json['category']?.toString() ?? 'General';
    final imageUrl = CategoryImageResolver.resolveProductImage(
      rawImageUrl: json['imageUrl']?.toString(),
      category: category,
    );
    final id = json['_id'] ?? json['id'];
    final seller = json['seller'];
    final rawImages = (json['images'] as List<dynamic>? ?? const [])
        .map((e) => CategoryImageResolver.resolveProductImage(
            rawImageUrl: e?.toString(), category: category))
        .where((e) => e.isNotEmpty)
        .toList();
    final specs = <String, String>{};
    final rawSpecs = json['specifications'];
    if (rawSpecs is Map) {
      rawSpecs.forEach((k, v) => specs[k.toString()] = v?.toString() ?? '');
    }

    return Product(
      id: id?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      description: json['description']?.toString() ?? '',
      price: _num(json['price']),
      originalPrice:
          json['originalPrice'] == null ? null : _num(json['originalPrice']),
      discountPercent: json['discountPercent'] is num
          ? (json['discountPercent'] as num).toInt()
          : int.tryParse('${json['discountPercent']}'),
      isDeal: json['isDeal'] == true,
      dealEndsAt: json['dealEndsAt']?.toString(),
      imageUrl: imageUrl,
      images: rawImages,
      specifications: specs,
      variants: (json['variants'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(ProductVariant.fromJson)
          .where((v) => v.name.isNotEmpty && v.options.isNotEmpty)
          .toList(),
      category: category,
      stock: _num(json['stock']).toInt(),
      ratingAverage: _num(json['ratingAverage']),
      ratingCount: _num(json['ratingCount']).toInt(),
      soldCount: _num(json['soldCount']).toInt(),
      isFeatured: json['isFeatured'] == true,
      sellerName: seller is Map ? seller['name']?.toString() : null,
      storeId: json['store'] is Map
          ? (json['store'] as Map)['_id']?.toString() ??
              (json['store'] as Map)['id']?.toString()
          : json['store']?.toString(),
      storeName:
          json['store'] is Map ? (json['store'] as Map)['name']?.toString() : null,
      storeSlug:
          json['store'] is Map ? (json['store'] as Map)['slug']?.toString() : null,
    );
  }

  Map<String, dynamic> toJson() => {
        if (id.isNotEmpty) 'id': id,
        'name': name,
        'description': description,
        'price': price,
        if (originalPrice != null) 'originalPrice': originalPrice,
        'imageUrl': imageUrl,
        'images': images,
        'specifications': specifications,
        'variants': variants.map((v) => v.toJson()).toList(),
        'category': category,
        'stock': stock,
        'isFeatured': isFeatured,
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
    List<String>? images,
    Map<String, String>? specifications,
    List<ProductVariant>? variants,
    String? category,
    int? stock,
    double? ratingAverage,
    int? ratingCount,
    int? soldCount,
    bool? isFeatured,
    String? sellerName,
    String? storeId,
    String? storeName,
    String? storeSlug,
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
      images: images ?? this.images,
      specifications: specifications ?? this.specifications,
      variants: variants ?? this.variants,
      category: category ?? this.category,
      stock: stock ?? this.stock,
      ratingAverage: ratingAverage ?? this.ratingAverage,
      ratingCount: ratingCount ?? this.ratingCount,
      soldCount: soldCount ?? this.soldCount,
      isFeatured: isFeatured ?? this.isFeatured,
      sellerName: sellerName ?? this.sellerName,
      storeId: storeId ?? this.storeId,
      storeName: storeName ?? this.storeName,
      storeSlug: storeSlug ?? this.storeSlug,
    );
  }

  @override
  String toString() =>
      'Product(id: $id, name: $name, category: $category, price: $price)';
}
