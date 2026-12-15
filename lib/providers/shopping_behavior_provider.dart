import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/product.dart';

class ShoppingBehaviorProvider extends ChangeNotifier {
  static const String _wishlistKey = 'shop_wishlist_ids';
  static const String _recentlyViewedKey = 'shop_recently_viewed_ids';
  static const String _compareKey = 'shop_compare_ids';
  static const String _wishlistSnapshotKey = 'shop_wishlist_snapshots';

  Set<String>? _wishlistIds = <String>{};
  List<String>? _recentlyViewedIds = <String>[];
  Set<String>? _compareIds = <String>{};
  Map<String, Map<String, dynamic>> _wishlistSnapshots = {};

  bool _isLoaded = false;

  void _ensureCollections() {
    _wishlistIds ??= <String>{};
    _recentlyViewedIds ??= <String>[];
    _compareIds ??= <String>{};
  }

  bool get isLoaded => _isLoaded;
  Set<String> get wishlistIds {
    _ensureCollections();
    return Set<String>.unmodifiable(_wishlistIds!);
  }

  List<String> get recentlyViewedIds {
    _ensureCollections();
    return List<String>.unmodifiable(_recentlyViewedIds!);
  }

  Set<String> get compareIds {
    _ensureCollections();
    return Set<String>.unmodifiable(_compareIds!);
  }

  /// Price/stock captured when each product was wishlisted — powers
  /// price-drop and back-in-stock alerts in the notification centre.
  Map<String, Map<String, dynamic>> get wishlistSnapshots =>
      Map.unmodifiable(_wishlistSnapshots);

  Future<void> loadState() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final wishlistRaw = prefs.getString(_wishlistKey);
      final viewedRaw = prefs.getString(_recentlyViewedKey);
      final compareRaw = prefs.getString(_compareKey);
      _ensureCollections();

      if (wishlistRaw != null && wishlistRaw.isNotEmpty) {
        final decoded = jsonDecode(wishlistRaw);
        if (decoded is List) {
          _wishlistIds!
            ..clear()
            ..addAll(decoded.map((e) => e?.toString()).whereType<String>());
        }
      }

      if (viewedRaw != null && viewedRaw.isNotEmpty) {
        final decoded = jsonDecode(viewedRaw);
        if (decoded is List) {
          _recentlyViewedIds!
            ..clear()
            ..addAll(decoded.map((e) => e?.toString()).whereType<String>());
        }
      }

      if (compareRaw != null && compareRaw.isNotEmpty) {
        final decoded = jsonDecode(compareRaw);
        if (decoded is List) {
          _compareIds!
            ..clear()
            ..addAll(decoded.map((e) => e?.toString()).whereType<String>());
        }
      }

