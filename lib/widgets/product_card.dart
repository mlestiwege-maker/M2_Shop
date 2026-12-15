import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/product.dart';
import '../providers/cart_provider.dart';
import '../providers/shopping_behavior_provider.dart';
import '../theme/app_theme.dart';
import 'category_product_image.dart';
import 'rating_stars.dart';

/// Premium dark product card: photo, wishlist heart, rating, price and a
/// gradient "Add" pill — matching the M2 mockups.
class ProductCard extends StatelessWidget {
  const ProductCard({
    super.key,
    required this.product,
    required this.onTap,
    this.compact = false,
  });

  final Product product;
  final VoidCallback onTap;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final behavior = context.watch<ShoppingBehaviorProvider>();
    final wishlisted = behavior.isWishlisted(product.id);
    final discount = product.effectiveDiscountPercent;

    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: AppColors.border),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Hero(
                      tag: 'product-${product.id}',
                      child: CategoryProductImage(
                        imageUrl: product.imageUrl,
                        category: product.category,
                        fit: BoxFit.cover,
                      ),
                    ),
                    if (discount > 0)
                      Positioned(
                        top: 8,
                        left: 8,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                          decoration: BoxDecoration(
                            gradient: AppColors.gradientCta,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            '-$discount%',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    Positioned(
                      top: 6,
                      right: 6,
                      child: Material(
                        color: Colors.black.withValues(alpha: 0.45),
                        shape: const CircleBorder(),
                        child: InkWell(
                          customBorder: const CircleBorder(),
                          onTap: () => behavior.toggleWishlist(product),
                          child: SizedBox(
                            width: 32,
                            height: 32,
                            child: Icon(
                              wishlisted ? Icons.favorite : Icons.favorite_border,
                              size: 17,
                              color: wishlisted ? const Color(0xFFF472B6) : Colors.white,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      product.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      product.category,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: AppColors.textSecondary, fontSize: 12),
                    ),
                    if (!compact && product.ratingCount > 0) ...[
                      const SizedBox(height: 5),
                      Row(
                        children: [
                          RatingStars(rating: product.ratingAverage, size: 13),
                          const SizedBox(width: 5),
                          Text(
                            '${product.ratingAverage.toStringAsFixed(1)} (${product.ratingCount})',
                            style: const TextStyle(
                                color: AppColors.textSecondary, fontSize: 11),
                          ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                product.price.money,
                                style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              if (product.hasDiscount)
                                Text(
                                  product.originalPrice!.money,
                                  style: const TextStyle(
                                    color: AppColors.textSecondary,
                                    fontSize: 11.5,
                                    decoration: TextDecoration.lineThrough,
                                  ),
                                ),
                            ],
                          ),
                        ),
                        _AddButton(product: product),
                      ],
                    ),
                    if (!product.inStock && !product.id.startsWith('demo_'))
                      const Padding(
                        padding: EdgeInsets.only(top: 6),
                        child: Text(
                          'Out of stock',
                          style: TextStyle(color: AppColors.danger, fontSize: 11.5),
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
  }
}

class _AddButton extends StatelessWidget {
  const _AddButton({required this.product});

  final Product product;

  @override
  Widget build(BuildContext context) {
    final cart = context.read<CartProvider>();
    final soldOut = !product.inStock && !product.id.startsWith('demo_');
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: soldOut ? null : AppColors.gradientCta,
        color: soldOut ? AppColors.surfaceAlt : null,
        borderRadius: BorderRadius.circular(999),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: soldOut
            ? null
            : () {
                cart.addItem(product);
                ScaffoldMessenger.of(context)
                  ..hideCurrentSnackBar()
                  ..showSnackBar(
                    SnackBar(
                      content: Text('${product.name} added to cart'),
                      duration: const Duration(milliseconds: 1200),
                      action: SnackBarAction(
                        label: 'View cart',
                        textColor: AppColors.primaryLight,
                        onPressed: () =>
                            Navigator.pushNamed(context, '/cart'),
                      ),
                    ),
                  );
              },
        child: const Padding(
          padding: EdgeInsets.symmetric(horizontal: 13, vertical: 7),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.add, size: 15, color: Colors.white),
              SizedBox(width: 3),
              Text('Add',
                  style: TextStyle(
                      color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.w700)),
            ],
          ),
        ),
      ),
    );
  }
}
