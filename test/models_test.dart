import 'package:flutter_test/flutter_test.dart';
import 'package:m2/models/order.dart';
import 'package:m2/models/product.dart';
import 'package:m2/models/user.dart';

void main() {
  group('Product.fromJson', () {
    test('parses a full API product', () {
      final product = Product.fromJson({
        '_id': 'abc123',
        'name': 'Power Laptop',
        'description': 'Fast',
        'price': 899.99,
        'originalPrice': 1199.99,
        'discountPercent': 25,
        'category': 'Electronics',
        'imageUrl': 'http://localhost:5000/uploads/laptop.png',
        'stock': 12,
        'ratingAverage': 4.8,
        'ratingCount': 214,
        'soldCount': 640,
        'isFeatured': true,
        'seller': {'id': 'u1', 'name': 'Shenzhen Smart Devices Co.'},
      });

      expect(product.id, 'abc123');
      expect(product.price, 899.99);
      expect(product.hasDiscount, isTrue);
      expect(product.effectiveDiscountPercent, 25);
      expect(product.inStock, isTrue);
      expect(product.sellerName, 'Shenzhen Smart Devices Co.');
    });

    test('handles missing/null fields defensively', () {
      final product = Product.fromJson({
        'name': 'Mystery',
        'price': '19.99',
        'imageUrl': null,
      });
      expect(product.id, '');
      expect(product.price, 19.99);
      expect(product.imageUrl, '');
      expect(product.category, 'General');
      expect(product.inStock, isFalse);
    });

    test('parses gallery, specifications and variants', () {
      final product = Product.fromJson({
        '_id': 'p9',
        'name': 'Trail Shoes',
        'price': 80,
        'category': 'Fashion',
        'imageUrl': 'http://localhost:5000/uploads/shoe.png',
        'images': ['http://localhost:5000/uploads/shoe-front.png'],
        'specifications': {'Material': 'Mesh', 'Weight': '280g'},
        'variants': [
          {'name': 'Size', 'options': ['40', '41']},
          {'name': 'Colour', 'options': ['Black']},
        ],
      });
      expect(product.galleryImages, hasLength(1));
      expect(product.specifications['Material'], 'Mesh');
      expect(product.variants, hasLength(2));
      expect(product.variants.first.options, ['40', '41']);
    });

    test('toJson round-trips through fromJson', () {
      const original = Product(
        id: 'p1',
        name: 'Widget',
        price: 9.5,
        category: 'Books',
        stock: 3,
        imageUrl: 'http://x/y.png',
      );
      final restored = Product.fromJson(original.toJson());
      expect(restored.id, 'p1');
      expect(restored.name, 'Widget');
      expect(restored.stock, 3);
    });
  });

  group('User / Address', () {
    test('parses profile with addresses and role', () {
      final user = User.fromJson({
        '_id': 'u9',
        'fullName': 'Amina Yusuf',
        'email': 'amina@test.local',
        'role': 'supplier',
        'addresses': [
          {
            '_id': 'a1',
            'label': 'Home',
            'street': '1 Main St',
            'city': 'Springfield',
            'country': 'US',
          }
        ],
      });
      expect(user.role, 'supplier');
      expect(user.addresses, hasLength(1));
      expect(user.addresses.first.summary, contains('1 Main St'));
    });
  });

  group('ShopOrder', () {
    test('parses items, totals and counts units', () {
      final order = ShopOrder.fromJson({
        '_id': 'o1',
        'items': [
          {'product': 'p1', 'name': 'Book', 'priceAtPurchase': 20, 'quantity': 2},
          {'product': 'p2', 'name': 'Pen', 'priceAtPurchase': 5, 'quantity': 3},
        ],
        'shippingAddress': {'street': '1 Main St', 'city': 'Springfield'},
        'subtotal': 55,
        'discountAmount': 0,
        'deliveryFee': 6.99,
        'total': 61.99,
        'paymentMethod': 'cod',
        'paymentStatus': 'pending',
        'status': 'shipped',
        'trackingNumber': 'M2-123',
      });
      expect(order.itemCount, 5);
      expect(order.items.first.lineTotal, 40);
      expect(order.trackingNumber, 'M2-123');
    });
  });
}
