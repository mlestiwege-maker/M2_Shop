import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../config/api_config.dart';
import '../models/app_notification.dart';
import '../models/order.dart';
import '../models/payment_transaction.dart';
import '../models/product.dart';
import '../models/question.dart';
import '../models/review.dart';
import '../models/seller_order.dart';
import '../models/store.dart';
import '../models/support_ticket.dart';
import '../models/store_settings.dart';
import '../models/user.dart';

/// Typed API failure with a user-facing [message] and HTTP [statusCode].
class ApiException implements Exception {
  final String message;
  final int? statusCode;
  const ApiException(this.message, {this.statusCode});

  @override
  String toString() => message;
}

/// Networking layer for M2 Shop.
///
/// Instance-based with an injectable [http.Client] so tests can pass a
/// `MockClient` — no test ever touches the real network. The shared
/// [instance] is what the app uses; the backend-offline notifiers stay
/// static because they describe app-wide connectivity state.
class ApiService {
  ApiService({http.Client? client}) : _client = client ?? http.Client();

  static final ApiService instance = ApiService();

  final http.Client _client;

  static DateTime? _backendUnavailableUntil;
  static final Map<String, DateTime> _lastLogByKey = <String, DateTime>{};
  static final ValueNotifier<bool> backendOffline = ValueNotifier<bool>(false);
  static final ValueNotifier<String> backendStatusMessage =
      ValueNotifier<String>('');
  static final ValueNotifier<int> backendRecoveryPulse = ValueNotifier<int>(0);

  // ---------------------------------------------------------------------------
  // Logging / offline state (unchanged behaviour from the previous service)
  // ---------------------------------------------------------------------------

