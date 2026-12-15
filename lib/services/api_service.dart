import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import '../models/product.dart';
import '../config/api_config.dart';

class ApiService {
  /// HTTP client instance with custom timeout
  static final http.Client _client = http.Client();
  static DateTime? _backendUnavailableUntil;
  static final Map<String, DateTime> _lastLogByKey = <String, DateTime>{};
  static final ValueNotifier<bool> backendOffline = ValueNotifier<bool>(false);
  static final ValueNotifier<String> backendStatusMessage = ValueNotifier<String>('');
  static final ValueNotifier<int> backendRecoveryPulse = ValueNotifier<int>(0);

  static void _logThrottled(
    String key,
    String message, {
    Duration interval = const Duration(seconds: 12),
  }) {
    final now = DateTime.now();
    final last = _lastLogByKey[key];
    if (last != null && now.difference(last) < interval) {
      return;
    }
    _lastLogByKey[key] = now;
    debugPrint(message);
  }

  static void _logNetworkError(String key, dynamic error) {
    _logThrottled(
      'network:$key',
      'Network issue ($key): ${_handleError(error)}',
      interval: const Duration(seconds: 15),
    );
  }

  static void _logRequestError(String key, dynamic error) {
    _logThrottled(
      'request:$key',
      'Request issue ($key): ${_handleError(error)}',
      interval: const Duration(seconds: 15),
    );
  }

  static bool _backendTemporarilyUnavailable() {
    final until = _backendUnavailableUntil;
    if (until == null) return false;
    final unavailable = DateTime.now().isBefore(until);
    if (unavailable) {
      backendOffline.value = true;
      if (backendStatusMessage.value.isEmpty) {
        backendStatusMessage.value = 'Backend unavailable — using demo data.';
      }
    }
    return unavailable;
  }

  static void _markBackendUnavailable() {
    _backendUnavailableUntil = DateTime.now().add(const Duration(seconds: 20));
    backendOffline.value = true;
    backendStatusMessage.value = 'Backend unavailable — using demo data.';
  }

  static void _markBackendAvailable() {
    final wasOffline = backendOffline.value;
    _backendUnavailableUntil = null;
    backendOffline.value = false;
    backendStatusMessage.value = '';
    if (wasOffline) {
      backendRecoveryPulse.value = backendRecoveryPulse.value + 1;
    }
  }

