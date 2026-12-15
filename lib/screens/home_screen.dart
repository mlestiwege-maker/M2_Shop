import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/product.dart';
import '../providers/auth_provider.dart';
import '../providers/cart_provider.dart';
import '../providers/shopping_behavior_provider.dart';
import '../services/api_service.dart';
import '../widgets/category_product_image.dart';
import '../widgets/compare_quick_fab.dart';
import '../widgets/product_card.dart';
import '../widgets/responsive_grid.dart';
import '../widgets/state_panels.dart';
import 'buyer_dashboard_screen.dart';
import 'cart_screen.dart';
import 'contact_screen.dart';
import 'compare_screen.dart';
import 'daily_deals_screen.dart';
import 'login_screen.dart';
import 'messages_screen.dart';
import 'order_tracking_screen.dart';
import 'product_detail_screen.dart';
import 'recently_viewed_screen.dart';
import 'rfq_screen.dart';
import 'supplier_dashboard_screen.dart';
import 'suppliers_screen.dart';
import 'wishlist_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  List<Product> _allProducts = [];
  List<Product> _displayedProducts = [];
  bool _isLoading = true;
  bool _isUsingDemoData = false;

  String _searchQuery = '';
  String _selectedCategory = 'All';
  String _sortBy = 'relevance';
  bool _onlyDeals = false;
  String _priceBand = 'All Prices';

  List<String> _categories = ['All'];
  List<String> _trendingQueries = [];

  static const List<String> _sortOptions = [
    'relevance',
    'price_low',
    'price_high',
    'discount',
  ];

  static const List<String> _priceBands = [
    'All Prices',
    'Under \$25',
    '\$25 - \$100',
    '\$100 - \$500',
    'Above \$500',
  ];

  String _norm(Object? value) => (value ?? '').toString().trim();
  String _normLower(Object? value) => _norm(value).toLowerCase();

  @override
  void initState() {
    super.initState();
    _refreshProducts();
  }

  void _filterProducts() {
    setState(() {
      final filtered = _allProducts.where((product) {
        final productCategory = _normLower(product.category);
        final productName = _normLower(product.name);
        final productDescription = _normLower(product.description);
        final selectedCategory = _normLower(_selectedCategory);
        final search = _normLower(_searchQuery);

        final matchesCategory =
            _selectedCategory == 'All' ||
          productCategory == selectedCategory;
        final matchesSearch =
          productName.contains(search) || productDescription.contains(search);

        final matchesDeals = !_onlyDeals || (product.discountPercent ?? 0) > 0 || product.isDeal;

        final matchesPrice = switch (_priceBand) {
          'Under \$25' => product.price < 25,
          '\$25 - \$100' => product.price >= 25 && product.price <= 100,
          '\$100 - \$500' => product.price > 100 && product.price <= 500,
          'Above \$500' => product.price > 500,
          _ => true,
        };

        return matchesCategory && matchesSearch && matchesDeals && matchesPrice;
      }).toList();

      switch (_sortBy) {
        case 'price_low':
          filtered.sort((a, b) => a.price.compareTo(b.price));
          break;
        case 'price_high':
          filtered.sort((a, b) => b.price.compareTo(a.price));
          break;
        case 'discount':
          filtered.sort((a, b) => (b.discountPercent ?? 0).compareTo(a.discountPercent ?? 0));
          break;
        case 'relevance':
        default:
          if (_searchQuery.trim().isNotEmpty) {
            filtered.sort((a, b) {
              final query = _normLower(_searchQuery);
              final aStarts = _normLower(a.name).startsWith(query) ? 1 : 0;
              final bStarts = _normLower(b.name).startsWith(query) ? 1 : 0;
              if (aStarts != bStarts) return bStarts.compareTo(aStarts);
              return (b.discountPercent ?? 0).compareTo(a.discountPercent ?? 0);
            });
          }
          break;
      }

      _displayedProducts = filtered;
    });
  }

  Future<void> _refreshProducts() async {
    setState(() => _isLoading = true);
    final products = await ApiService.fetchProducts();
    if (!mounted) return;

    final dynamicCategories = <String>{};
    for (final p in products) {
      final c = _norm(p.category);
      if (c.isNotEmpty) dynamicCategories.add(c);
    }

    final categoryList = ['All', ...dynamicCategories.toList()..sort()];
    final selectedStillExists = categoryList.any(
      (c) => c.toLowerCase() == _selectedCategory.toLowerCase(),
    );

    final topTokens = <String, int>{};
    for (final p in products) {
      final words = _normLower(p.name)
          .replaceAll(RegExp(r'[^a-z0-9\s]'), ' ')
          .split(RegExp(r'\s+'))
          .where((w) => w.length >= 4);
      for (final w in words) {
        topTokens[w] = (topTokens[w] ?? 0) + 1;
      }
    }

    final trending = topTokens.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    setState(() {
      _allProducts = products;
      _categories = categoryList;
      _trendingQueries = trending.take(8).map((e) => _toTitle(e.key)).toList();
      _isUsingDemoData = ApiService.isDemoData(products);
      if (!selectedStillExists) {
        _selectedCategory = 'All';
      }
      _displayedProducts = List<Product>.from(_allProducts);
      _isLoading = false;
    });

    _filterProducts();
  }

  String _toTitle(String value) {
    if (value.isEmpty) return value;
    return value[0].toUpperCase() + value.substring(1).toLowerCase();
  }

  List<Product> _flashPicks() {
    final picks = List<Product>.from(_allProducts);
    picks.sort((a, b) => (b.discountPercent ?? 0).compareTo(a.discountPercent ?? 0));
    return picks.where((p) => (p.discountPercent ?? 0) > 0 || p.isDeal).take(8).toList();
  }

  Map<String, int> _categoryAffinity(ShoppingBehaviorProvider behavior) {
    final byId = {for (final p in _allProducts) p.id: p};
    final affinity = <String, int>{};

    for (final id in behavior.recentlyViewedIds.take(12)) {
      final p = byId[id];
      if (p == null) continue;
      final category = _normLower(p.category);
      affinity[category] = (affinity[category] ?? 0) + 3;
    }

    for (final id in behavior.wishlistIds) {
      final p = byId[id];
      if (p == null) continue;
      final category = _normLower(p.category);
      affinity[category] = (affinity[category] ?? 0) + 2;
    }

    return affinity;
  }

  String _recommendationReason(Product product, Map<String, int> affinity) {
    final score = affinity[_normLower(product.category)] ?? 0;
    if (score >= 6) return 'Because you love ${product.category}';
    if (score >= 3) return 'Similar to your recent views';
    if ((product.discountPercent ?? 0) >= 25) return 'Popular high-discount choice';
    return 'Trending for shoppers like you';
  }

  void _openPage(Widget page) {
    Navigator.push(context, MaterialPageRoute(builder: (_) => page));
  }

  @override
  Widget build(BuildContext context) {
    final auth = Provider.of<AuthProvider>(context);
    final behavior = Provider.of<ShoppingBehaviorProvider>(context);
    final recentlyViewed = behavior.resolveRecentlyViewedProducts(_allProducts, limit: 8);
    final recommendations = behavior.recommendedProducts(_allProducts, limit: 8);
    final affinity = _categoryAffinity(behavior);

    return Scaffold(
      backgroundColor: Theme.of(context).canvasColor,
      floatingActionButton: const CompareQuickFab(),
      appBar: AppBar(
        backgroundColor: Theme.of(context).canvasColor,
        title: const Text(
          'M2 Shop',
          style: TextStyle(color: Colors.white),
        ),
        centerTitle: true,
        actions: [
          Consumer<CartProvider>(
            builder: (context, cart, _) => Stack(
              children: [
                IconButton(
                  icon: const Icon(Icons.shopping_cart, color: Colors.white),
                  onPressed: () => _openPage(const CartScreen()),
                ),
                if (cart.itemCount > 0)
                  Positioned(
                    right: 7,
                    top: 7,
                    child: CircleAvatar(
                      radius: 10,
                      backgroundColor: Colors.red,
                      child: Text(
                        cart.itemCount.toString(),
                        style: const TextStyle(
                          fontSize: 12,
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          auth.isAuthenticated
              ? IconButton(
                  icon: const Icon(Icons.logout, color: Colors.white),
                  tooltip: 'Logout',
                  onPressed: () async {
                    final confirm = await showDialog<bool>(
                      context: context,
                      builder: (_) => AlertDialog(
                        backgroundColor: Theme.of(context).cardColor,
                        title: const Text('Logout', style: TextStyle(color: Colors.white)),
                        content: const Text(
                          'Are you sure you want to log out of M2 Shop?',
                          style: TextStyle(color: Colors.white70),
                        ),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(context, false),
                            child: const Text('Cancel'),
                          ),
                          ElevatedButton(
                            onPressed: () => Navigator.pop(context, true),
                            child: const Text('Logout'),
                          ),
                        ],
                      ),
                    );

                    if (!(confirm ?? false) || !context.mounted) return;
                    await auth.logout();
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('You are now browsing as guest.')),
                    );
                  },
                )
              : IconButton(
                  icon: const Icon(Icons.login, color: Colors.white),
                  tooltip: 'Login',
                  onPressed: () => _openPage(const LoginScreen()),
                ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _refreshProducts,
        color: Colors.deepPurpleAccent,
        child: ListView(
          children: [
            Padding(
              padding: const EdgeInsets.all(8.0),
              child: TextField(
                style: const TextStyle(color: Colors.white),
                decoration: InputDecoration(
                  hintText: 'Search products...',
                  hintStyle: const TextStyle(color: Colors.white70),
                  prefixIcon: const Icon(Icons.search, color: Colors.white),
                  filled: true,
                  fillColor: Theme.of(context).cardColor,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none,
                  ),
                ),
                onChanged: (value) {
                  _searchQuery = value;
                  _filterProducts();
                },
              ),
            ),
            SizedBox(
              height: 40,
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                itemCount: _categories.length,
                itemBuilder: (context, index) {
                  final category = _categories[index];
                  final isSelected = _selectedCategory == category;
                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    child: ChoiceChip(
                      label: Text(
                        category,
                        style: TextStyle(color: isSelected ? Colors.white : Colors.white70),
                      ),
                      selected: isSelected,
                      backgroundColor: Theme.of(context).cardColor,
                      selectedColor: Colors.deepPurpleAccent,
                      onSelected: (_) {
                        _selectedCategory = category;
                        _filterProducts();
                      },
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  FilterChip(
                    label: const Text('Deals only'),
                    selected: _onlyDeals,
                    selectedColor: Colors.deepPurpleAccent,
                    labelStyle: TextStyle(color: _onlyDeals ? Colors.white : Colors.white70),
                    backgroundColor: Theme.of(context).cardColor,
                    onSelected: (v) {
                      _onlyDeals = v;
                      _filterProducts();
                    },
                  ),
                  DropdownButtonHideUnderline(
                    child: DropdownButton<String>(
                      value: _sortBy,
                      dropdownColor: Theme.of(context).cardColor,
                      style: const TextStyle(color: Colors.white),
                      iconEnabledColor: Colors.white,
                      items: const [
                        DropdownMenuItem(value: 'relevance', child: Text('Sort: Relevance')),
                        DropdownMenuItem(value: 'discount', child: Text('Sort: Best Discount')),
                        DropdownMenuItem(value: 'price_low', child: Text('Sort: Price Low-High')),
                        DropdownMenuItem(value: 'price_high', child: Text('Sort: Price High-Low')),
                      ],
                      onChanged: (value) {
                        if (value == null || !_sortOptions.contains(value)) return;
                        _sortBy = value;
                        _filterProducts();
                      },
                    ),
                  ),
                  DropdownButtonHideUnderline(
                    child: DropdownButton<String>(
                      value: _priceBand,
                      dropdownColor: Theme.of(context).cardColor,
                      style: const TextStyle(color: Colors.white),
                      iconEnabledColor: Colors.white,
                      items: _priceBands
                          .map((band) => DropdownMenuItem(value: band, child: Text(band)))
                          .toList(),
                      onChanged: (value) {
                        if (value == null) return;
                        _priceBand = value;
                        _filterProducts();
                      },
                    ),
                  ),
                ],
              ),
            ),
            if (_trendingQueries.isNotEmpty) ...[
              const SizedBox(height: 10),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 12),
                child: Text(
                  'Trending searches',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                  ),
                ),
              ),
              const SizedBox(height: 6),
              SizedBox(
                height: 38,
                child: ListView.builder(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  itemCount: _trendingQueries.length,
                  itemBuilder: (context, index) {
                    final query = _trendingQueries[index];
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ActionChip(
                        avatar: const Icon(Icons.trending_up, size: 16, color: Colors.white),
                        label: Text(query, style: const TextStyle(color: Colors.white)),
                        backgroundColor: Colors.indigoAccent,
                        onPressed: () {
                          _searchQuery = query;
                          _filterProducts();
                          FocusScope.of(context).unfocus();
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('Showing results for "$query"'),
                              duration: const Duration(milliseconds: 800),
                            ),
                          );
                        },
                      ),
                    );
                  },
                ),
              ),
            ],
            if (behavior.wishlistIds.isNotEmpty) ...[
              const SizedBox(height: 10),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: Colors.pink.withValues(alpha: 0.14),
                    border: Border.all(color: Colors.pinkAccent),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.favorite, color: Colors.pinkAccent, size: 18),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          '${behavior.wishlistIds.length} item(s) saved in your wishlist',
                          style: const TextStyle(color: Colors.pinkAccent, fontSize: 12),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
            if (behavior.compareIds.isNotEmpty) ...[
              const SizedBox(height: 8),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: Colors.indigo.withValues(alpha: 0.14),
                    border: Border.all(color: Colors.indigoAccent),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.balance, color: Colors.indigoAccent, size: 18),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          '${behavior.compareIds.length} item(s) ready to compare',
                          style: const TextStyle(color: Colors.indigoAccent, fontSize: 12),
                        ),
                      ),
                      TextButton(
                        onPressed: () => _openPage(const CompareScreen()),
                        child: const Text('Open'),
                      ),
                    ],
                  ),
                ),
              ),
            ],
            if (recentlyViewed.isNotEmpty) ...[
              const SizedBox(height: 12),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Row(
                  children: [
                    const Text(
                      'Recently viewed',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                        fontSize: 16,
                      ),
                    ),
                    const Spacer(),
                    TextButton(
                      onPressed: () => _openPage(const RecentlyViewedScreen()),
                      child: const Text('View all'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                height: 190,
                child: ListView.builder(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  itemCount: recentlyViewed.length,
                  itemBuilder: (context, index) {
                    final p = recentlyViewed[index];
                    return _PersonalizedRailCard(
                      product: p,
                      reasonLabel: 'You viewed this recently',
                    );
                  },
                ),
              ),
            ],
            if (recommendations.isNotEmpty) ...[
              const SizedBox(height: 8),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Row(
                  children: [
                    const Text(
                      'Picked for you',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                        fontSize: 16,
                      ),
                    ),
                    const Spacer(),
                    TextButton(
                      onPressed: () => _openPage(const WishlistScreen()),
                      child: const Text('Wishlist'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                height: 190,
                child: ListView.builder(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  itemCount: recommendations.length,
                  itemBuilder: (context, index) {
                    final p = recommendations[index];
                    return _PersonalizedRailCard(
                      product: p,
                      reasonLabel: _recommendationReason(p, affinity),
                    );
                  },
                ),
              ),
            ],
            const SizedBox(height: 10),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 12),
              child: Text(
                'Marketplace Features',
                style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 16),
              ),
            ),
            const SizedBox(height: 8),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Row(
                children: [
                  _FeatureButton(title: 'Contact', icon: Icons.support_agent, onTap: () => _openPage(const ContactScreen())),
                  _FeatureButton(title: 'Deals', icon: Icons.local_offer, onTap: () => _openPage(const DailyDealsScreen())),
                  _FeatureButton(title: 'Wishlist', icon: Icons.favorite_outline, onTap: () => _openPage(const WishlistScreen())),
                  _FeatureButton(title: 'Compare', icon: Icons.balance_outlined, onTap: () => _openPage(const CompareScreen())),
                  _FeatureButton(title: 'History', icon: Icons.history, onTap: () => _openPage(const RecentlyViewedScreen())),
                  _FeatureButton(title: 'Suppliers', icon: Icons.factory, onTap: () => _openPage(const SuppliersScreen())),
                  _FeatureButton(title: 'RFQ', icon: Icons.request_quote, onTap: () => _openPage(const RfqScreen())),
                  _FeatureButton(title: 'Buyer', icon: Icons.dashboard, onTap: () => _openPage(const BuyerDashboardScreen())),
                  _FeatureButton(title: 'Supplier', icon: Icons.store_mall_directory, onTap: () => _openPage(const SupplierDashboardScreen())),
                  _FeatureButton(title: 'Messages', icon: Icons.chat_bubble_outline, onTap: () => _openPage(const MessagesScreen())),
                  _FeatureButton(title: 'Orders', icon: Icons.local_shipping_outlined, onTap: () => _openPage(const OrderTrackingScreen())),
                ],
              ),
            ),
            const SizedBox(height: 10),
            if (_isUsingDemoData)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: Colors.orange.withValues(alpha: 0.14),
                    border: Border.all(color: Colors.orangeAccent),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Row(
                    children: [
                      Icon(Icons.wifi_off, color: Colors.orangeAccent, size: 18),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Offline mode: showing demo products while server is unavailable.',
                          style: TextStyle(color: Colors.orangeAccent, fontSize: 12),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            if (_isUsingDemoData) const SizedBox(height: 10),
            if (_flashPicks().isNotEmpty) ...[
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 12),
                child: Text(
                  'Flash picks for you',
                  style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 16),
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                height: 140,
                child: ListView.builder(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  itemCount: _flashPicks().length,
                  itemBuilder: (context, index) {
                    final product = _flashPicks()[index];
                    return _FlashPickCard(
                      product: product,
                      onTap: () => _openPage(DailyDealsScreen(categoryHint: product.category)),
                    );
                  },
                ),
              ),
              const SizedBox(height: 10),
            ],
            Padding(
              padding: const EdgeInsets.all(8.0),
              child: Card(
                color: Colors.deepPurpleAccent.withValues(alpha: 0.18),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: const BorderSide(color: Colors.deepPurpleAccent),
                ),
                child: InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () => _openPage(const DailyDealsScreen()),
                  child: const Padding(
                    padding: EdgeInsets.all(14),
                    child: Row(
                      children: [
                        Icon(Icons.local_fire_department, color: Colors.amber, size: 34),
                        SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Daily Deals Across Categories',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              SizedBox(height: 4),
                              Text(
                                'Tap to see flash offers, discounts, and trending products.',
                                style: TextStyle(color: Colors.white70),
                              ),
                            ],
                          ),
                        ),
                        Icon(Icons.chevron_right, color: Colors.white70),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(8.0),
              child: _isLoading
                  ? const ProductGridSkeleton(itemCount: 4)
                  : _displayedProducts.isEmpty
                  ? EmptyStateCard(
                      icon: Icons.inventory_2_outlined,
                      title: 'No products found',
                      subtitle: _searchQuery.isNotEmpty
                          ? 'Try a different search term.'
                          : 'No products available for this category right now.',
                    )
                  : GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: _displayedProducts.length,
                      gridDelegate: ResponsiveProductGrid.delegate(
                      context,
                      childAspectRatio: 0.7,
                    ),
                      itemBuilder: (context, index) {
                        return ProductCard(product: _displayedProducts[index]);
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FeatureButton extends StatelessWidget {
  final String title;
  final IconData icon;
  final VoidCallback onTap;

  const _FeatureButton({
    required this.title,
    required this.icon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ActionChip(
        avatar: Icon(icon, size: 18, color: Colors.white),
        label: Text(title, style: const TextStyle(color: Colors.white)),
        onPressed: onTap,
        backgroundColor: Colors.deepPurpleAccent,
      ),
    );
  }
}

class _FlashPickCard extends StatelessWidget {
  final Product product;
  final VoidCallback onTap;

  const _FlashPickCard({required this.product, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final discount = product.discountPercent ?? 0;
    return SizedBox(
      width: 170,
      child: Card(
        color: Theme.of(context).cardColor,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  product.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
                ),
                const Spacer(),
                Row(
                  children: [
                    Text(
                      '\$${product.price.toStringAsFixed(0)}',
                      style: const TextStyle(color: Colors.tealAccent, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(width: 8),
                    if (discount > 0)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: Colors.redAccent,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          '-$discount%',
                          style: const TextStyle(color: Colors.white, fontSize: 11),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 4),
                const Text(
                  'Tap to view deals',
                  style: TextStyle(color: Colors.white54, fontSize: 11),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PersonalizedRailCard extends StatelessWidget {
  final Product product;
  final String? reasonLabel;

  const _PersonalizedRailCard({required this.product, this.reasonLabel});

  @override
  Widget build(BuildContext context) {
    final behavior = Provider.of<ShoppingBehaviorProvider>(context);
    final isWishlisted = behavior.isWishlisted(product.id);

    return SizedBox(
      width: 165,
      child: Padding(
        padding: const EdgeInsets.only(right: 8),
        child: Card(
          color: Theme.of(context).cardColor,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => ProductDetailScreen(product: product)),
              );
            },
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: CategoryProductImage(
                          imageUrl: product.imageUrl,
                          category: product.category,
                          fit: BoxFit.cover,
                        ),
                      ),
                      Positioned(
                        right: 6,
                        top: 6,
                        child: GestureDetector(
                          onTap: () => behavior.toggleWishlist(product),
                          child: CircleAvatar(
                            radius: 13,
                            backgroundColor: Colors.black12,
                            child: Icon(
                              isWishlisted ? Icons.favorite : Icons.favorite_border,
                              color: isWishlisted ? Colors.pinkAccent : Colors.white,
                              size: 16,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        product.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Text(
                            '\$${product.price.toStringAsFixed(2)}',
                            style: const TextStyle(
                              color: Colors.tealAccent,
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                            ),
                          ),
                          const SizedBox(width: 6),
                          if ((product.discountPercent ?? 0) > 0)
                            Text(
                              '-${product.discountPercent}%',
                              style: const TextStyle(
                                color: Colors.redAccent,
                                fontWeight: FontWeight.bold,
                                fontSize: 11,
                              ),
                            ),
                        ],
                      ),
                      if (reasonLabel != null && reasonLabel!.trim().isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: _badgeColor(reasonLabel!).withValues(alpha: 0.22),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            reasonLabel!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: _badgeColor(reasonLabel!),
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Color _badgeColor(String reason) {
    final r = reason.toLowerCase();
    if (r.contains('love')) return Colors.pinkAccent;
    if (r.contains('recent')) return Colors.lightBlueAccent;
    if (r.contains('discount') || r.contains('price')) return Colors.orangeAccent;
    return Colors.greenAccent;
  }
}
