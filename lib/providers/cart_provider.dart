import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/product.dart';

/// Shopping cart with on-device persistence (survives app restarts).
/// Prices kept here are display-only — the backend re-prices at checkout.
class CartProvider extends ChangeNotifier {
  static const String _storageKey = 'cart_items_v1';

  final Map<String, Map<String, dynamic>> _items = {};

  Map<String, Map<String, dynamic>> get items => _items;

  /// Number of distinct product lines.
  int get lineCount => _items.length;

  /// Total number of units (used for the badge).
  int get itemCount =>
      _items.values.fold(0, (sum, item) => sum + ((item['quantity'] as int?) ?? 1));

  double get totalPrice {
    double total = 0.0;
    _items.forEach((_, item) {
      final product = item['product'] as Product;
      total += product.price * ((item['quantity'] as int?) ?? 1);
    });
    return total;
  }

  /// Canonical cart-line key: product id + sorted variant selection.
  static String lineKey(String productId, [Map<String, String> variant = const {}]) {
    if (variant.isEmpty) return productId;
    final entries = variant.entries.toList()
      ..sort((a, b) => a.key.compareTo(b.key));
    final signature = entries.map((e) => '${e.key}:${e.value}').join('|');
    return '$productId#$signature';
  }

  static Map<String, String> _variantOf(Map<String, dynamic> item) {
    final raw = item['variant'];
    if (raw is Map) {
      return raw.map((k, v) => MapEntry(k.toString(), v.toString()));
    }
    return const {};
  }

  /// Variant selection stored on a cart line ({} when none).
  Map<String, String> variantOf(String key) => _variantOf(_items[key] ?? const {});

  int quantityOf(String productId, {Map<String, String> variant = const {}}) =>
      (_items[lineKey(productId, variant)]?['quantity'] as int?) ?? 0;

  Future<void> loadCart() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_storageKey);
      if (raw == null || raw.isEmpty) return;
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        decoded.forEach((key, value) {
          if (value is Map<String, dynamic> && value['product'] is Map) {
            _items[key] = {
              'product': Product.fromJson(
                  Map<String, dynamic>.from(value['product'] as Map)),
              'quantity': (value['quantity'] as num?)?.toInt() ?? 1,
              'variant': (value['variant'] is Map)
                  ? Map<String, dynamic>.from(value['variant'] as Map)
                      .map((k, v) => MapEntry(k, v.toString()))
                  : <String, String>{},
            };
          }
        });
      }
      notifyListeners();
    } catch (e) {
      debugPrint('Failed to load cart: $e');
    }
  }

  Future<void> _persist() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final serialized = _items.map(
        (key, value) => MapEntry(key, {
          'product': (value['product'] as Product).toJson(),
          'quantity': value['quantity'],
          'variant': value['variant'] ?? <String, String>{},
        }),
      );
      await prefs.setString(_storageKey, jsonEncode(serialized));
    } catch (e) {
      debugPrint('Failed to persist cart: $e');
    }
  }

  void addItem(Product product,
      {int quantity = 1, Map<String, String> variant = const {}}) {
    if (product.id.isEmpty) return;
    final key = lineKey(product.id, variant);
    if (_items.containsKey(key)) {
      _items[key]!['quantity'] = ((_items[key]!['quantity'] as int?) ?? 1) + quantity;
    } else {
      _items[key] = {
        'product': product,
        'quantity': quantity,
        'variant': variant,
      };
    }
    notifyListeners();
    _persist();
  }

  void removeSingleItem(String productId) {
    final item = _items[productId];
    if (item == null) return;
    final qty = (item['quantity'] as int?) ?? 1;
    if (qty > 1) {
      item['quantity'] = qty - 1;
    } else {
      _items.remove(productId);
    }
    notifyListeners();
    _persist();
  }

  void setQuantity(String productId, int quantity) {
    if (quantity <= 0) {
      _items.remove(productId);
    } else if (_items.containsKey(productId)) {
      _items[productId]!['quantity'] = quantity;
    }
    notifyListeners();
    _persist();
  }

  void removeItem(String productId) {
    _items.remove(productId);
    notifyListeners();
    _persist();
  }

  void clearCart() {
    _items.clear();
    notifyListeners();
    _persist();
  }
}