  static List<Product> _demoProducts() {
    return [
      Product(
        id: 'demo_1001',
        name: 'Power Laptop',
        description: 'Fast laptop for work, study, and gaming.',
        price: 899.99,
        originalPrice: 1199.99,
        discountPercent: 25,
        isDeal: true,
        dealEndsAt: '2026-04-15T23:59:59.000Z',
        imageUrl: '',
        category: 'Electronics',
      ),
      Product(
        id: 'demo_1002',
        name: 'Smartphone Pro',
        description: 'Latest smartphone with sharp display and strong battery.',
        price: 499.99,
        originalPrice: 699.99,
        discountPercent: 29,
        isDeal: true,
        dealEndsAt: '2026-04-15T23:59:59.000Z',
        imageUrl: '',
        category: 'Electronics',
      ),
      Product(
        id: 'demo_1003',
        name: 'Wireless Headphones',
        description: 'Comfortable sound for music and calls.',
        price: 79.99,
        originalPrice: 119.99,
        discountPercent: 33,
        isDeal: true,
        dealEndsAt: '2026-04-15T23:59:59.000Z',
        imageUrl: '',
        category: 'Electronics',
      ),
      Product(
        id: 'demo_1004',
        name: 'Smart TV',
        description: 'Home entertainment with streaming apps built in.',
        price: 649.99,
        originalPrice: 899.99,
        discountPercent: 28,
        isDeal: true,
        dealEndsAt: '2026-04-15T23:59:59.000Z',
        imageUrl: '',
        category: 'Electronics',
      ),
      Product(
        id: 'demo_1005',
        name: 'Casual Hoodie',
        description: 'Soft everyday hoodie for cool weather.',
        price: 39.99,
        originalPrice: 59.99,
        discountPercent: 33,
        isDeal: false,
        imageUrl: '',
        category: 'Clothing',
      ),
      Product(
        id: 'demo_1006',
        name: 'Novel Best Seller',
        description: 'A popular book for your next reading session.',
        price: 14.99,
        originalPrice: 19.99,
        discountPercent: 25,
        isDeal: false,
        imageUrl: '',
        category: 'Books',
      ),
      Product(
        id: 'demo_1007',
        name: 'Kids Building Blocks',
        description: 'Fun educational toy set for children.',
        price: 24.99,
        originalPrice: 34.99,
        discountPercent: 29,
        isDeal: false,
        imageUrl: '',
        category: 'Toys',
      ),
      Product(
        id: 'demo_1008',
        name: 'Modern Sofa Set',
        description: 'Comfortable living room seating.',
        price: 1299.99,
        originalPrice: 1599.99,
        discountPercent: 19,
        isDeal: false,
        imageUrl: '',
        category: 'Furniture',
      ),
      Product(
        id: 'demo_1009',
        name: 'Beauty Bundle',
        description: 'Skincare essentials for daily routine.',
        price: 29.99,
        originalPrice: 44.99,
        discountPercent: 33,
        isDeal: false,
        imageUrl: '',
        category: 'Beauty',
      ),
      Product(
        id: 'demo_1010',
        name: 'Fitness Watch',
        description: 'Track steps, workouts, and health stats.',
        price: 89.99,
        originalPrice: 129.99,
        discountPercent: 31,
        isDeal: false,
        imageUrl: '',
        category: 'Sports',
      ),
      Product(
        id: 'demo_1011',
        name: 'Snack Pack',
        description: 'A tasty bundle for quick bites.',
        price: 9.99,
        originalPrice: 14.99,
        discountPercent: 33,
        isDeal: false,
        imageUrl: '',
        category: 'Food',
      ),
    ];
  }

  /// Heuristic to detect whether currently displayed products are demo fallback data.
  static bool isDemoData(List<Product> products) {
    if (products.isEmpty) return false;
    return products.every((p) => p.id.startsWith('demo_'));
  }

  /// Generic error handler
  static String _handleError(dynamic error) {
    if (error is http.ClientException) {
      return 'Network error: Unable to reach the server. Please check your connection.';
    }
    return error.toString();
  }

  /// Fetch products from backend with optional category & search filter
  static Future<List<Product>> fetchProducts({String? category, String? search}) async {
    if (_backendTemporarilyUnavailable()) {
      return _demoProducts();
    }

    try {
      // Build query parameters
      final queryParams = <String, String>{};
      if (category != null && category != 'All') queryParams['category'] = category;
      if (search != null && search.isNotEmpty) queryParams['search'] = search;

      final uri = Uri.parse(ApiConfig.productsEndpoint).replace(queryParameters: queryParams);

      final response = await _client
          .get(uri)
          .timeout(Duration(seconds: ApiConfig.requestTimeoutSeconds))
          .catchError((error) {
        if (error is http.ClientException) {
          _markBackendUnavailable();
        }
        _logNetworkError('products', error);
        throw Exception(_handleError(error));
      });

      if (response.statusCode == 200) {
        _markBackendAvailable();
        final List<dynamic> data = jsonDecode(response.body);

        _logThrottled('products:success', 'Fetched ${data.length} products');

        // Map JSON to Product model (includes category-based image fallback)
        final products = data.map((item) => Product.fromJson(item)).toList();

        return products.isEmpty ? _demoProducts() : products;
      } else if (response.statusCode == 404) {
        _logThrottled('products:404', 'Products endpoint not found');
        return _demoProducts();
      } else {
        throw Exception('Failed to load products. Status: ${response.statusCode}');
      }
    } catch (e) {
      _logRequestError('products', e);
      return _demoProducts();
    }
  }

