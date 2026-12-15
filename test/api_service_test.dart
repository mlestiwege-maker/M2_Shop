import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:m2/models/user.dart';
import 'package:m2/services/api_service.dart';

http.Response _json(Object body, int status) => http.Response(
      jsonEncode(body),
      status,
      headers: {'content-type': 'application/json'},
    );

void main() {
  group('ApiService with MockClient', () {
    test('fetchProducts parses the paginated envelope', () async {
      final service = ApiService(
        client: MockClient((request) async {
          expect(request.url.path, '/api/products');
          return _json({
            'products': [
              {'_id': 'p1', 'name': 'Book', 'price': 20, 'category': 'Books', 'stock': 5},
            ],
            'page': 1,
            'limit': 20,
            'total': 1,
            'totalPages': 1,
          }, 200);
        }),
      );

      final products = await service.fetchProducts();
      expect(products, hasLength(1));
      expect(products.first.name, 'Book');
      expect(products.first.stock, 5);
    });

    test('401 surfaces the server error message as ApiException', () async {
      final service = ApiService(
        client: MockClient((request) async =>
            _json({'error': 'Invalid email or password'}, 401)),
      );

      await expectLater(
        service.login('a@test.local', 'wrong-password'),
        throwsA(isA<ApiException>()
            .having((e) => e.message, 'message', 'Invalid email or password')
            .having((e) => e.statusCode, 'statusCode', 401)),
      );
    });

    test('createOrder sends items only and parses the created order', () async {
      late Map<String, dynamic> sentBody;
      final service = ApiService(
        client: MockClient((request) async {
          sentBody = jsonDecode(request.body) as Map<String, dynamic>;
          return _json({
            'message': 'Order created',
            'order': {
              '_id': 'o1',
              'items': [
                {'product': 'p1', 'name': 'Book', 'priceAtPurchase': 20, 'quantity': 2},
              ],
              'shippingAddress': {'street': '1 Main St', 'city': 'Springfield'},
              'subtotal': 40,
              'discountAmount': 0,
              'deliveryFee': 6.99,
              'total': 46.99,
              'paymentMethod': 'cod',
              'paymentStatus': 'pending',
              'status': 'confirmed',
            },
          }, 201);
        }),
      );

      final order = await service.createOrder(
        token: 'tok',
        items: [
          {'productId': 'p1', 'quantity': 2}
        ],
        shippingAddress: const Address(street: '1 Main St', city: 'Springfield'),
        paymentMethod: 'cod',
      );

      expect(sentBody['items'], [
        {'productId': 'p1', 'quantity': 2}
      ]);
      expect(sentBody.containsKey('total'), isFalse);
      expect(order.total, 46.99);
      expect(order.status, 'confirmed');
    });

    test('register forwards role and surfaces validation errors', () async {
      final service = ApiService(
        client: MockClient((request) async {
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          expect(body['role'], 'supplier');
          return _json({'error': 'Please enter a valid email address'}, 400);
        }),
      );

      await expectLater(
        service.register(
          fullName: 'S',
          email: 'bad',
          password: 'password123',
          confirmPassword: 'password123',
          role: 'supplier',
        ),
        throwsA(isA<ApiException>()),
      );
    });
  });
}
