import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/product.dart';
import '../models/store.dart';
import '../providers/cart_provider.dart';
import '../providers/shopping_behavior_provider.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../widgets/backend_status_banner.dart';
import '../widgets/category_product_image.dart';
import '../widgets/m2_logo.dart';
import '../widgets/product_card.dart';
import '../widgets/quantity_stepper.dart';
import '../widgets/responsive_grid.dart';
import '../widgets/state_panels.dart';
import 'daily_deals_screen.dart';
import 'product_detail_screen.dart';
import 'stores_screen.dart';
import 'product_list_screen.dart';

/// M2 home: Discover header, search, promo banner, category chips,
/// featured products, daily deals, popular grid and recently viewed.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, this.onOpenTab});

  /// Lets the header jump to Wishlist (tab 2) / Cart (tab 3).
  final ValueChanged<int>? onOpenTab;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  List<Product> _products = const [];
  List<Product> _deals = const [];
  List<Product> _newArrivals = const [];
  List<Product> _bestSellers = const [];
  List<StoreProfile> _stores = const [];
  bool _isLoading = true;
  String? _error;
  String _selectedCategory = 'All';
  final _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final products = await ApiService.instance.fetchProducts();
      List<Product> deals = const [];
      try {
        deals = await ApiService.instance.fetchDailyDeals();
      } catch (_) {
        deals = const [];
      }
      List<StoreProfile> stores = const [];
      try {
        stores = await ApiService.instance.fetchStores();
      } catch (_) {
        stores = const [];
      }
      List<Product> newArrivals = const [];
      List<Product> bestSellers = const [];
      try {
        newArrivals = await ApiService.instance.fetchProducts(sort: 'newest');
      } catch (_) {
        newArrivals = products;
      }
      try {
        bestSellers = await ApiService.instance.fetchProducts(sort: 'popular');
      } catch (_) {
        bestSellers = products;
      }
      if (!mounted) return;
      setState(() {
        _products = products;
        _deals = deals;
        _newArrivals = newArrivals.take(8).toList();
        _bestSellers = bestSellers.take(8).toList();
        _stores = stores;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _isLoading = false;
      });
    }
  }

  List<String> get _categories {
    final cats = <String>{};
    for (final p in _products) {
      if (p.category.isNotEmpty) cats.add(p.category);
    }
    final sorted = cats.toList()..sort();
    return ['All', ...sorted];
  }

  List<Product> get _filtered => _selectedCategory == 'All'
      ? _products
      : _products.where((p) => p.category == _selectedCategory).toList();

  List<Product> get _featured {
    final featured = _products.where((p) => p.isFeatured).toList();
    return featured.isNotEmpty ? featured : _products.take(6).toList();
  }

  List<Product> get _popular {
    final list = [..._filtered]
      ..sort((a, b) {
        final byRating = b.ratingAverage.compareTo(a.ratingAverage);
        if (byRating != 0) return byRating;
        return b.soldCount.compareTo(a.soldCount);
      });
    return list;
  }

  /// Personalised picks: products in the categories of recently viewed
  /// items, best sellers first. Empty until the shopper has browsed.
  List<Product> _recommendedFor(ShoppingBehaviorProvider behavior) {
    if (behavior.recentlyViewedIds.isEmpty || _products.isEmpty) return const [];
    final byId = {for (final p in _products) p.id: p};
    final likedCategories = <String>{
      for (final id in behavior.recentlyViewedIds)
        if (byId[id] != null) byId[id]!.category,
    };
    if (likedCategories.isEmpty) return const [];
    final picks = _products
        .where((p) => likedCategories.contains(p.category) &&
            !behavior.recentlyViewedIds.contains(p.id))
        .toList()
      ..sort((a, b) => b.soldCount.compareTo(a.soldCount));
    return picks.take(8).toList();
  }

  void _openProduct(Product product) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => ProductDetailScreen(product: product)),
    );
  }

  Widget _iconButton(IconData icon, {int badge = 0, required VoidCallback onTap}) {
    Widget child = Icon(icon, size: 21);
    if (badge > 0) {
      child = Badge(
        label: Text('$badge'),
        backgroundColor: AppColors.primary,
        textColor: Colors.white,
        offset: const Offset(5, -4),
        child: child,
      );
    }
    return Material(
      color: AppColors.surface,
      shape: const CircleBorder(side: BorderSide(color: AppColors.border)),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(width: 42, height: 42, child: Center(child: child)),
      ),
    );
  }

  Widget _promoBanner() {
    final hero = _deals.isNotEmpty ? _deals.first : (_products.isNotEmpty ? _products.first : null);
    return GestureDetector(
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const DailyDealsScreen()),
      ),
      child: Container(
        height: 176,
        decoration: BoxDecoration(
          gradient: AppColors.gradientPromo,
          borderRadius: BorderRadius.circular(24),
        ),
        child: Stack(
          children: [
            Positioned(
              right: -30,
              top: -30,
              child: Container(
                width: 150,
                height: 150,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withValues(alpha: 0.08),
                ),
              ),
            ),
            Positioned(
              right: 70,
              bottom: -46,
              child: Container(
                width: 120,
                height: 120,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withValues(alpha: 0.06),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 20, 130, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Text(
                    'Big Deals\nBig Savings',
                    style: TextStyle(
                      fontSize: 25,
                      fontWeight: FontWeight.w800,
                      height: 1.15,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Shop now',
                          style: TextStyle(
                            color: AppColors.primaryDark,
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                          ),
                        ),
                        SizedBox(width: 5),
                        Icon(Icons.arrow_forward, size: 15, color: AppColors.primaryDark),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Positioned(
              right: 16,
              top: 22,
              bottom: 22,
              child: SizedBox(
                width: 108,
                child: hero != null
                    ? ClipRRect(
                        borderRadius: BorderRadius.circular(18),
                        child: CategoryProductImage(
                          imageUrl: hero.imageUrl,
                          category: hero.category,
                          fit: BoxFit.cover,
                        ),
                      )
                    : const Align(
                        alignment: Alignment.centerRight,
                        child: Icon(Icons.headphones_rounded,
                            size: 86, color: Colors.white70),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _horizontalRail(List<Product> products) {
    return SizedBox(
      height: 248,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        itemCount: products.length,
        separatorBuilder: (_, _) => const SizedBox(width: 14),
        itemBuilder: (context, index) => SizedBox(
          width: 168,
          child: ProductCard(
            product: products[index],
            compact: true,
            onTap: () => _openProduct(products[index]),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cart = context.watch<CartProvider>();
    final behavior = context.watch<ShoppingBehaviorProvider>();
    final isDemo = ApiService.isDemoData(_products);

    return Scaffold(
      body: SafeArea(
        child: Stack(
          children: [
            RefreshIndicator(
              color: AppColors.primaryLight,
              onRefresh: _load,
              child: _isLoading
                  ? ListView(
                      children: const [
                        SizedBox(height: 240),
                        Center(
                          child: CircularProgressIndicator(
                              color: AppColors.primaryLight),
                        ),
                      ],
                    )
                  : ListView(
                      padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
                      children: [
                        Row(
                          children: [
                            const M2Logo(size: 38),
                            const Spacer(),
                            _iconButton(
                              Icons.favorite_border_rounded,
                              badge: behavior.wishlistIds.length,
                              onTap: () => widget.onOpenTab?.call(2),
                            ),
                            const SizedBox(width: 10),
                            _iconButton(
                              Icons.shopping_cart_outlined,
                              badge: cart.itemCount,
                              onTap: () => widget.onOpenTab?.call(3),
                            ),
                          ],
                        ),
                        const SizedBox(height: 22),
                        const Text(
                          'Discover',
                          style: TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 15,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const Text(
                          'Premium Products',
                          style: TextStyle(
                            fontSize: 27,
                            fontWeight: FontWeight.w800,
                            height: 1.15,
                          ),
                        ),
                        const SizedBox(height: 16),
                        TextField(
                          controller: _searchController,
                          textInputAction: TextInputAction.search,
                          onSubmitted: (value) => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => ProductListScreen(initialSearch: value),
                            ),
                          ),
                          decoration: const InputDecoration(
                            hintText: 'Search products...',
                            prefixIcon: Icon(Icons.search_rounded),
                          ),
                        ),
                        const SizedBox(height: 18),
                        if (_error != null) ...[
                          ErrorStateCard(message: _error!, onRetry: _load),
                          const SizedBox(height: 16),
                        ],
                        if (isDemo) ...[
                          Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: AppColors.surface,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: AppColors.warning),
                            ),
                            child: const Row(
                              children: [
                                Icon(Icons.wifi_off_rounded,
                                    color: AppColors.warning, size: 20),
                                SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    'Offline mode: showing demo products while the server is unavailable.',
                                    style: TextStyle(
                                        color: AppColors.textSecondary, fontSize: 13),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 16),
                        ],
                        _promoBanner(),
                        const SizedBox(height: 20),
                        SizedBox(
                          height: 40,
                          child: ListView.separated(
                            scrollDirection: Axis.horizontal,
                            itemCount: _categories.length,
                            separatorBuilder: (_, _) => const SizedBox(width: 10),
                            itemBuilder: (context, index) {
                              final category = _categories[index];
                              final selected = category == _selectedCategory;
                              return ChoiceChip(
                                label: Text(category),
                                selected: selected,
                                onSelected: (_) =>
                                    setState(() => _selectedCategory = category),
                              );
                            },
                          ),
                        ),
                        if (_stores.isNotEmpty) ...[
                          const SizedBox(height: 26),
                          SectionHeader(
                            title: 'Our Stores',
                            onViewAll: () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                  builder: (_) => const StoresScreen()),
                            ),
                          ),
                          SizedBox(
                            height: 104,
                            child: ListView.separated(
                              scrollDirection: Axis.horizontal,
                              padding: const EdgeInsets.symmetric(horizontal: 20),
                              itemCount: _stores.length,
                              separatorBuilder: (_, _) => const SizedBox(width: 12),
                              itemBuilder: (context, index) {
                                final store = _stores[index];
                                return Material(
                                  color: AppColors.surface,
                                  borderRadius: BorderRadius.circular(18),
                                  child: InkWell(
                                    borderRadius: BorderRadius.circular(18),
                                    onTap: () => Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (_) => ProductListScreen(
                                          storeId: store.id,
                                          title: store.name,
                                        ),
                                      ),
                                    ),
                                    child: Container(
                                      width: 190,
                                      padding: const EdgeInsets.all(14),
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(18),
                                        border: Border.all(color: AppColors.border),
                                      ),
                                      child: Row(
                                        children: [
                                          CircleAvatar(
                                            radius: 24,
                                            backgroundColor: AppColors.primary.withValues(alpha: 0.25),
                                            backgroundImage: store.logoUrl != null
                                                ? NetworkImage(store.logoUrl!)
                                                : null,
                                            child: store.logoUrl == null
                                                ? Text(
                                                    store.name.isNotEmpty
                                                        ? store.name[0].toUpperCase()
                                                        : 'M',
                                                    style: const TextStyle(
                                                        color: AppColors.primaryLight,
                                                        fontWeight: FontWeight.w800),
                                                  )
                                                : null,
                                          ),
                                          const SizedBox(width: 12),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              mainAxisAlignment: MainAxisAlignment.center,
                                              children: [
                                                Text(store.name,
                                                    maxLines: 1,
                                                    overflow: TextOverflow.ellipsis,
                                                    style: const TextStyle(
                                                        fontWeight: FontWeight.w700)),
                                                Text('${store.productCount} products',
                                                    style: const TextStyle(
                                                        color: AppColors.textSecondary,
                                                        fontSize: 12)),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                        ],
                        const SizedBox(height: 26),
                        SectionHeader(
                          title: 'Featured Products',
                          onViewAll: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                                builder: (_) => const ProductListScreen()),
                          ),
                        ),
                        _products.isEmpty
                            ? const EmptyStateCard(
                                icon: Icons.inventory_2_outlined,
                                title: 'No products yet',
                                subtitle:
                                    'Products will appear here once the catalogue is stocked.',
                              )
                            : _horizontalRail(_featured),
                        if (_deals.isNotEmpty) ...[
                          const SizedBox(height: 26),
                          SectionHeader(
                            title: 'Daily Deals',
                            onViewAll: () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                  builder: (_) => const DailyDealsScreen()),
                            ),
                          ),
                          _horizontalRail(_deals),
                        ],
                        if (_newArrivals.isNotEmpty) ...[
                          const SizedBox(height: 26),
                          const SectionHeader(title: 'New Arrivals'),
                          _horizontalRail(_newArrivals),
                        ],
                        if (_bestSellers.isNotEmpty) ...[
                          const SizedBox(height: 26),
                          const SectionHeader(title: 'Best Sellers'),
                          _horizontalRail(_bestSellers),
                        ],
                        const SizedBox(height: 26),
                        const SectionHeader(title: 'Popular Products'),
                        if (_popular.isEmpty)
                          const EmptyStateCard(
                            icon: Icons.search_off_rounded,
                            title: 'Nothing here',
                            subtitle: 'No products match this category yet.',
                          )
                        else
                          GridView.builder(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            gridDelegate: ResponsiveProductGrid.delegate(
                              context,
                              minChildWidth: 160,
                              childAspectRatio: 0.68,
                            ),
                            itemCount: _popular.length,
                            itemBuilder: (context, index) => ProductCard(
                              product: _popular[index],
                              onTap: () => _openProduct(_popular[index]),
                            ),
                          ),
                        if (behavior.recentlyViewedIds.isNotEmpty &&
                            _products.isNotEmpty) ...[
                          const SizedBox(height: 26),
                          const SectionHeader(title: 'Recently Viewed'),
                          _RecentlyViewedRail(
                            ids: behavior.recentlyViewedIds,
                            products: _products,
                            onTap: _openProduct,
                          ),
                        ],
                        if (_recommendedFor(behavior).isNotEmpty) ...[
                          const SizedBox(height: 26),
                          const SectionHeader(title: 'Recommended For You'),
                          _horizontalRail(_recommendedFor(behavior)),
                        ],
                      ],
                    ),
            ),
            const Align(
              alignment: Alignment.topCenter,
              child: BackendStatusBanner(),
            ),
          ],
        ),
      ),
    );
  }

}

class _RecentlyViewedRail extends StatelessWidget {
  const _RecentlyViewedRail({
    required this.ids,
    required this.products,
    required this.onTap,
  });

  final List<String> ids;
  final List<Product> products;
  final ValueChanged<Product> onTap;

  @override
  Widget build(BuildContext context) {
    final byId = {for (final p in products) p.id: p};
    final viewed = ids.map((id) => byId[id]).whereType<Product>().toList();
    if (viewed.isEmpty) return const SizedBox.shrink();
    return SizedBox(
      height: 92,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: viewed.length,
        separatorBuilder: (_, _) => const SizedBox(width: 12),
        itemBuilder: (context, index) {
          final product = viewed[index];
          return Material(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(16),
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () => onTap(product),
              child: Container(
                width: 230,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.border),
                ),
                child: Row(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: SizedBox(
                        width: 64,
                        height: 64,
                        child: CategoryProductImage(
                          imageUrl: product.imageUrl,
                          category: product.category,
                          fit: BoxFit.cover,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            product.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            product.price.money,
                            style: const TextStyle(
                              color: AppColors.primaryLight,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
