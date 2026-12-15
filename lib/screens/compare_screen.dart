import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../models/product.dart';
import '../providers/shopping_behavior_provider.dart';
import '../services/api_service.dart';
import '../widgets/category_product_image.dart';
import '../widgets/state_panels.dart';

class CompareScreen extends StatefulWidget {
  const CompareScreen({super.key});

  @override
  State<CompareScreen> createState() => _CompareScreenState();
}

class _CompareScreenState extends State<CompareScreen> {
  List<Product> _allProducts = [];
  bool _loading = true;
  String _rankingMode = 'default';

  double _valueScore(Product product) {
    final discount = (product.discountPercent ?? 0).toDouble();
    final dealBoost = product.isDeal ? 8.0 : 0.0;
    final affordability = (1000 / (product.price + 25)).clamp(0, 18);
    return discount + dealBoost + affordability;
  }

  List<Product> _suggestedProducts(
    List<Product> compared,
    ShoppingBehaviorProvider behavior,
  ) {
    if (_allProducts.isEmpty) return [];

    final anchorCategory = compared.isNotEmpty ? compared.first.category.toLowerCase() : null;

    final candidates = _allProducts.where((p) {
      if (behavior.compareIds.contains(p.id)) return false;
      if (anchorCategory == null || anchorCategory.isEmpty) return true;
      return p.category.toLowerCase() == anchorCategory;
    }).toList();

    candidates.sort((a, b) {
      final aScore = _valueScore(a) + ((a.discountPercent ?? 0) * 0.2);
      final bScore = _valueScore(b) + ((b.discountPercent ?? 0) * 0.2);
      return bScore.compareTo(aScore);
    });

    return candidates.take(6).toList();
  }

