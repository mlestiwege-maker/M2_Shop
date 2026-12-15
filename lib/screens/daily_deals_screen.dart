import 'dart:async';

import 'package:flutter/material.dart';

import '../models/product.dart';
import '../screens/product_detail_screen.dart';
import '../services/api_service.dart';
import '../widgets/category_product_image.dart';
import '../widgets/compare_quick_fab.dart';
import '../widgets/responsive_grid.dart';
import '../widgets/state_panels.dart';

class DailyDealsScreen extends StatefulWidget {
  final String? categoryHint;

  const DailyDealsScreen({super.key, this.categoryHint});

  @override
  State<DailyDealsScreen> createState() => _DailyDealsScreenState();
}

class _DailyDealsScreenState extends State<DailyDealsScreen> {
  late Future<List<Product>> _dealsFuture;
  Duration _timeLeft = Duration.zero;
  Timer? _timer;
  String _selectedFilter = 'All Deals';
  String _sortBy = 'discount';
  String _searchQuery = '';
  double _minDiscount = 0;
  bool _onlyFastShipping = false;

  static const List<String> _filters = [
    'All Deals',
    'Top Deals',
    'Ending Soon',
    'Electronics',
    'Clothing',
    'Books',
    'Toys',
    'Furniture',
    'Beauty',
    'Sports',
    'Food',
  ];