  static void _logThrottled(String key, String message,
      {Duration interval = const Duration(seconds: 12)}) {
    final now = DateTime.now();
    final last = _lastLogByKey[key];
    if (last != null && now.difference(last) < interval) return;
    _lastLogByKey[key] = now;
    debugPrint(message);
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
    _backendUnavailableUntil =
        DateTime.now().add(const Duration(seconds: 20));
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

  // ---------------------------------------------------------------------------
  // Demo fallback catalogue (shown only when the backend is unreachable)
  // ---------------------------------------------------------------------------

  static List<Product> _demoProducts() => const [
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
            stock: 12),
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
            stock: 30),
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
            stock: 50),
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
            stock: 9),
        Product(
            id: 'demo_1005',
            name: 'Casual Hoodie',
            description: 'Soft everyday hoodie for cool weather.',
            price: 39.99,
            originalPrice: 59.99,
            discountPercent: 33,
            imageUrl: '',
            category: 'Fashion',
            stock: 80),
        Product(
            id: 'demo_1006',
            name: 'Novel Best Seller',
            description: 'A popular book for your next reading session.',
            price: 14.99,
            originalPrice: 19.99,
            discountPercent: 25,
            imageUrl: '',
            category: 'Books',
            stock: 120),
        Product(
            id: 'demo_1007',
            name: 'Kids Building Blocks',
            description: 'Fun educational toy set for children.',
            price: 24.99,
            originalPrice: 34.99,
            discountPercent: 29,
            imageUrl: '',
            category: 'Toys',
            stock: 60),
        Product(
            id: 'demo_1008',
            name: 'Modern Sofa Set',
            description: 'Comfortable living room seating.',
            price: 1299.99,
            originalPrice: 1599.99,
            discountPercent: 19,
            imageUrl: '',
            category: 'Home & Living',
            stock: 5),
        Product(
            id: 'demo_1009',
            name: 'Beauty Bundle',
            description: 'Skincare essentials for daily routine.',
            price: 29.99,
            originalPrice: 44.99,
            discountPercent: 33,
            imageUrl: '',
            category: 'Beauty',
            stock: 45),
        Product(
            id: 'demo_1010',
            name: 'Fitness Watch',
            description: 'Track steps, workouts, and health stats.',
            price: 89.99,
            originalPrice: 129.99,
            discountPercent: 31,
            isDeal: true,
            dealEndsAt: '2026-04-15T23:59:59.000Z',
            imageUrl: '',
            category: 'Sports',
            stock: 25),
        Product(
            id: 'demo_1011',
            name: 'Snack Pack',
            description: 'A tasty bundle for quick bites.',
            price: 9.99,
            originalPrice: 14.99,
            discountPercent: 33,
            imageUrl: '',
            category: 'Grocery',
            stock: 200),
      ];

  static List<Product> _filterDemo(
      List<Product> all, String? category, String? search, String? sort) {
    var result = all;
    if (category != null && category != 'All') {
      result = result
          .where((p) => p.category.toLowerCase() == category.toLowerCase())
          .toList();
    }
    if (search != null && search.isNotEmpty) {
      result = result
          .where((p) => p.name.toLowerCase().contains(search.toLowerCase()))
          .toList();
    }
    switch (sort) {
      case 'price-asc':
        result = [...result]..sort((a, b) => a.price.compareTo(b.price));
        break;
      case 'price-desc':
        result = [...result]..sort((a, b) => b.price.compareTo(a.price));
        break;
      case 'rating':
        result = [...result]
          ..sort((a, b) => b.ratingAverage.compareTo(a.ratingAverage));
        break;
      case 'popular':
        result = [...result]..sort((a, b) => b.soldCount.compareTo(a.soldCount));
        break;
    }
    return result;
  }

  /// Heuristic to detect whether displayed products are demo fallback data.
  static bool isDemoData(List<Product> products) {
    if (products.isEmpty) return false;
    return products.every((p) => p.id.startsWith('demo_'));
  }

  // ---------------------------------------------------------------------------
  // HTTP plumbing
  // ---------------------------------------------------------------------------

  static String _errorMessage(dynamic body, int status) {
    if (body is Map<String, dynamic>) {
      final message = body['error'] ?? body['message'];
      if (message is String && message.isNotEmpty) return message;
    }
    return 'Request failed (status $status)';
  }

  Future<dynamic> _send(
    String method,
    Uri uri, {
    Map<String, dynamic>? body,
    String? token,
  }) async {
    final headers = <String, String>{
      if (body != null) 'Content-Type': 'application/json',
      if (token != null && token.isNotEmpty) 'Authorization': 'Bearer $token',
    };
    final encoded = body == null ? null : jsonEncode(body);

    late final http.Response response;
    try {
      response = await switch (method) {
        'GET' => _client.get(uri, headers: headers),
        'POST' => _client.post(uri, headers: headers, body: encoded),
        'PUT' => _client.put(uri, headers: headers, body: encoded),
        'PATCH' => _client.patch(uri, headers: headers, body: encoded),
        'DELETE' => _client.delete(uri, headers: headers),
        _ => throw ArgumentError('Unsupported method $method'),
      }.timeout(Duration(seconds: ApiConfig.requestTimeoutSeconds));
    } on TimeoutException {
      _markBackendUnavailable();
      throw const ApiException(
          'The server took too long to respond. Please try again.');
    } on http.ClientException {
      _markBackendUnavailable();
      _logThrottled('network:$method:$uri',
          'Network issue ($method $uri): unable to reach server');
      throw const ApiException(
          'Unable to reach the server. Check your connection and that the backend is running.');
    }

    if (response.statusCode >= 200 && response.statusCode < 300) {
      _markBackendAvailable();
      if (response.body.isEmpty) return null;
      return jsonDecode(response.body);
    }

    dynamic decoded;
    try {
      decoded = jsonDecode(response.body);
    } catch (_) {
      decoded = null;
    }
    throw ApiException(
      _errorMessage(decoded, response.statusCode),
      statusCode: response.statusCode,
    );
  }

  Uri _uri(String url, [Map<String, String>? query]) =>
      Uri.parse(url).replace(queryParameters: query);

  // ---------------------------------------------------------------------------
  // Auth
  // ---------------------------------------------------------------------------

  Future<Map<String, dynamic>> register({
    required String fullName,
    required String email,
    required String password,
    required String confirmPassword,
    String role = 'buyer',
    String? referralCode,
  }) async {
    final data = await _send('POST', _uri('${ApiConfig.authEndpoint}/register'), body: {
      'fullName': fullName.trim(),
      'email': email.trim(),
      'password': password,
      'confirmPassword': confirmPassword,
      'role': role,
      if (referralCode != null && referralCode.trim().isNotEmpty)
        'referralCode': referralCode.trim(),
    });
    return Map<String, dynamic>.from(data as Map);
  }

  Future<Map<String, dynamic>> login(String email, String password) async {
    final data = await _send('POST', _uri('${ApiConfig.authEndpoint}/login'), body: {
      'email': email.trim(),
      'password': password,
    });
    return Map<String, dynamic>.from(data as Map);
  }

  /// Returns the raw response map (in development it may contain a
  /// `devResetToken` for local testing — never in production).
  Future<Map<String, dynamic>> forgotPassword(String email) async {
    final data = await _send('POST', _uri('${ApiConfig.authEndpoint}/forgot-password'),
        body: {'email': email.trim()});
    return data is Map ? Map<String, dynamic>.from(data) : {};
  }

  Future<Map<String, dynamic>> resetPassword(
      String token, String password, String confirmPassword) async {
    final data = await _send('POST', _uri('${ApiConfig.authEndpoint}/reset-password'), body: {
      'token': token.trim(),
      'password': password,
      'confirmPassword': confirmPassword,
    });
    return Map<String, dynamic>.from(data as Map);
  }

  // ---------------------------------------------------------------------------
  // Profile & addresses
  // ---------------------------------------------------------------------------

  Future<User> fetchProfile(String token) async {
    final data = await _send('GET', _uri(ApiConfig.userEndpoint), token: token);
    return User.fromJson(Map<String, dynamic>.from(data as Map));
  }

  Future<User> updateProfile(String token, {String? fullName, String? profilePicUrl}) async {
    final data = await _send('PUT', _uri(ApiConfig.userEndpoint), token: token, body: {
      if (fullName != null) 'fullName': fullName,
      if (profilePicUrl != null) 'profilePicUrl': profilePicUrl,
    });
    return User.fromJson(Map<String, dynamic>.from(data as Map));
  }

  Future<void> changePassword(
      String token, String currentPassword, String newPassword, String confirmPassword) async {
    await _send('PUT', _uri('${ApiConfig.userEndpoint}/password'), token: token, body: {
      'currentPassword': currentPassword,
      'newPassword': newPassword,
      'confirmPassword': confirmPassword,
    });
  }

  Future<Address> addAddress(String token, Address address) async {
    final data = await _send('POST', _uri('${ApiConfig.userEndpoint}/addresses'),
        token: token, body: address.toJson());
    return Address.fromJson(Map<String, dynamic>.from(data as Map));
  }

  Future<void> deleteAddress(String token, String addressId) async {
    await _send('DELETE', _uri('${ApiConfig.userEndpoint}/addresses/$addressId'),
        token: token);
  }

  // ---------------------------------------------------------------------------
  // Products & categories
  // ---------------------------------------------------------------------------

  List<Product> _parseProductList(dynamic data) {
    final List<dynamic> list;
    if (data is List) {
      list = data;
    } else if (data is Map && data['products'] is List) {
      list = data['products'] as List<dynamic>;
    } else {
      return const [];
    }
    return list
        .whereType<Map<String, dynamic>>()
        .map(Product.fromJson)
        .toList();
  }

  Future<List<Product>> fetchProducts({
    String? category,
    String? search,
    String? sort,
    bool? featured,
    String? store,
  }) async {
    if (_backendTemporarilyUnavailable()) {
      final demo = _filterDemo(_demoProducts(), category, search, sort)
          .where((p) => featured != true || p.isFeatured)
          .toList();
      return store == null ? demo : const [];
    }
    try {
      final query = <String, String>{
        if (category != null && category != 'All') 'category': category,
        if (search != null && search.isNotEmpty) 'search': search,
        if (sort != null) 'sort': sort,
        if (featured == true) 'featured': 'true',
        if (store != null) 'store': store,
      };
      final data = await _send('GET', _uri(ApiConfig.productsEndpoint, query));
      final products = _parseProductList(data);
      _logThrottled('products:success', 'Fetched ${products.length} products');
      return products;
    } on ApiException {
      rethrow;
    } catch (e) {
      _logThrottled('request:products', 'Request issue (products): $e');
      return _filterDemo(_demoProducts(), category, search, sort);
    }
  }

  Future<List<Product>> fetchDailyDeals({String? category}) async {
    if (_backendTemporarilyUnavailable()) {
      return _demoProducts().where((p) => p.hasDiscount).toList();
    }
    try {
      final query = <String, String>{
        'dailyDeals': 'true',
        if (category != null && category.isNotEmpty && category != 'All')
          'category': category,
      };
      final data = await _send('GET', _uri(ApiConfig.productsEndpoint, query));
      return _parseProductList(data);
    } on ApiException {
      rethrow;
    } catch (e) {
      _logThrottled('request:dailyDeals', 'Request issue (dailyDeals): $e');
      return _demoProducts().where((p) => p.hasDiscount).toList();
    }
  }

  Future<Product?> fetchProductById(String id) async {
    final data = await _send('GET', _uri('${ApiConfig.productsEndpoint}/$id'));
    if (data is Map) return Product.fromJson(Map<String, dynamic>.from(data));
    return null;
  }

  Future<List<String>> fetchCategories() async {
    try {
      final infos = await fetchCategoryInfos();
      final names = infos.map((c) => c['name']?.toString() ?? '').where((n) => n.isNotEmpty).toList()
        ..sort();
      if (names.isNotEmpty) return ['All', ...names];
    } catch (_) {
      // fall through to deriving from products
    }
    try {
      final products = await fetchProducts();
      final categories = <String>{};
      for (final product in products) {
        if (product.category.isNotEmpty) categories.add(product.category);
      }
      final list = categories.toList()..sort();
      return ['All', ...list];
    } catch (_) {
      return ['All'];
    }
  }

  /// Rich category data: [{id, name, slug, icon, productCount}]
  Future<List<Map<String, dynamic>>> fetchCategoryInfos() async {
    final data = await _send('GET', _uri(ApiConfig.categoriesEndpoint));
    if (data is List) {
      return data.whereType<Map<String, dynamic>>().toList();
    }
    return const [];
  }

  Future<void> createCategory(String token, String name) async {
    await _send('POST', _uri(ApiConfig.categoriesEndpoint),
        token: token, body: {'name': name});
  }

  Future<bool> createProduct(Product product, String token) async {
    try {
      await _send('POST', _uri(ApiConfig.productsEndpoint),
          body: product.toJson(), token: token);
      return true;
    } catch (e) {
      _logThrottled('request:createProduct', 'Request issue (createProduct): $e');
      return false;
    }
  }

  Future<bool> updateProduct(String productId, Product product, String token) async {
    try {
      await _send('PUT', _uri('${ApiConfig.productsEndpoint}/$productId'),
          body: product.toJson(), token: token);
      return true;
    } catch (e) {
      _logThrottled('request:updateProduct', 'Request issue (updateProduct): $e');
      return false;
    }
  }

  Future<bool> deleteProduct(String productId, String token) async {
    try {
      await _send('DELETE', _uri('${ApiConfig.productsEndpoint}/$productId'),
          token: token);
      return true;
    } catch (e) {
      _logThrottled('request:deleteProduct', 'Request issue (deleteProduct): $e');
      return false;
    }
  }

  // ---------------------------------------------------------------------------
  // Reviews
  // ---------------------------------------------------------------------------

  Future<List<Review>> fetchReviews(String productId) async {
    final data = await _send(
        'GET', _uri('${ApiConfig.productsEndpoint}/$productId/reviews'));
    if (data is List) {
      return data.whereType<Map<String, dynamic>>().map(Review.fromJson).toList();
    }
    return const [];
  }

  Future<Review> submitReview(
      String productId, int rating, String comment, String token) async {
    final data = await _send(
      'POST',
      _uri('${ApiConfig.productsEndpoint}/$productId/reviews'),
      token: token,
      body: {'rating': rating, 'comment': comment},
    );
    return Review.fromJson(Map<String, dynamic>.from(data as Map));
  }

  Future<void> deleteReview(String productId, String reviewId, String token) async {
    await _send('DELETE',
        _uri('${ApiConfig.productsEndpoint}/$productId/reviews/$reviewId'),
        token: token);
  }

  // ---------------------------------------------------------------------------
  // Orders
  // ---------------------------------------------------------------------------

  Future<ShopOrder> createOrder({
    required String token,
    required List<Map<String, dynamic>> items,
    Address? shippingAddress,
    String? addressId,
    required String paymentMethod,
    String? couponCode,
    int loyaltyPointsRedeemed = 0,
  }) async {
    final data = await _send('POST', _uri(ApiConfig.ordersEndpoint), token: token, body: {
      'items': items,
      if (shippingAddress != null) 'shippingAddress': shippingAddress.toJson(),
      if (addressId != null) 'addressId': addressId,
      'paymentMethod': paymentMethod,
      if (couponCode != null && couponCode.isNotEmpty) 'couponCode': couponCode,
      if (loyaltyPointsRedeemed > 0) 'loyaltyPointsRedeemed': loyaltyPointsRedeemed,
    });
    final map = Map<String, dynamic>.from(data as Map);
    final orderJson = (map['order'] as Map<String, dynamic>?) ?? map;
    return ShopOrder.fromJson(orderJson);
  }

  /// Orders for the signed-in user (or all orders for supplier/admin tokens).
  Future<List<ShopOrder>> fetchMyOrders(String token) async {
    final data = await _send('GET', _uri(ApiConfig.ordersEndpoint), token: token);
    if (data is List) {
      return data.whereType<Map<String, dynamic>>().map(ShopOrder.fromJson).toList();
    }
    return const [];
  }

  Future<ShopOrder> fetchOrderById(String id, String token) async {
    final data = await _send('GET', _uri('${ApiConfig.ordersEndpoint}/$id'), token: token);
    return ShopOrder.fromJson(Map<String, dynamic>.from(data as Map));
  }

  Future<ShopOrder> updateOrderStatus(
      String id, String status, String token, {String? trackingNumber}) async {
    final data = await _send(
      'PATCH',
      _uri('${ApiConfig.ordersEndpoint}/$id/status'),
      token: token,
      body: {
        'status': status,
        if (trackingNumber != null) 'trackingNumber': trackingNumber,
      },
    );
    return ShopOrder.fromJson(Map<String, dynamic>.from(data as Map));
  }

  // ---------------------------------------------------------------------------
  // Coupons & payments
  // ---------------------------------------------------------------------------

  /// Returns the discount amount the server computes for [subtotal].
  Future<double> quoteCoupon(String token, String code, double subtotal) async {
    final data = await _send('POST', _uri('${ApiConfig.baseUrl}/coupons/quote'),
        token: token, body: {'code': code, 'subtotal': subtotal});
    final map = Map<String, dynamic>.from(data as Map);
    return (map['discountAmount'] as num?)?.toDouble() ?? 0;
  }

  /// Shopper-facing active offers: [{code, description, discountPercent, minSubtotal, expiresAt}]
  Future<List<Map<String, dynamic>>> fetchActiveCoupons(String token) async {
    final data = await _send('GET', _uri('${ApiConfig.baseUrl}/coupons/active'),
        token: token);
    if (data is List) {
      return data.whereType<Map<String, dynamic>>().toList();
    }
    return const [];
  }

  Future<Map<String, dynamic>> fetchPaymentMethods() async {
    final data = await _send('GET', _uri('${ApiConfig.baseUrl}/payments/methods'));
    return Map<String, dynamic>.from(data as Map);
  }

  Future<Map<String, dynamic>> createPaymentIntent(String token, String orderId) async {
    final data = await _send('POST', _uri('${ApiConfig.baseUrl}/payments/create-intent'),
        token: token, body: {'orderId': orderId});
    return Map<String, dynamic>.from(data as Map);
  }

  Future<void> confirmPayment(
      String token, String orderId, String paymentIntentId) async {
    await _send('POST', _uri('${ApiConfig.baseUrl}/payments/confirm'),
        token: token, body: {'orderId': orderId, 'paymentIntentId': paymentIntentId});
  }

  // ---------------------------------------------------------------------------
  // Q&A, notifications, settings, transactions, Paynow, admin, account
  // ---------------------------------------------------------------------------

  Future<List<ProductQuestion>> fetchQuestions(String productId) async {
    final data = await _send(
        'GET', _uri('${ApiConfig.productsEndpoint}/$productId/questions'));
    if (data is List) {
      return data.whereType<Map<String, dynamic>>().map(ProductQuestion.fromJson).toList();
    }
    return const [];
  }

  Future<ProductQuestion> askQuestion(
      String productId, String question, String token) async {
    final data = await _send(
      'POST',
      _uri('${ApiConfig.productsEndpoint}/$productId/questions'),
      token: token,
      body: {'question': question},
    );
    return ProductQuestion.fromJson(Map<String, dynamic>.from(data as Map));
  }

  Future<ProductQuestion> answerQuestion(
      String productId, String questionId, String answer, String token) async {
    final data = await _send(
      'PATCH',
      _uri('${ApiConfig.productsEndpoint}/$productId/questions/$questionId'),
      token: token,
      body: {'answer': answer},
    );
    return ProductQuestion.fromJson(Map<String, dynamic>.from(data as Map));
  }

  Future<ShopOrder> cancelOrder(String orderId, String token) async {
    final data = await _send('POST',
        _uri('${ApiConfig.ordersEndpoint}/$orderId/cancel'),
        token: token, body: {});
    return ShopOrder.fromJson(Map<String, dynamic>.from(data as Map));
  }

  Future<List<AppNotification>> fetchNotifications(String token) async {
    final data = await _send('GET', _uri('${ApiConfig.baseUrl}/notifications'),
        token: token);
    if (data is List) {
      return data.whereType<Map<String, dynamic>>().map(AppNotification.fromJson).toList();
    }
    return const [];
  }

  Future<void> markNotificationRead(String id, String token) async {
    await _send('PATCH', _uri('${ApiConfig.baseUrl}/notifications/$id/read'),
        token: token, body: {});
  }

  Future<void> markAllNotificationsRead(String token) async {
    await _send('PATCH', _uri('${ApiConfig.baseUrl}/notifications/read-all'),
        token: token, body: {});
  }

  Future<void> broadcastNotification(
      String token, String title, String body) async {
    await _send('POST', _uri('${ApiConfig.baseUrl}/notifications/broadcast'),
        token: token, body: {'title': title, 'body': body});
  }

  Future<StoreSettings> fetchSettings() async {
    final data = await _send('GET', _uri('${ApiConfig.baseUrl}/settings'));
    return StoreSettings.fromJson(Map<String, dynamic>.from(data as Map));
  }

  Future<StoreSettings> updateSettings(
      String token, StoreSettings settings) async {
    final data = await _send('PATCH', _uri('${ApiConfig.baseUrl}/settings'),
        token: token, body: settings.toJson());
    return StoreSettings.fromJson(Map<String, dynamic>.from(data as Map));
  }

  Future<List<PaymentTransaction>> fetchTransactions(String token,
      {bool all = false}) async {
    final data = await _send(
      'GET',
      _uri('${ApiConfig.baseUrl}/payments/transactions',
          {if (all) 'all': 'true'}),
      token: token,
    );
    if (data is List) {
      return data
          .whereType<Map<String, dynamic>>()
          .map(PaymentTransaction.fromJson)
          .toList();
    }
    return const [];
  }

  Future<Map<String, dynamic>> initiatePaynow(
      String token, String orderId, String method) async {
    final data = await _send(
      'POST',
      _uri('${ApiConfig.baseUrl}/payments/paynow/initiate'),
      token: token,
      body: {'orderId': orderId, 'method': method},
    );
    return Map<String, dynamic>.from(data as Map);
  }

  Future<Map<String, dynamic>> pollPaynow(String token, String orderId) async {
    final data = await _send(
      'POST',
      _uri('${ApiConfig.baseUrl}/payments/paynow/poll'),
      token: token,
      body: {'orderId': orderId},
    );
    return Map<String, dynamic>.from(data as Map);
  }

  Future<void> refundOrder(String orderId, String token) async {
    await _send('POST', _uri('${ApiConfig.baseUrl}/payments/$orderId/refund'),
        token: token, body: {});
  }

  Future<User> uploadAvatar(String token, List<int> bytes, String filename) async {
    final request = http.MultipartRequest(
      'POST',
      Uri.parse('${ApiConfig.userEndpoint}/avatar'),
    );
    request.headers['Authorization'] = 'Bearer $token';
    request.files.add(http.MultipartFile.fromBytes('image', bytes, filename: filename));
    final streamed = await _client.send(request).timeout(
        Duration(seconds: ApiConfig.requestTimeoutSeconds));
    final response = await http.Response.fromStream(streamed);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      dynamic decoded;
      try {
        decoded = jsonDecode(response.body);
      } catch (_) {}
      throw ApiException(_errorMessage(decoded, response.statusCode),
          statusCode: response.statusCode);
    }
    _markBackendAvailable();
    return User.fromJson(Map<String, dynamic>.from(jsonDecode(response.body) as Map));
  }

  Future<void> deleteAccount(String token, String password) async {
    await _send('DELETE', _uri('${ApiConfig.userEndpoint}/account'),
        token: token, body: {'password': password});
  }

  // Admin ---------------------------------------------------------------------

  Future<Map<String, dynamic>> fetchAdminStats(String token) async {
    final data = await _send('GET', _uri('${ApiConfig.baseUrl}/admin/stats'),
        token: token);
    return Map<String, dynamic>.from(data as Map);
  }

  Future<List<Map<String, dynamic>>> fetchAdminUsers(String token) async {
    final data = await _send('GET', _uri('${ApiConfig.baseUrl}/admin/users'),
        token: token);
    if (data is Map && data['users'] is List) {
      return (data['users'] as List).whereType<Map<String, dynamic>>().toList();
    }
    return const [];
  }

  Future<void> setUserRole(String token, String userId, String role) async {
    await _send('PATCH', _uri('${ApiConfig.baseUrl}/admin/users/$userId/role'),
        token: token, body: {'role': role});
  }

  Future<List<Map<String, dynamic>>> fetchAdminReviews(String token) async {
    final data = await _send('GET', _uri('${ApiConfig.baseUrl}/admin/reviews'),
        token: token);
    if (data is List) return data.whereType<Map<String, dynamic>>().toList();
    return const [];
  }

  Future<void> deleteAdminReview(String token, String reviewId) async {
    await _send('DELETE', _uri('${ApiConfig.baseUrl}/admin/reviews/$reviewId'),
        token: token);
  }

  Future<List<Map<String, dynamic>>> fetchAuditLog(String token) async {
    final data = await _send('GET', _uri('${ApiConfig.baseUrl}/admin/audit'),
        token: token);
    if (data is List) return data.whereType<Map<String, dynamic>>().toList();
    return const [];
  }

  Future<void> createCoupon(
    String token, {
    required String code,
    required double discountPercent,
    String description = '',
    double minSubtotal = 0,
  }) async {
    await _send('POST', _uri('${ApiConfig.baseUrl}/coupons'),
        token: token,
        body: {
          'code': code,
          'discountPercent': discountPercent,
          'description': description,
          'minSubtotal': minSubtotal,
        });
  }


  // ---------------------------------------------------------------------------
  // Marketplace: stores, seller console, deliveries, support
  // ---------------------------------------------------------------------------

  Future<Map<String, dynamic>> _multipart(
    String method,
    String url,
    String token,
    Map<String, String> fields, {
    List<int>? imageBytes,
    String? filename,
  }) async {
    final request = http.MultipartRequest(method, Uri.parse(url));
    request.headers['Authorization'] = 'Bearer $token';
    request.fields.addAll(fields);
    if (imageBytes != null) {
      request.files.add(http.MultipartFile.fromBytes('image', imageBytes,
          filename: filename ?? 'image.png'));
    }
    final streamed = await _client.send(request).timeout(
        Duration(seconds: ApiConfig.requestTimeoutSeconds));
    final response = await http.Response.fromStream(streamed);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      dynamic decoded;
      try {
        decoded = jsonDecode(response.body);
      } catch (_) {}
      throw ApiException(_errorMessage(decoded, response.statusCode),
          statusCode: response.statusCode);
    }
    _markBackendAvailable();
    if (response.body.isEmpty) return {};
    return Map<String, dynamic>.from(jsonDecode(response.body) as Map);
  }

  Future<List<StoreProfile>> fetchStores() async {
    final data = await _send('GET', _uri('${ApiConfig.baseUrl}/stores'));
    if (data is List) {
      return data.whereType<Map<String, dynamic>>().map(StoreProfile.fromJson).toList();
    }
    return const [];
  }

  Future<StoreProfile?> fetchMyStore(String token) async {
    final data = await _send('GET', _uri('${ApiConfig.baseUrl}/stores/mine'),
        token: token);
    if (data is Map) return StoreProfile.fromJson(Map<String, dynamic>.from(data));
    return null;
  }

  Future<StoreProfile> createMyStore(String token, StoreProfile draft) async {
    final data = await _send('POST', _uri('${ApiConfig.baseUrl}/stores/mine'),
        token: token, body: draft.toJson());
    return StoreProfile.fromJson(Map<String, dynamic>.from(data as Map));
  }

  Future<StoreProfile> updateMyStore(String token, StoreProfile draft) async {
    final data = await _send('PUT', _uri('${ApiConfig.baseUrl}/stores/mine'),
        token: token, body: draft.toJson());
    return StoreProfile.fromJson(Map<String, dynamic>.from(data as Map));
  }

  Future<StoreProfile> uploadStoreLogo(
      String token, List<int> bytes, String filename) async {
    final data = await _multipart(
        'POST', '${ApiConfig.baseUrl}/stores/mine/logo', token, {},
        imageBytes: bytes, filename: filename);
    return StoreProfile.fromJson(data);
  }

  Future<List<SellerOrder>> fetchSellerOrders(String token, {String? status}) async {
    final data = await _send(
      'GET',
      _uri('${ApiConfig.baseUrl}/seller/orders',
          {if (status != null) 'status': status}),
      token: token,
    );
    if (data is List) {
      return data.whereType<Map<String, dynamic>>().map(SellerOrder.fromJson).toList();
    }
    return const [];
  }

  Future<SellerOrder> updateSellerOrderStatus(
      String token, String sellerOrderId, String status,
      {String? trackingNumber}) async {
    final data = await _send(
      'PATCH',
      _uri('${ApiConfig.baseUrl}/seller/orders/$sellerOrderId/status'),
      token: token,
      body: {
        'status': status,
        if (trackingNumber != null) 'trackingNumber': trackingNumber,
      },
    );
    return SellerOrder.fromJson(Map<String, dynamic>.from(data as Map));
  }

  Future<Map<String, dynamic>> fetchSellerStats(String token) async {
    final data = await _send('GET', _uri('${ApiConfig.baseUrl}/seller/stats'),
        token: token);
    return Map<String, dynamic>.from(data as Map);
  }

  Future<SellerWallet> fetchSellerWallet(String token) async {
    final data = await _send('GET', _uri('${ApiConfig.baseUrl}/seller/wallet'),
        token: token);
    return SellerWallet.fromJson(Map<String, dynamic>.from(data as Map));
  }

  Future<List<Payout>> fetchMyPayouts(String token) async {
    final data = await _send('GET', _uri('${ApiConfig.baseUrl}/seller/payouts'),
        token: token);
    if (data is List) {
      return data.whereType<Map<String, dynamic>>().map(Payout.fromJson).toList();
    }
    return const [];
  }

  Future<Payout> requestPayout(String token, double amount, String method) async {
    final data = await _send('POST', _uri('${ApiConfig.baseUrl}/seller/payouts'),
        token: token, body: {'amount': amount, 'method': method});
    return Payout.fromJson(Map<String, dynamic>.from(data as Map));
  }

  Future<bool> createProductWithImage(
    String token,
    Product product, {
    List<int>? imageBytes,
    String? filename,
  }) async {
    try {
      await _multipart('POST', ApiConfig.productsEndpoint, token, {
        'name': product.name,
        'description': product.description,
        'price': product.price.toString(),
        if (product.originalPrice != null)
          'originalPrice': product.originalPrice.toString(),
        'category': product.category,
        'stock': product.stock.toString(),
        'specifications': jsonEncode(product.specifications),
        'variants': jsonEncode(
            product.variants.map((v) => v.toJson()).toList()),
      }, imageBytes: imageBytes, filename: filename);
      return true;
    } catch (e) {
      _logThrottled('request:createProduct', 'Request issue (createProduct): $e');
      return false;
    }
  }

  Future<List<Map<String, dynamic>>> fetchDeliveries(String token) async {
    final data = await _send('GET', _uri('${ApiConfig.baseUrl}/deliveries'),
        token: token);
    if (data is List) return data.whereType<Map<String, dynamic>>().toList();
    return const [];
  }

  Future<void> updateDeliveryStatus(
      String token, String deliveryId, String status) async {
    await _send('PATCH',
        _uri('${ApiConfig.baseUrl}/deliveries/$deliveryId/status'),
        token: token, body: {'status': status});
  }

  Future<List<SupportTicket>> fetchSupportTickets(String token) async {
    final data = await _send('GET', _uri('${ApiConfig.baseUrl}/support'),
        token: token);
    if (data is List) {
      return data.whereType<Map<String, dynamic>>().map(SupportTicket.fromJson).toList();
    }
    return const [];
  }

  Future<SupportTicket> createSupportTicket(
    String token, {
    required String subject,
    required String message,
    String category = 'other',
  }) async {
    final data = await _send('POST', _uri('${ApiConfig.baseUrl}/support'),
        token: token,
        body: {'subject': subject, 'message': message, 'category': category});
    return SupportTicket.fromJson(Map<String, dynamic>.from(data as Map));
  }

  Future<SupportTicket> replySupportTicket(
      String token, String ticketId, String message) async {
    final data = await _send(
        'POST', _uri('${ApiConfig.baseUrl}/support/$ticketId/replies'),
        token: token, body: {'message': message});
    return SupportTicket.fromJson(Map<String, dynamic>.from(data as Map));
  }

  // ---------------------------------------------------------------------------
  // Legacy marketplace endpoints (suppliers / RFQs / messages / contact)
  // ---------------------------------------------------------------------------

  Future<List<Map<String, dynamic>>> _fetchMapList(String url, {String? token}) async {
    try {
      final data = await _send('GET', _uri(url), token: token);
      if (data is List) {
        return data.whereType<Map<String, dynamic>>().toList();
      }
    } catch (e) {
      _logThrottled('request:$url', 'Request issue ($url): $e');
    }
    return const [];
  }

  Future<List<Map<String, dynamic>>> fetchSuppliers() =>
      _fetchMapList(ApiConfig.suppliersEndpoint);

  Future<List<Map<String, dynamic>>> fetchRfqs({String? token}) =>
      _fetchMapList(ApiConfig.rfqEndpoint, token: token);

  /// Raw order maps for the staff dashboards.
  Future<List<Map<String, dynamic>>> fetchOrders({String? token}) =>
      _fetchMapList(ApiConfig.ordersEndpoint, token: token);

  Future<List<Map<String, dynamic>>> fetchMessages({String? token}) =>
      _fetchMapList(ApiConfig.messagesEndpoint, token: token);

  Future<bool> _submitBool(String url, Map<String, dynamic> payload, {String? token}) async {
    try {
      await _send('POST', _uri(url), body: payload, token: token);
      return true;
    } catch (e) {
      _logThrottled('request:$url', 'Request issue ($url): $e');
      return false;
    }
  }

  Future<bool> submitContact(Map<String, dynamic> payload) =>
      _submitBool(ApiConfig.contactEndpoint, payload);

  Future<bool> submitRfq(Map<String, dynamic> payload) =>
      _submitBool(ApiConfig.rfqEndpoint, payload);

  Future<bool> sendMessage(Map<String, dynamic> payload, {String? token}) =>
      _submitBool(ApiConfig.messagesEndpoint, payload, token: token);
}
