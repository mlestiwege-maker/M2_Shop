import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Product imagery with a branded gradient fallback.
///
/// Real product photos come from the backend (`/uploads/...` or a full URL).
/// When a product has no photo we show a category gradient + icon — never a
/// random stock photo pretending to be the product.
class CategoryProductImage extends StatelessWidget {
  final String imageUrl;
  final String category;
  final BoxFit fit;
  final double? width;
  final double? height;

  const CategoryProductImage({
    super.key,
    required this.imageUrl,
    required this.category,
    this.fit = BoxFit.cover,
    this.width,
    this.height,
  });

  List<Color> _gradientFor(String key) {
    switch (key) {
      case 'electronics':
      case 'electronic':
      case 'gadget':
      case 'gadgets':
      case 'electronic gadgets':
      case 'electronics gadgets':
        return const [Color(0xFF1D4ED8), Color(0xFF312E81)];
      case 'clothing':
      case 'fashion':
        return const [Color(0xFF9333EA), Color(0xFF500724)];
      case 'books':
      case 'book':
        return const [Color(0xFF7C3AED), Color(0xFF2E1065)];
      case 'toys':
      case 'toy':
        return const [Color(0xFFB45309), Color(0xFF451A03)];
      case 'furniture':
      case 'home & living':
      case 'home':
        return const [Color(0xFF0F766E), Color(0xFF042F2E)];
      case 'beauty':
        return const [Color(0xFFDB2777), Color(0xFF500724)];
      case 'sports':
      case 'sport':
        return const [Color(0xFF15803D), Color(0xFF052E16)];
      case 'food':
      case 'grocery':
        return const [Color(0xFFEA580C), Color(0xFF431407)];
      default:
        return const [Color(0xFF6D28D9), Color(0xFF2E1065)];
    }
  }

  IconData _iconFor(String key) {
    switch (key) {
      case 'electronics':
      case 'electronic':
      case 'gadget':
      case 'gadgets':
      case 'electronic gadgets':
      case 'electronics gadgets':
        return Icons.devices_rounded;
      case 'clothing':
      case 'fashion':
        return Icons.checkroom_rounded;
      case 'books':
      case 'book':
        return Icons.menu_book_rounded;
      case 'toys':
      case 'toy':
        return Icons.toys_rounded;
      case 'furniture':
      case 'home & living':
      case 'home':
        return Icons.chair_rounded;
      case 'beauty':
        return Icons.spa_rounded;
      case 'sports':
      case 'sport':
        return Icons.sports_soccer_rounded;
      case 'food':
      case 'grocery':
        return Icons.restaurant_rounded;
      default:
        return Icons.shopping_bag_rounded;
    }
  }

  Widget _visualFallback() {
    final key = category.trim().toLowerCase();
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: _gradientFor(key),
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        color: AppColors.surface,
      ),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(_iconFor(key), color: Colors.white.withValues(alpha: 0.9), size: 40),
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Text(
                category.trim().isEmpty ? 'M2 Shop' : category,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white70,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.4,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final normalized = imageUrl.trim();
    if (normalized.isEmpty || normalized.toLowerCase() == 'null') {
      return _visualFallback();
    }
    return Image.network(
      normalized,
      fit: fit,
      width: width,
      height: height,
      loadingBuilder: (context, child, progress) =>
          progress == null ? child : _visualFallback(),
      errorBuilder: (_, _, _) => _visualFallback(),
    );
  }
}