      final snapshotRaw = prefs.getString(_wishlistSnapshotKey);
      if (snapshotRaw != null && snapshotRaw.isNotEmpty) {
        final decoded = jsonDecode(snapshotRaw);
        if (decoded is Map<String, dynamic>) {
          _wishlistSnapshots = decoded.map(
            (k, v) => MapEntry(k, Map<String, dynamic>.from(v as Map)),
          );
        }
      }
    } catch (e) {
      debugPrint('Failed to load shopping behavior: $e');
    } finally {
      _isLoaded = true;
      notifyListeners();
    }
  }

  bool isWishlisted(String productId) {
    _ensureCollections();
    return _wishlistIds!.contains(productId);
  }

  bool isCompared(String productId) {
    _ensureCollections();
    return _compareIds!.contains(productId);
  }

  Future<void> toggleWishlist(Product product) async {
    _ensureCollections();
    if (_wishlistIds!.contains(product.id)) {
      _wishlistIds!.remove(product.id);
      _wishlistSnapshots.remove(product.id);
    } else {
      _wishlistIds!.add(product.id);
      _wishlistSnapshots[product.id] = {
        'price': product.price,
        'stock': product.stock,
      };
    }
    await _persist();
    notifyListeners();
  }

  Future<void> removeWishlistIds(Iterable<String> ids) async {
    _ensureCollections();
    var changed = false;
    for (final id in ids) {
      if (_wishlistIds!.remove(id)) {
        changed = true;
      }
      _wishlistSnapshots.remove(id);
    }
    if (!changed) return;
    await _persist();
    notifyListeners();
  }

  Future<bool> toggleCompare(Product product, {int maxItems = 4}) async {
    _ensureCollections();
    if (_compareIds!.contains(product.id)) {
      _compareIds!.remove(product.id);
      await _persist();
      notifyListeners();
      return true;
    }

    if (_compareIds!.length >= maxItems) {
      return false;
    }

    _compareIds!.add(product.id);
    await _persist();
    notifyListeners();
    return true;
  }

  Future<int> addToCompareIds(Iterable<String> ids, {int maxItems = 4}) async {
    _ensureCollections();
    var added = 0;
    for (final id in ids) {
      if (_compareIds!.length >= maxItems) break;
      if (_compareIds!.add(id)) {
        added += 1;
      }
    }

    if (added > 0) {
      await _persist();
      notifyListeners();
    }

    return added;
  }

  Future<void> removeFromCompare(String productId) async {
    _ensureCollections();
    if (!_compareIds!.remove(productId)) return;
    await _persist();
    notifyListeners();
  }

  Future<void> clearCompare() async {
    _ensureCollections();
    if (_compareIds!.isEmpty) return;
    _compareIds!.clear();
    await _persist();
    notifyListeners();
  }

  Future<void> markViewed(Product product) async {
    _ensureCollections();
    _recentlyViewedIds!.remove(product.id);
    _recentlyViewedIds!.insert(0, product.id);

    if (_recentlyViewedIds!.length > 25) {
      _recentlyViewedIds!.removeRange(25, _recentlyViewedIds!.length);
    }

    await _persist();
    notifyListeners();
  }

  List<Product> resolveRecentlyViewedProducts(List<Product> products, {int limit = 10}) {
    _ensureCollections();
    final productById = {for (final p in products) p.id: p};
    final resolved = <Product>[];

    for (final id in _recentlyViewedIds!) {
      final product = productById[id];
      if (product != null) {
        resolved.add(product);
      }
      if (resolved.length >= limit) break;
    }

    return resolved;
  }

  List<Product> recommendedProducts(List<Product> products, {int limit = 8}) {
    _ensureCollections();
    if (products.isEmpty) return const [];

    final byId = {for (final p in products) p.id: p};

    final preferredCategories = <String, int>{};
    final preferredPriceBands = <String, int>{};
    int dealAffinity = 0;

    String bandForPrice(double price) {
      if (price < 25) return 'under25';
      if (price <= 100) return '25to100';
      if (price <= 500) return '100to500';
      return 'above500';
    }

    for (final id in _recentlyViewedIds!.take(12)) {
      final p = byId[id];
      if (p == null) continue;
      final c = p.category.toLowerCase().trim();
      preferredCategories[c] = (preferredCategories[c] ?? 0) + 3;
      final b = bandForPrice(p.price);
      preferredPriceBands[b] = (preferredPriceBands[b] ?? 0) + 2;
      if ((p.discountPercent ?? 0) > 0 || p.isDeal) {
        dealAffinity += 1;
      }
    }

    for (final id in _wishlistIds!) {
      final p = byId[id];
      if (p == null) continue;
      final c = p.category.toLowerCase().trim();
      preferredCategories[c] = (preferredCategories[c] ?? 0) + 2;
      final b = bandForPrice(p.price);
      preferredPriceBands[b] = (preferredPriceBands[b] ?? 0) + 1;
      if ((p.discountPercent ?? 0) > 0 || p.isDeal) {
        dealAffinity += 1;
      }
    }

    final candidates = <Product>[];
    for (final p in products) {
      if (_recentlyViewedIds!.contains(p.id)) continue;
      candidates.add(p);
    }

    candidates.sort((a, b) {
      final aCat = preferredCategories[a.category.toLowerCase().trim()] ?? 0;
      final bCat = preferredCategories[b.category.toLowerCase().trim()] ?? 0;
      if (aCat != bCat) return bCat.compareTo(aCat);

      final aBand = preferredPriceBands[bandForPrice(a.price)] ?? 0;
      final bBand = preferredPriceBands[bandForPrice(b.price)] ?? 0;
      if (aBand != bBand) return bBand.compareTo(aBand);

      final aDealFit = ((a.discountPercent ?? 0) > 0 || a.isDeal) ? dealAffinity : 0;
      final bDealFit = ((b.discountPercent ?? 0) > 0 || b.isDeal) ? dealAffinity : 0;
      if (aDealFit != bDealFit) return bDealFit.compareTo(aDealFit);

      final aDiscount = a.discountPercent ?? 0;
      final bDiscount = b.discountPercent ?? 0;
      if (aDiscount != bDiscount) return bDiscount.compareTo(aDiscount);

      return a.price.compareTo(b.price);
    });

    return candidates.take(limit).toList();
  }

  List<Product> similarProducts({
    required Product base,
    required List<Product> products,
    int limit = 6,
  }) {
    final baseCategory = base.category.toLowerCase().trim();
    final basePrice = base.price;

    final candidates = products.where((p) => p.id != base.id).toList();
    candidates.sort((a, b) {
      int score(Product p) {
        int value = 0;
        if (p.category.toLowerCase().trim() == baseCategory) value += 6;
        final priceGap = (p.price - basePrice).abs();
        if (priceGap <= 20) {
          value += 5;
        } else if (priceGap <= 75) {
          value += 3;
        } else if (priceGap <= 150) {
          value += 1;
        }
        if ((p.discountPercent ?? 0) > 0 || p.isDeal) value += 2;
        return value;
      }

      final diff = score(b).compareTo(score(a));
      if (diff != 0) return diff;
      return a.price.compareTo(b.price);
    });

    return candidates.take(limit).toList();
  }

  Future<void> _persist() async {
    try {
      _ensureCollections();
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_wishlistKey, jsonEncode(_wishlistIds!.toList()));
      await prefs.setString(_recentlyViewedKey, jsonEncode(_recentlyViewedIds!));
      await prefs.setString(_compareKey, jsonEncode(_compareIds!.toList()));
      await prefs.setString(_wishlistSnapshotKey, jsonEncode(_wishlistSnapshots));
    } catch (e) {
      debugPrint('Failed to persist shopping behavior: $e');
    }
  }
}