  Future<void> _copyCompareSummary(List<Product> compared) async {
    if (compared.length < 2) return;

    final ranked = [...compared]
      ..sort((a, b) => _valueScore(b).compareTo(_valueScore(a)));

    final lines = <String>[
      'Product comparison (${compared.length} items):',
      '',
      ...ranked.asMap().entries.map((entry) {
        final index = entry.key + 1;
        final p = entry.value;
        return '$index. ${p.name} - \$${p.price.toStringAsFixed(2)} '
            '(discount: ${p.discountPercent ?? 0}%, score: ${_valueScore(p).toStringAsFixed(1)})';
      }),
      '',
      'Top pick: ${ranked.first.name}',
    ];

    await Clipboard.setData(ClipboardData(text: lines.join('\n')));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Compare summary copied to clipboard'),
        duration: Duration(seconds: 2),
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    _loadProducts();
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
        final compared = _allProducts
            .where((p) => behavior.compareIds.contains(p.id))
            .toList();

        if (_rankingMode == 'best_value') {
          compared.sort((a, b) => _valueScore(b).compareTo(_valueScore(a)));
        }

        final topValueEntries = compared
          .map((p) => MapEntry(p.id, _valueScore(p)))
          .toList();
        topValueEntries.sort((a, b) => b.value.compareTo(a.value));
        final topValueProductId = topValueEntries.isEmpty ? null : topValueEntries.first.key;
        final suggestions = _suggestedProducts(compared, behavior);

        return Scaffold(
          backgroundColor: Theme.of(context).canvasColor,
          appBar: AppBar(
            title: const Text('Compare Products'),
            backgroundColor: Theme.of(context).canvasColor,
            actions: [
              if (compared.length >= 2)
                IconButton(
                  tooltip: 'Copy summary',
                  onPressed: () => _copyCompareSummary(compared),
                  icon: const Icon(Icons.ios_share_outlined),
                ),
              if (compared.isNotEmpty)
                IconButton(
                  tooltip: 'Clear compare list',
                  onPressed: () => behavior.clearCompare(),
                  icon: const Icon(Icons.delete_sweep_outlined),
                ),
            ],
          ),
          body: RefreshIndicator(
            onRefresh: _loadProducts,
            child: _loading
                ? ListView(
                    children: const [
                      SizedBox(height: 24),
                      Padding(
                        padding: EdgeInsets.symmetric(horizontal: 12),
                        child: ProductGridSkeleton(itemCount: 4),
                      ),
                    ],
                  )
                : compared.length < 2
                    ? ListView(
                        children: [
                          const SizedBox(height: 40),
                          const Padding(
                            padding: EdgeInsets.symmetric(horizontal: 12),
                            child: EmptyStateCard(
                              icon: Icons.balance,
                              title: 'Select at least 2 products',
                              subtitle:
                                  'Add products to compare from wishlist, recommendations, or product cards.',
                            ),
                          ),
                          if (suggestions.isNotEmpty) ...[
                            const SizedBox(height: 14),
                            const Padding(
                              padding: EdgeInsets.symmetric(horizontal: 12),
                              child: Text(
                                'Quick suggestions to compare',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            const SizedBox(height: 8),
                            SizedBox(
                              height: 150,
                              child: ListView.builder(
                                scrollDirection: Axis.horizontal,
                                padding: const EdgeInsets.symmetric(horizontal: 12),
                                itemCount: suggestions.length,
                                itemBuilder: (context, index) {
                                  final p = suggestions[index];
                                  return Container(
                                    width: 170,
                                    margin: const EdgeInsets.only(right: 10),
                                    decoration: BoxDecoration(
                                      color: Theme.of(context).cardColor,
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(color: Colors.white12),
                                    ),
                                    child: Padding(
                                      padding: const EdgeInsets.all(10),
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Expanded(
                                            child: CategoryProductImage(
                                              imageUrl: p.imageUrl,
                                              category: p.category,
                                              height: 62,
                                              fit: BoxFit.cover,
                                            ),
                                          ),
                                          const SizedBox(height: 8),
                                          Text(
                                            p.name,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                          Text(
                                            '\$${p.price.toStringAsFixed(2)}',
                                            style: const TextStyle(color: Colors.tealAccent),
                                          ),
                                          const SizedBox(height: 6),
                                          SizedBox(
                                            width: double.infinity,
                                            child: OutlinedButton(
                                              onPressed: () => behavior.addToCompareIds([p.id]),
                                              child: const Text('Add'),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ),
                          ],
                        ],
                      )
                    : ListView(
                        padding: const EdgeInsets.all(10),
                        children: [
                          Container(
                            margin: const EdgeInsets.only(bottom: 10),
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: Colors.indigo.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: Colors.indigoAccent),
                            ),
                            child: Text(
                              'Comparing ${compared.length} products side by side',
                              style: const TextStyle(color: Colors.white70),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                ChoiceChip(
                                  label: const Text('Default ranking'),
                                  selected: _rankingMode == 'default',
                                  selectedColor: Colors.deepPurpleAccent,
                                  backgroundColor: Theme.of(context).cardColor,
                                  labelStyle: TextStyle(
                                    color: _rankingMode == 'default'
                                        ? Colors.white
                                        : Colors.white70,
                                  ),
                                  onSelected: (_) {
                                    setState(() => _rankingMode = 'default');
                                  },
                                ),
                                ChoiceChip(
                                  label: const Text('Best value'),
                                  selected: _rankingMode == 'best_value',
                                  selectedColor: Colors.teal,
                                  backgroundColor: Theme.of(context).cardColor,
                                  labelStyle: TextStyle(
                                    color: _rankingMode == 'best_value'
                                        ? Colors.white
                                        : Colors.white70,
                                  ),
                                  onSelected: (_) {
                                    setState(() => _rankingMode = 'best_value');
                                  },
                                ),
                              ],
                            ),
                          ),
                          SizedBox(
                            height: 360,
                            child: ListView.builder(
                              scrollDirection: Axis.horizontal,
                              itemCount: compared.length,
                              itemBuilder: (context, index) {
                                final p = compared[index];
                                return _CompareColumn(
                                  product: p,
                                  valueScore: _valueScore(p),
                                  isTopValue: topValueProductId == p.id,
                                  onRemove: () => behavior.removeFromCompare(p.id),
                                );
                              },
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

class _CompareColumn extends StatelessWidget {
  final Product product;
  final double valueScore;
  final bool isTopValue;
  final VoidCallback onRemove;

  const _CompareColumn({
    required this.product,
    required this.valueScore,
    required this.isTopValue,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    final hasOriginal = product.originalPrice != null && product.originalPrice! > product.price;

    return Container(
      width: 220,
      margin: const EdgeInsets.only(right: 10),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ClipRRect(
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(12),
              topRight: Radius.circular(12),
            ),
            child: CategoryProductImage(
              imageUrl: product.imageUrl,
              category: product.category,
              height: 120,
              fit: BoxFit.cover,
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  product.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                if (isTopValue)
                  Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.teal.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Text(
                      'Best value pick',
                      style: TextStyle(
                        color: Colors.tealAccent,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                Text(
                  product.category,
                  style: const TextStyle(color: Colors.white70, fontSize: 12),
                ),
                const SizedBox(height: 8),
                Text(
                  '\$${product.price.toStringAsFixed(2)}',
                  style: const TextStyle(
                    color: Colors.tealAccent,
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
                if (hasOriginal) ...[
                  const SizedBox(height: 2),
                  Text(
                    '\$${product.originalPrice!.toStringAsFixed(2)}',
                    style: const TextStyle(
                      color: Colors.white54,
                      decoration: TextDecoration.lineThrough,
                      fontSize: 12,
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                _FeatureRow(
                  label: 'Discount',
                  value: (product.discountPercent ?? 0) > 0
                      ? '${product.discountPercent}%'
                      : 'No deal',
                ),
                _FeatureRow(
                  label: 'Deal status',
                  value: product.isDeal ? 'Active deal' : 'Standard',
                ),
                _FeatureRow(
                  label: 'Value score',
                  value: valueScore.toStringAsFixed(1),
                ),
                _FeatureRow(
                  label: 'Budget class',
                  value: product.price < 25
                      ? 'Low budget'
                      : product.price <= 100
                          ? 'Value range'
                          : product.price <= 500
                              ? 'Mid range'
                              : 'Premium',
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: onRemove,
                  icon: const Icon(Icons.remove_circle_outline),
                  label: const Text('Remove'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _FeatureRow extends StatelessWidget {
  final String label;
  final String value;

  const _FeatureRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 5),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: const TextStyle(color: Colors.white54, fontSize: 12),
            ),
          ),
          Text(
            value,
            style: const TextStyle(color: Colors.white, fontSize: 12),
          ),
        ],
      ),
    );
  }
}
