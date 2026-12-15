import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/product.dart';
import '../providers/shopping_behavior_provider.dart';
import 'compare_screen.dart';
import '../services/api_service.dart';
import '../widgets/compare_quick_fab.dart';
import '../widgets/product_card.dart';
import 'product_detail_screen.dart';
import '../widgets/responsive_grid.dart';
import '../widgets/state_panels.dart';

class WishlistScreen extends StatefulWidget {
  const WishlistScreen({super.key});

  @override
  State<WishlistScreen> createState() => _WishlistScreenState();
}

class _WishlistScreenState extends State<WishlistScreen> {
  final ScrollController _scrollController = ScrollController();
  List<Product> _allProducts = [];
  bool _loading = true;
  int _visibleCount = 8;
  String _search = '';
  String _selectedCategory = 'All';
  bool _dealsOnly = false;
  String _sortBy = 'saved_order';
  bool _selectionMode = false;
  final Set<String> _selectedIds = <String>{};

  static const List<String> _sortOptions = [
    'saved_order',
    'price_low',
    'price_high',
    'discount',
    'name',
  ];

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

    final behavior = context.read<ShoppingBehaviorProvider>();
    final wishlistedCount = _allProducts.where((p) => behavior.wishlistIds.contains(p.id)).length;
    if (_visibleCount >= wishlistedCount) return;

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
        final wishlistedRaw = _allProducts
            .where((product) => behavior.wishlistIds.contains(product.id))
            .toList();

        final categories = <String>{'All'};
        for (final p in wishlistedRaw) {
          final c = p.category.trim();
          if (c.isNotEmpty) categories.add(c);
        }

        var wishlisted = wishlistedRaw.where((product) {
          final matchesCategory =
              _selectedCategory == 'All' ||
              product.category.toLowerCase() == _selectedCategory.toLowerCase();
          final matchesSearch =
              product.name.toLowerCase().contains(_search.toLowerCase()) ||
              product.description.toLowerCase().contains(_search.toLowerCase());
          final matchesDeals = !_dealsOnly || (product.discountPercent ?? 0) > 0 || product.isDeal;
          return matchesCategory && matchesSearch && matchesDeals;
        }).toList();

        switch (_sortBy) {
          case 'price_low':
            wishlisted.sort((a, b) => a.price.compareTo(b.price));
            break;
          case 'price_high':
            wishlisted.sort((a, b) => b.price.compareTo(a.price));
            break;
          case 'discount':
            wishlisted.sort((a, b) => (b.discountPercent ?? 0).compareTo(a.discountPercent ?? 0));
            break;
          case 'name':
            wishlisted.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
            break;
          case 'saved_order':
          default:
            final indexById = {
              for (int i = 0; i < behavior.wishlistIds.length; i++)
                behavior.wishlistIds.elementAt(i): i,
            };
            wishlisted.sort((a, b) {
              final aIndex = indexById[a.id] ?? 9999;
              final bIndex = indexById[b.id] ?? 9999;
              return aIndex.compareTo(bIndex);
            });
            break;
        }

        final visible = wishlisted.take(_visibleCount).toList();
        final canLoadMore = visible.length < wishlisted.length;

        if (_selectionMode) {
          _selectedIds.removeWhere((id) => !visible.any((p) => p.id == id));
        }

