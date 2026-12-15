import 'package:flutter/material.dart';

import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../widgets/responsive_grid.dart';
import '../widgets/state_panels.dart';
import 'product_list_screen.dart';

/// Category grid with live product counts (from /api/categories).
class CategoriesScreen extends StatefulWidget {
  const CategoriesScreen({super.key});

  @override
  State<CategoriesScreen> createState() => _CategoriesScreenState();
}

class _CategoriesScreenState extends State<CategoriesScreen> {
  late Future<List<Map<String, dynamic>>> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<List<Map<String, dynamic>>> _load() async {
    try {
      final infos = await ApiService.instance.fetchCategoryInfos();
      final withData = infos.where((c) => (c['name']?.toString() ?? '').isNotEmpty).toList();
      if (withData.isNotEmpty) return withData;
    } catch (_) {
      // fall through to deriving from the product catalogue
    }
    final products = await ApiService.instance.fetchProducts();
    final counts = <String, int>{};
    for (final p in products) {
      counts[p.category] = (counts[p.category] ?? 0) + 1;
    }
    return counts.entries
        .map((e) => {'name': e.key, 'icon': 'shopping_bag', 'productCount': e.value})
        .toList()
      ..sort((a, b) => (a['name'] as String).compareTo(b['name'] as String));
  }

  static IconData _iconFor(String? key) {
    switch ((key ?? '').toLowerCase()) {
      case 'devices':
      case 'electronics':
        return Icons.devices_rounded;
      case 'checkroom':
      case 'fashion':
      case 'clothing':
        return Icons.checkroom_rounded;
      case 'chair':
      case 'home & living':
      case 'home':
      case 'furniture':
        return Icons.chair_rounded;
      case 'spa':
      case 'beauty':
        return Icons.spa_rounded;
      case 'sports_soccer':
      case 'sports':
        return Icons.sports_soccer_rounded;
      case 'menu_book':
      case 'books':
        return Icons.menu_book_rounded;
      case 'toys':
        return Icons.toys_rounded;
      case 'restaurant':
      case 'food':
      case 'grocery':
        return Icons.restaurant_rounded;
      default:
        return Icons.shopping_bag_rounded;
    }
  }

  static List<Color> _gradientFor(int index) {
    const palette = [
      [Color(0xFF6D28D9), Color(0xFF4C1D95)],
      [Color(0xFF2563EB), Color(0xFF1E3A8A)],
      [Color(0xFFDB2777), Color(0xFF831843)],
      [Color(0xFF059669), Color(0xFF064E3B)],
      [Color(0xFFEA580C), Color(0xFF7C2D12)],
      [Color(0xFF7C3AED), Color(0xFF581C87)],
      [Color(0xFF0891B2), Color(0xFF164E63)],
      [Color(0xFFCA8A04), Color(0xFF713F12)],
    ];
    return palette[index % palette.length];
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Categories')),
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(color: AppColors.primaryLight),
            );
          }
          if (snapshot.hasError) {
            return Padding(
              padding: const EdgeInsets.all(20),
              child: ErrorStateCard(
                message: '${snapshot.error}',
                onRetry: () => setState(() => _future = _load()),
              ),
            );
          }
          final categories = snapshot.data ?? const <Map<String, dynamic>>[];
          if (categories.isEmpty) {
            return const Padding(
              padding: EdgeInsets.all(20),
              child: EmptyStateCard(
                icon: Icons.category_outlined,
                title: 'No categories yet',
                subtitle: 'Categories will appear here once products are added.',
              ),
            );
          }
          return GridView.builder(
            padding: const EdgeInsets.all(16),
            gridDelegate: ResponsiveProductGrid.delegate(
              context,
              minChildWidth: 160,
              childAspectRatio: 1.15,
            ),
            itemCount: categories.length,
            itemBuilder: (context, index) {
              final category = categories[index];
              final name = category['name']?.toString() ?? 'Category';
              final count = (category['productCount'] as num?)?.toInt() ?? 0;
              final gradient = _gradientFor(index);
              return Material(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(20),
                child: InkWell(
                  borderRadius: BorderRadius.circular(20),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => ProductListScreen(initialCategory: name),
                    ),
                  ),
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: AppColors.border),
                    ),
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 52,
                          height: 52,
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: gradient,
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Icon(
                            _iconFor(category['icon']?.toString()),
                            color: Colors.white,
                            size: 26,
                          ),
                        ),
                        const Spacer(),
                        Text(
                          name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontSize: 16, fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          count == 1 ? '1 product' : '$count products',
                          style: const TextStyle(
                              color: AppColors.textSecondary, fontSize: 12.5),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
