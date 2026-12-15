import 'package:flutter/material.dart';

import '../models/product.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../widgets/product_card.dart';
import '../widgets/responsive_grid.dart';
import '../widgets/state_panels.dart';
import 'product_detail_screen.dart';

/// Browse/search/filter products with sorting.
class ProductListScreen extends StatefulWidget {
  const ProductListScreen({
    super.key,
    this.initialCategory,
    this.initialSearch,
    this.title,
    this.storeId,
  });

  final String? initialCategory;
  final String? initialSearch;
  final String? title;
  final String? storeId;

  @override
  State<ProductListScreen> createState() => _ProductListScreenState();
}

class _ProductListScreenState extends State<ProductListScreen> {
  static const _sorts = <String, String>{
    'newest': 'Newest',
    'price-asc': 'Price ↑',
    'price-desc': 'Price ↓',
    'rating': 'Top rated',
    'popular': 'Popular',
    'featured': 'Featured',
  };

  late final TextEditingController _searchController;
  List<Product> _products = const [];
  bool _loading = true;
  String? _error;
  String _sort = 'newest';
  String? _category;

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController(text: widget.initialSearch ?? '');
    _category = widget.initialCategory;
    _load();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final products = await ApiService.instance.fetchProducts(
        store: widget.storeId,
        category: _category,
        search: _searchController.text.trim().isEmpty
            ? null
            : _searchController.text.trim(),
        sort: _sort,
      );
      if (!mounted) return;
      setState(() {
        _products = products;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title ??
            (_category != null ? _category! : 'Products')),
        actions: [
          PopupMenuButton<String>(
            icon: const Icon(Icons.sort_rounded),
            tooltip: 'Sort',
            initialValue: _sort,
            onSelected: (value) {
              setState(() => _sort = value);
              _load();
            },
            itemBuilder: (context) => _sorts.entries
                .map((e) => PopupMenuItem(value: e.key, child: Text(e.value)))
                .toList(),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
            child: TextField(
              controller: _searchController,
              textInputAction: TextInputAction.search,
              onSubmitted: (_) => _load(),
              decoration: InputDecoration(
                hintText: 'Search products...',
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: _searchController.text.isEmpty
                    ? null
                    : IconButton(
                        icon: const Icon(Icons.clear_rounded),
                        onPressed: () {
                          _searchController.clear();
                          _load();
                        },
                      ),
              ),
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(
                    child: CircularProgressIndicator(
                        color: AppColors.primaryLight),
                  )
                : _error != null
                    ? Padding(
                        padding: const EdgeInsets.all(20),
                        child: ErrorStateCard(message: _error!, onRetry: _load),
                      )
                    : _products.isEmpty
                        ? const Padding(
                            padding: EdgeInsets.all(20),
                            child: EmptyStateCard(
                              icon: Icons.search_off_rounded,
                              title: 'No products found',
                              subtitle:
                                  'Try a different search term or category.',
                            ),
                          )
                        : RefreshIndicator(
                            color: AppColors.primaryLight,
                            onRefresh: _load,
                            child: GridView.builder(
                              padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                              gridDelegate: ResponsiveProductGrid.delegate(
                                context,
                                minChildWidth: 160,
                                childAspectRatio: 0.68,
                              ),
                              itemCount: _products.length,
                              itemBuilder: (context, index) => ProductCard(
                                product: _products[index],
                                onTap: () => Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => ProductDetailScreen(
                                        product: _products[index]),
                                  ),
                                ),
                              ),
                            ),
                          ),
          ),
        ],
      ),
    );
  }
}