        return Scaffold(
          backgroundColor: Theme.of(context).canvasColor,
          floatingActionButton: const CompareQuickFab(compact: true),
          appBar: AppBar(
            title: const Text('My Wishlist'),
            backgroundColor: Theme.of(context).canvasColor,
            actions: [
              IconButton(
                tooltip: 'Compare products',
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const CompareScreen()),
                  );
                },
                icon: Stack(
                  children: [
                    const Icon(Icons.balance_outlined),
                    if (behavior.compareIds.isNotEmpty)
                      Positioned(
                        right: 0,
                        top: 0,
                        child: CircleAvatar(
                          radius: 6,
                          backgroundColor: Colors.redAccent,
                          child: Text(
                            '${behavior.compareIds.length}',
                            style: const TextStyle(fontSize: 8, color: Colors.white),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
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
                : wishlisted.isEmpty
                    ? ListView(
                        children: const [
                          SizedBox(height: 40),
                          Padding(
                            padding: EdgeInsets.symmetric(horizontal: 12),
                            child: EmptyStateCard(
                              icon: Icons.favorite_border,
                              title: 'Your wishlist is empty',
                              subtitle: 'Save products to wishlist and they will appear here.',
                            ),
                          ),
                        ],
                      )
                    : ListView(
                        controller: _scrollController,
                        children: [
                          Padding(
                            padding: const EdgeInsets.fromLTRB(10, 10, 10, 0),
                            child: TextField(
                              style: const TextStyle(color: Colors.white),
                              decoration: InputDecoration(
                                hintText: 'Search wishlist...',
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
                                setState(() {
                                  _search = value;
                                  _visibleCount = 8;
                                });
                              },
                            ),
                          ),
                          const SizedBox(height: 8),
                          SizedBox(
                            height: 40,
                            child: ListView(
                              scrollDirection: Axis.horizontal,
                              padding: const EdgeInsets.symmetric(horizontal: 10),
                              children: categories
                                  .map(
                                    (category) => Padding(
                                      padding: const EdgeInsets.only(right: 8),
                                      child: ChoiceChip(
                                        label: Text(category),
                                        selected: _selectedCategory == category,
                                        selectedColor: Colors.deepPurpleAccent,
                                        labelStyle: TextStyle(
                                          color: _selectedCategory == category
                                              ? Colors.white
                                              : Colors.white70,
                                        ),
                                        backgroundColor: Theme.of(context).cardColor,
                                        onSelected: (_) {
                                          setState(() {
                                            _selectedCategory = category;
                                            _visibleCount = 8;
                                          });
                                        },
                                      ),
                                    ),
                                  )
                                  .toList(),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                            child: Row(
                              children: [
                                FilterChip(
                                  label: const Text('Deals only'),
                                  selected: _dealsOnly,
                                  selectedColor: Colors.deepPurpleAccent,
                                  backgroundColor: Theme.of(context).cardColor,
                                  labelStyle: TextStyle(color: _dealsOnly ? Colors.white : Colors.white70),
                                  onSelected: (v) {
                                    setState(() {
                                      _dealsOnly = v;
                                      _visibleCount = 8;
                                    });
                                  },
                                ),
                                const Spacer(),
                                DropdownButtonHideUnderline(
                                  child: DropdownButton<String>(
                                    value: _sortBy,
                                    dropdownColor: Theme.of(context).cardColor,
                                    style: const TextStyle(color: Colors.white),
                                    iconEnabledColor: Colors.white,
                                    items: const [
                                      DropdownMenuItem(
                                        value: 'saved_order',
                                        child: Text('Sort: Saved'),
                                      ),
                                      DropdownMenuItem(
                                        value: 'discount',
                                        child: Text('Sort: Discount'),
                                      ),
                                      DropdownMenuItem(
                                        value: 'price_low',
                                        child: Text('Sort: Price Low'),
                                      ),
                                      DropdownMenuItem(
                                        value: 'price_high',
                                        child: Text('Sort: Price High'),
                                      ),
                                      DropdownMenuItem(
                                        value: 'name',
                                        child: Text('Sort: Name A-Z'),
                                      ),
                                    ],
                                    onChanged: (value) {
                                      if (value == null || !_sortOptions.contains(value)) return;
                                      setState(() => _sortBy = value);
                                    },
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            child: Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                OutlinedButton.icon(
                                  onPressed: () {
                                    setState(() {
                                      _selectionMode = !_selectionMode;
                                      if (!_selectionMode) {
                                        _selectedIds.clear();
                                      }
                                    });
                                  },
                                  icon: Icon(_selectionMode ? Icons.close : Icons.checklist),
                                  label: Text(_selectionMode ? 'Exit selection' : 'Bulk select'),
                                ),
                                if (_selectionMode)
                                  OutlinedButton(
                                    onPressed: () {
                                      setState(() {
                                        _selectedIds
                                          ..clear()
                                          ..addAll(visible.map((p) => p.id));
                                      });
                                    },
                                    child: const Text('Select visible'),
                                  ),
                                if (_selectionMode)
                                  OutlinedButton(
                                    onPressed: () {
                                      setState(_selectedIds.clear);
                                    },
                                    child: const Text('Clear selected'),
                                  ),
                                if (_selectionMode)
                                  ElevatedButton.icon(
                                    onPressed: _selectedIds.isEmpty
                                        ? null
                                        : () async {
                                            final selected = Set<String>.from(_selectedIds);
                                            final added = await behavior.addToCompareIds(selected);
                                            if (!context.mounted) return;
                                            ScaffoldMessenger.of(context).showSnackBar(
                                              SnackBar(
                                                content: Text(
                                                  added > 0
                                                      ? '$added item(s) added to compare'
                                                      : 'Compare list is full (max 4)',
                                                ),
                                              ),
                                            );
                                          },
                                    icon: const Icon(Icons.balance),
                                    label: const Text('Add to compare'),
                                  ),
                                if (_selectionMode)
                                  ElevatedButton.icon(
                                    onPressed: _selectedIds.isEmpty
                                        ? null
                                        : () async {
                                            final selected = Set<String>.from(_selectedIds);
                                            await behavior.removeWishlistIds(selected);
                                            if (!context.mounted) return;
                                            setState(() {
                                              _selectedIds.clear();
                                              _selectionMode = false;
                                            });
                                            ScaffoldMessenger.of(context).showSnackBar(
                                              SnackBar(
                                                content: Text(
                                                  '${selected.length} item(s) removed from wishlist',
                                                ),
                                              ),
                                            );
                                          },
                                    icon: const Icon(Icons.delete_outline),
                                    label: const Text('Remove selected'),
                                  ),
                              ],
                            ),
                          ),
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
                              itemBuilder: (context, index) {
                                final product = visible[index];
                                final selected = _selectedIds.contains(product.id);
                                return Stack(
                                  children: [
                                    Positioned.fill(
                                      child: AnimatedContainer(
                                        duration: const Duration(milliseconds: 120),
                                        decoration: BoxDecoration(
                                          borderRadius: BorderRadius.circular(14),
                                          border: _selectionMode && selected
                                              ? Border.all(
                                                  color: Colors.deepPurpleAccent,
                                                  width: 2,
                                                )
                                              : null,
                                        ),
                                        child: ProductCard(product: product, onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ProductDetailScreen(product: product))),),
                                      ),
                                    ),
                                    if (_selectionMode)
                                      Positioned(
                                        right: 8,
                                        top: 8,
                                        child: GestureDetector(
                                          onTap: () {
                                            setState(() {
                                              if (selected) {
                                                _selectedIds.remove(product.id);
                                              } else {
                                                _selectedIds.add(product.id);
                                              }
                                            });
                                          },
                                          child: CircleAvatar(
                                            radius: 12,
                                            backgroundColor: Colors.black12,
                                            child: Icon(
                                              selected
                                                  ? Icons.check_circle
                                                  : Icons.radio_button_unchecked,
                                              color: selected
                                                  ? Colors.deepPurpleAccent
                                                  : Colors.white70,
                                              size: 18,
                                            ),
                                          ),
                                        ),
                                      ),
                                  ],
                                );
                              },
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
                                label: const Text('Load more wishlist items'),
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