  /// Fetch daily deals (electronics/gadget-focused by backend)
  static Future<List<Product>> fetchDailyDeals({String? category}) async {
    if (_backendTemporarilyUnavailable()) {
      return _demoProducts();
    }

    try {
      final queryParams = <String, String>{'dailyDeals': 'true'};
      if (category != null && category.isNotEmpty && category != 'All') {
        queryParams['category'] = category;
      }

      final uri = Uri.parse(ApiConfig.productsEndpoint)
          .replace(queryParameters: queryParams);

      final response = await _client
          .get(uri)
          .timeout(Duration(seconds: ApiConfig.requestTimeoutSeconds))
          .catchError((error) {
        if (error is http.ClientException) {
          _markBackendUnavailable();
        }
        _logNetworkError('dailyDeals', error);
        throw Exception(_handleError(error));
      });

      if (response.statusCode == 200) {
        _markBackendAvailable();
        final List<dynamic> data = jsonDecode(response.body);
        _logThrottled('dailyDeals:success', 'Fetched ${data.length} daily deals');
        final deals = data.map((item) => Product.fromJson(item)).toList();
        return deals.isEmpty ? _demoProducts() : deals;
      }

      throw Exception('Failed to load daily deals. Status: ${response.statusCode}');
    } catch (e) {
      _logRequestError('dailyDeals', e);
      return _demoProducts();
    }
  }

  /// Get all unique categories from products
  static Future<List<String>> fetchCategories() async {
    try {
      final products = await fetchProducts();
      final categories = <String>{};

      for (var product in products) {
        if (product.category.isNotEmpty) {
          categories.add(product.category);
        }
      }

      final categoryList = categories.toList()..sort();
      categoryList.insert(0, 'All'); // default option
      return categoryList;
    } catch (e) {
      _logRequestError('categories', e);
      return ['All'];
    }
  }

