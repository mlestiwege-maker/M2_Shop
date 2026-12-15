import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/product.dart';
import '../providers/shopping_behavior_provider.dart';
import '../services/api_service.dart';
import '../widgets/compare_quick_fab.dart';
import '../widgets/product_card.dart';
import 'product_detail_screen.dart';
import '../widgets/responsive_grid.dart';
import '../widgets/state_panels.dart';

class RecentlyViewedScreen extends StatefulWidget {
  const RecentlyViewedScreen({super.key});

  @override
  State<RecentlyViewedScreen> createState() => _RecentlyViewedScreenState();
}

class _RecentlyViewedScreenState extends State<RecentlyViewedScreen> {
  final ScrollController _scrollController = ScrollController();
  List<Product> _allProducts = [];
  bool _loading = true;
  int _visibleCount = 8;

  @override
  void initState() {
    super.initState();
    _loadProducts();
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final nearBottom = _scrollController.position.pixels >=
        _scrollController.position.maxScrollExtent - 180;
    if (!nearBottom) return;

    final viewedCount = context
        .read<ShoppingBehaviorProvider>()
        .resolveRecentlyViewedProducts(_allProducts, limit: 100)
        .length;

    if (_visibleCount >= viewedCount) return;

    setState(() {
      _visibleCount += 6;
    });
  }

  Future<void> _loadProducts() async {
    setState(() => _loading = true);
    try {
      final products = await ApiService.instance.fetchProducts();
      if (!mounted) return;
      setState(() {
        _allProducts = products;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<ShoppingBehaviorProvider>(
      builder: (context, behavior, _) {
        final viewed = behavior.resolveRecentlyViewedProducts(_allProducts, limit: 100);
        final visible = viewed.take(_visibleCount).toList();
        final canLoadMore = visible.length < viewed.length;

        return Scaffold(
          backgroundColor: Theme.of(context).canvasColor,
          floatingActionButton: const CompareQuickFab(compact: true),
          appBar: AppBar(
            title: const Text('Recently Viewed'),
            backgroundColor: Theme.of(context).canvasColor,
          ),
          body: RefreshIndicator(
            onRefresh: _loadProducts,
            child: _loading
                ? ListView(
                    children: [
                      Padding(
                        padding: EdgeInsets.all(12),
                        child: ProductGridSkeleton(itemCount: 4),
                      ),
                    ],
                  )
                : viewed.isEmpty
                    ? ListView(
                        children: const [
                          SizedBox(height: 40),
                          Padding(
                            padding: EdgeInsets.symmetric(horizontal: 12),
                            child: EmptyStateCard(
                              icon: Icons.history,
                              title: 'No recently viewed products',
                              subtitle: 'Browse products and your history will appear here.',
                            ),
                          ),
                        ],
                      )
                    : ListView(
                        controller: _scrollController,
                        children: [
                          Padding(
                            padding: const EdgeInsets.all(10),
                            child: GridView.builder(
                              shrinkWrap: true,
                              physics: const NeverScrollableScrollPhysics(),
                              itemCount: visible.length,
                              gridDelegate: ResponsiveProductGrid.delegate(
                                context,
                                childAspectRatio: 0.68,
                              ),
                              itemBuilder: (context, index) => ProductCard(product: visible[index], onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ProductDetailScreen(product: visible[index])))),
                            ),
                          ),
                          if (canLoadMore)
                            Padding(
                              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                              child: OutlinedButton.icon(
                                onPressed: () {
                                  setState(() => _visibleCount += 6);
                                },
                                icon: const Icon(Icons.expand_more),
                                label: const Text('Load more recently viewed'),
                              ),
                            ),
                        ],
                      ),
          ),
        );
      },
    );
  }
}
