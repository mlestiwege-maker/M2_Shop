import 'package:flutter/material.dart';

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

  String _categoryPhotoUrl(String categoryKey) {
    switch (categoryKey) {
      case 'electronics':
      case 'electronic':
      case 'gadget':
      case 'gadgets':
      case 'electronic gadgets':
      case 'electronics gadgets':
        return 'https://picsum.photos/seed/m2-electronics/1200/900';
      case 'clothing':
        return 'https://picsum.photos/seed/m2-clothing/1200/900';
      case 'books':
        return 'https://picsum.photos/seed/m2-books/1200/900';
      case 'toys':
        return 'https://picsum.photos/seed/m2-toys/1200/900';
      case 'furniture':
        return 'https://picsum.photos/seed/m2-furniture/1200/900';
      case 'beauty':
        return 'https://picsum.photos/seed/m2-beauty/1200/900';
      case 'sports':
        return 'https://picsum.photos/seed/m2-sports/1200/900';
      case 'food':
        return 'https://picsum.photos/seed/m2-food/1200/900';
      default:
        return 'https://picsum.photos/seed/m2-general/1200/900';
    }
  }

  List<Color> _categoryGradient(String categoryKey) {
    switch (categoryKey) {
      case 'electronics':
      case 'electronic':
      case 'gadget':
      case 'gadgets':
        return const [Color(0xFF1D4ED8), Color(0xFF312E81)];
      case 'clothing':
        return const [Color(0xFFDB2777), Color(0xFF831843)];
      case 'books':
        return const [Color(0xFF7C3AED), Color(0xFF4C1D95)];
      case 'toys':
        return const [Color(0xFFF59E0B), Color(0xFF92400E)];
      case 'furniture':
        return const [Color(0xFF14B8A6), Color(0xFF115E59)];
      case 'beauty':
        return const [Color(0xFFEC4899), Color(0xFF9D174D)];
      case 'sports':
        return const [Color(0xFF22C55E), Color(0xFF14532D)];
      case 'food':
        return const [Color(0xFFF97316), Color(0xFF7C2D12)];
      default:
        return const [Color(0xFF6366F1), Color(0xFF312E81)];
    }
  }

  IconData _categoryIcon(String categoryKey) {
    switch (categoryKey) {
      case 'electronics':
      case 'electronic':
      case 'gadget':
      case 'gadgets':
        return Icons.devices;
      case 'clothing':
        return Icons.checkroom;
      case 'books':
        return Icons.menu_book;
      case 'toys':
        return Icons.toys;
      case 'furniture':
        return Icons.chair;
      case 'beauty':
        return Icons.spa;
      case 'sports':
        return Icons.sports_soccer;
      case 'food':
        return Icons.restaurant;
      default:
        return Icons.shopping_bag;
    }
  }

  Widget _visualFallback() {
    final categoryKey = category.trim().toLowerCase();
    final gradient = _categoryGradient(categoryKey);
    final icon = _categoryIcon(categoryKey);

    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: gradient,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: Colors.white, size: 34),
            const SizedBox(height: 6),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Text(
                category.trim().isEmpty ? 'Product' : category,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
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
    final categoryKey = category.trim().toLowerCase();
    final normalized = imageUrl.trim();

    if (normalized.isEmpty || normalized.toLowerCase() == 'null') {
      final categoryPhoto = _categoryPhotoUrl(categoryKey);
      return Image.network(
        categoryPhoto,
        fit: fit,
        width: width,
        height: height,
        loadingBuilder: (context, child, progress) {
          if (progress == null) return child;
          return _visualFallback();
        },
        errorBuilder: (_, __, ___) => _visualFallback(),
      );
    }

    return Image.network(
      normalized,
      fit: fit,
      width: width,
      height: height,
      loadingBuilder: (context, child, progress) {
        if (progress == null) return child;
        return _visualFallback();
      },
      errorBuilder: (_, __, ___) => _visualFallback(),
    );
  }
}