  @override
  void initState() {
    super.initState();
    if (widget.categoryHint != null && widget.categoryHint!.trim().isNotEmpty) {
      _selectedFilter = widget.categoryHint!.trim();
    }
    _dealsFuture = ApiService.instance.fetchDailyDeals();
    _updateCountdown();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      _updateCountdown();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _updateCountdown() {
    final now = DateTime.now();
    final end = DateTime(now.year, now.month, now.day, 23, 59, 59);
    final diff = end.difference(now);

    setState(() {
      _timeLeft = diff.isNegative ? Duration.zero : diff;
    });
  }

  Future<void> _refresh() async {
    setState(() {
      _dealsFuture = ApiService.instance.fetchDailyDeals();
    });
    await _dealsFuture;
  }

  List<Product> _applyView(List<Product> deals) {
    Iterable<Product> filtered = deals;

    if (_searchQuery.trim().isNotEmpty) {
      filtered = filtered.where((product) {
        final query = _searchQuery.toLowerCase();
        return product.name.toLowerCase().contains(query) ||
            product.description.toLowerCase().contains(query) ||
            product.category.toLowerCase().contains(query);
      });
    }

    if (_selectedFilter != 'All Deals' &&
        _selectedFilter != 'Top Deals' &&
        _selectedFilter != 'Ending Soon') {
      filtered = filtered.where((product) {
        final category = product.category.toLowerCase();
        if (_selectedFilter == 'Electronics') {
          return category.contains('electronic') ||
              category.contains('gadget') ||
              category.contains('tech');
        }

        return category.contains(_selectedFilter.toLowerCase());
      });
    }

    filtered = filtered.where((product) {
      final d = product.discountPercent ?? 0;
      return d >= _minDiscount;
    });

    if (_onlyFastShipping) {
      filtered = filtered.where((product) => product.price >= 25);
    }

    final sorted = filtered.toList();
    switch (_sortBy) {
      case 'price_low':
        sorted.sort((a, b) => a.price.compareTo(b.price));
        break;
      case 'price_high':
        sorted.sort((a, b) => b.price.compareTo(a.price));
        break;
      case 'ending_soon':
        sorted.sort((a, b) {
          final aEnd = DateTime.tryParse(a.dealEndsAt ?? '') ?? DateTime.now();
          final bEnd = DateTime.tryParse(b.dealEndsAt ?? '') ?? DateTime.now();
          return aEnd.compareTo(bEnd);
        });
        break;
      case 'discount':
      default:
        sorted.sort((a, b) {
          final aDiscount = a.discountPercent ?? 0;
          final bDiscount = b.discountPercent ?? 0;
          return bDiscount.compareTo(aDiscount);
        });
        break;
    }

    if (_selectedFilter == 'Top Deals') {
      return sorted.take(8).toList();
    }

    return sorted;
  }

  String _formatDuration(Duration d) {
    final h = d.inHours.toString().padLeft(2, '0');
    final m = (d.inMinutes % 60).toString().padLeft(2, '0');
    final s = (d.inSeconds % 60).toString().padLeft(2, '0');
    return '$h:$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).canvasColor,
      floatingActionButton: const CompareQuickFab(compact: true),
      appBar: AppBar(
        title: const Text('Daily Deals'),
        backgroundColor: Theme.of(context).canvasColor,
      ),
      body: RefreshIndicator(
        onRefresh: _refresh,
        color: Colors.deepPurpleAccent,
        child: ListView(
          children: [
            Container(
              margin: const EdgeInsets.all(12),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.deepPurpleAccent.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: Colors.deepPurpleAccent),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Daily Deals Across Categories',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                      fontSize: 16,
                    ),
                  ),
                  const SizedBox(height: 6),
                    Text(
                      'Ends in ${_formatDuration(_timeLeft)}',
                    style: const TextStyle(
                      color: Colors.amberAccent,
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: TextField(
                style: const TextStyle(color: Colors.white),
                decoration: InputDecoration(
                  hintText: 'Search in deals...',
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
                  setState(() => _searchQuery = value);
                },
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: 52,
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                itemCount: _filters.length,
                itemBuilder: (context, index) {
                  final filter = _filters[index];
                  final selected = filter == _selectedFilter;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(filter),
                      selected: selected,
                      selectedColor: Colors.deepPurpleAccent,
                      labelStyle: TextStyle(
                        color: selected ? Colors.white : Colors.white70,
                        fontWeight: FontWeight.w600,
                      ),
                      backgroundColor: Theme.of(context).cardColor,
                      onSelected: (_) {
                        setState(() => _selectedFilter = filter);
                      },
                    ),
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Text(
                        'Min discount',
                        style: TextStyle(color: Colors.white70, fontWeight: FontWeight.w600),
                      ),
                      const Spacer(),
                      Text(
                        '${_minDiscount.round()}%',
                        style: const TextStyle(
                          color: Colors.amberAccent,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                  Slider(
                    value: _minDiscount,
                    min: 0,
                    max: 60,
                    divisions: 12,
                    activeColor: Colors.deepPurpleAccent,
                    inactiveColor: Colors.grey,
                    label: '${_minDiscount.round()}%',
                    onChanged: (value) => setState(() => _minDiscount = value),
                  ),
                  SwitchListTile.adaptive(
                    contentPadding: EdgeInsets.zero,
                    title: const Text(
                      'Fast shipping picks',
                      style: TextStyle(color: Colors.white70, fontSize: 13),
                    ),
                    subtitle: const Text(
                      'Show products with express-friendly pricing',
                      style: TextStyle(color: Colors.white54, fontSize: 11),
                    ),
                    value: _onlyFastShipping,
                    activeThumbColor: Colors.deepPurpleAccent,
                    activeTrackColor: Colors.deepPurpleAccent.withValues(alpha: 0.45),
                    onChanged: (value) => setState(() => _onlyFastShipping = value),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Sort deals',
                    style: TextStyle(color: Colors.white70, fontWeight: FontWeight.w600),
                  ),
                  DropdownButtonHideUnderline(
                    child: DropdownButton<String>(
                      value: _sortBy,
                      dropdownColor: Theme.of(context).cardColor,
                      iconEnabledColor: Colors.white,
                      style: const TextStyle(color: Colors.white),
                      items: const [
                        DropdownMenuItem(value: 'discount', child: Text('Highest Discount')),
                        DropdownMenuItem(value: 'ending_soon', child: Text('Ending Soon')),
                        DropdownMenuItem(value: 'price_low', child: Text('Price: Low to High')),
                        DropdownMenuItem(value: 'price_high', child: Text('Price: High to Low')),
                      ],
                      onChanged: (value) {
                        if (value == null) return;
                        setState(() => _sortBy = value);
                      },
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: FutureBuilder<List<Product>>(
                future: _dealsFuture,
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const ProductGridSkeleton(itemCount: 4);
                  }

                  if (snapshot.hasError) {
                    return ErrorStateCard(
                      message: 'Failed to load daily deals. Pull to refresh or retry.',
                      onRetry: _refresh,
                    );
                  }

                  final deals = _applyView(snapshot.data ?? []);
                  final isDemoData = ApiService.isDemoData(deals);
                  if (deals.isEmpty) {
                    return EmptyStateCard(
                      icon: Icons.local_offer_outlined,
                      title: 'No daily deals available',
                      subtitle: 'Try another filter or pull down to refresh deals.',
                      actionLabel: 'Reset Filters',
                      onAction: () {
                        setState(() {
                          _selectedFilter = 'All Deals';
                          _sortBy = 'discount';
                          _searchQuery = '';
                          _minDiscount = 0;
                          _onlyFastShipping = false;
                        });
                      },
                    );
                  }

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (isDemoData)
                        Container(
                          margin: const EdgeInsets.only(bottom: 8),
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                          decoration: BoxDecoration(
                            color: Colors.orange.withValues(alpha: 0.14),
                            border: Border.all(color: Colors.orangeAccent),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Row(
                            children: [
                              Icon(Icons.wifi_off, size: 16, color: Colors.orangeAccent),
                              SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'Offline mode: showing demo daily deals.',
                                  style: TextStyle(color: Colors.orangeAccent, fontSize: 12),
                                ),
                              ),
                            ],
                          ),
                        ),
                      GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: deals.length,
                    gridDelegate: ResponsiveProductGrid.delegate(
                      context,
                      childAspectRatio: 0.68,
                    ),
                    itemBuilder: (context, index) {
                      final product = deals[index];
                      final discount = product.discountPercent ?? 0;
                      final hasOriginal =
                          product.originalPrice != null &&
                          product.originalPrice! > product.price;
                      final categoryTag = product.category.trim().isEmpty
                          ? 'General'
                          : product.category;

                      return GestureDetector(
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => ProductDetailScreen(product: product),
                            ),
                          );
                        },
                        child: Card(
                          color: Theme.of(context).cardColor,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Expanded(
                                child: Stack(
                                  children: [
                                    ClipRRect(
                                      borderRadius: const BorderRadius.only(
                                        topLeft: Radius.circular(14),
                                        topRight: Radius.circular(14),
                                      ),
                                      child: CategoryProductImage(
                                        imageUrl: product.imageUrl,
                                        category: product.category,
                                        fit: BoxFit.cover,
                                        width: double.infinity,
                                      ),
                                    ),
                                    if (discount > 0)
                                      Positioned(
                                        top: 8,
                                        left: 8,
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 4,
                                          ),
                                          decoration: BoxDecoration(
                                            color: Colors.redAccent,
                                            borderRadius: BorderRadius.circular(10),
                                          ),
                                          child: Text(
                                            '-$discount%',
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontWeight: FontWeight.bold,
                                              fontSize: 12,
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
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Row(
                                      children: [
                                        Text(
                                          '\$${product.price.toStringAsFixed(2)}',
                                          style: const TextStyle(
                                            color: Colors.tealAccent,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                        const SizedBox(width: 6),
                                        if (hasOriginal)
                                          Expanded(
                                            child: Text(
                                              '\$${product.originalPrice!.toStringAsFixed(2)}',
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                color: Colors.white54,
                                                decoration: TextDecoration.lineThrough,
                                                fontSize: 12,
                                              ),
                                            ),
                                          ),
                                      ],
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      categoryTag,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: Colors.white54,
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                      ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