  /// Create a new product on the backend
  static Future<bool> createProduct(Product product, String token) async {
    try {
      final response = await _client
          .post(
            Uri.parse(ApiConfig.productsEndpoint),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $token',
            },
            body: jsonEncode(product.toJson()),
          )
          .timeout(Duration(seconds: ApiConfig.requestTimeoutSeconds))
          .catchError((error) {
            throw Exception(_handleError(error));
          });

      if (response.statusCode == 201 || response.statusCode == 200) {
        _logThrottled('product:create', 'Product created: ${product.name}');
        return true;
      } else if (response.statusCode == 401) {
        throw Exception('Unauthorized. Please login again.');
      } else {
        throw Exception(
            'Failed to create product. Status: ${response.statusCode}');
      }
    } catch (e) {
      _logRequestError('createProduct', e);
      return false;
    }
  }

  /// Update product
  static Future<bool> updateProduct(String productId, Product product, String token) async {
    try {
      final response = await _client
          .put(
            Uri.parse('${ApiConfig.productsEndpoint}/$productId'),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $token',
            },
            body: jsonEncode(product.toJson()),
          )
          .timeout(Duration(seconds: ApiConfig.requestTimeoutSeconds))
          .catchError((error) {
            throw Exception(_handleError(error));
          });

      if (response.statusCode == 200) {
        _logThrottled('product:update', 'Product updated: ${product.name}');
        return true;
      } else {
        throw Exception('Failed to update product. Status: ${response.statusCode}');
      }
    } catch (e) {
      _logRequestError('updateProduct', e);
      return false;
    }
  }

  /// Delete product
  static Future<bool> deleteProduct(String productId, String token) async {
    try {
      final response = await _client
          .delete(
            Uri.parse('${ApiConfig.productsEndpoint}/$productId'),
            headers: {'Authorization': 'Bearer $token'},
          )
          .timeout(Duration(seconds: ApiConfig.requestTimeoutSeconds))
          .catchError((error) {
            throw Exception(_handleError(error));
          });

      if (response.statusCode == 200 || response.statusCode == 204) {
        _logThrottled('product:delete', 'Product deleted: $productId');
        return true;
      } else {
        throw Exception('Failed to delete product. Status: ${response.statusCode}');
      }
    } catch (e) {
      _logRequestError('deleteProduct', e);
      return false;
    }
  }

  static Future<List<Map<String, dynamic>>> fetchSuppliers() async {
    try {
      final response = await _client
          .get(Uri.parse(ApiConfig.suppliersEndpoint))
          .timeout(Duration(seconds: ApiConfig.requestTimeoutSeconds));

      if (response.statusCode == 200) {
        final List<dynamic> data = jsonDecode(response.body);
        return data.map((e) => Map<String, dynamic>.from(e)).toList();
      }
      return [];
    } catch (e) {
      _logRequestError('suppliers', e);
      return [];
    }
  }

  static Future<List<Map<String, dynamic>>> fetchRfqs() async {
    try {
      final response = await _client
          .get(Uri.parse(ApiConfig.rfqEndpoint))
          .timeout(Duration(seconds: ApiConfig.requestTimeoutSeconds));

      if (response.statusCode == 200) {
        final List<dynamic> data = jsonDecode(response.body);
        return data.map((e) => Map<String, dynamic>.from(e)).toList();
      }
      return [];
    } catch (e) {
      _logRequestError('rfqs', e);
      return [];
    }
  }

  static Future<List<Map<String, dynamic>>> fetchOrders() async {
    try {
      final response = await _client
          .get(Uri.parse(ApiConfig.ordersEndpoint))
          .timeout(Duration(seconds: ApiConfig.requestTimeoutSeconds));

      if (response.statusCode == 200) {
        final List<dynamic> data = jsonDecode(response.body);
        return data.map((e) => Map<String, dynamic>.from(e)).toList();
      }
      return [];
    } catch (e) {
      _logRequestError('orders', e);
      return [];
    }
  }

  static Future<List<Map<String, dynamic>>> fetchMessages() async {
    try {
      final response = await _client
          .get(Uri.parse(ApiConfig.messagesEndpoint))
          .timeout(Duration(seconds: ApiConfig.requestTimeoutSeconds));

      if (response.statusCode == 200) {
        final List<dynamic> data = jsonDecode(response.body);
        return data.map((e) => Map<String, dynamic>.from(e)).toList();
      }
      return [];
    } catch (e) {
      _logRequestError('messages', e);
      return [];
    }
  }

  static Future<bool> submitContact(Map<String, dynamic> payload) async {
    try {
      final response = await _client
          .post(
            Uri.parse(ApiConfig.contactEndpoint),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode(payload),
          )
          .timeout(Duration(seconds: ApiConfig.requestTimeoutSeconds));

      return response.statusCode == 201;
    } catch (e) {
      _logRequestError('contact', e);
      return false;
    }
  }

  static Future<bool> submitRfq(Map<String, dynamic> payload) async {
    try {
      final response = await _client
          .post(
            Uri.parse(ApiConfig.rfqEndpoint),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode(payload),
          )
          .timeout(Duration(seconds: ApiConfig.requestTimeoutSeconds));

      return response.statusCode == 201;
    } catch (e) {
      _logRequestError('submitRfq', e);
      return false;
    }
  }

  static Future<bool> sendMessage(Map<String, dynamic> payload) async {
    try {
      final response = await _client
          .post(
            Uri.parse(ApiConfig.messagesEndpoint),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode(payload),
          )
          .timeout(Duration(seconds: ApiConfig.requestTimeoutSeconds));

      return response.statusCode == 201;
    } catch (e) {
      _logRequestError('sendMessage', e);
      return false;
    }
  }
}
