import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/cart_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/category_product_image.dart';
import '../widgets/gradient_button.dart';
import '../widgets/quantity_stepper.dart';
import '../widgets/state_panels.dart';
import 'checkout_screen.dart';

/// Cart with quantity steppers, remove, and a price summary card.
class CartScreen extends StatelessWidget {
  const CartScreen({super.key});

  static const double deliveryFee = 6.99;
  static const double freeAbove = 100;

  @override
  Widget build(BuildContext context) {
    final cart = context.watch<CartProvider>();
    final isEmbedded = ModalRoute.of(context)?.settings.name == null ||
        !Navigator.canPop(context);

    final body = cart.itemCount == 0
        ? const Padding(
            padding: EdgeInsets.all(20),
            child: EmptyStateCard(
              icon: Icons.shopping_cart_outlined,
              title: 'Your cart is empty',
              subtitle: 'Add products from the shop and they will appear here.',
            ),
          )
        : Column(
            children: [
              Expanded(
                child: ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                  itemCount: cart.items.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 12),
                  itemBuilder: (context, index) {
                    final entry = cart.items.entries.elementAt(index);
                    final product = entry.value['product'];
                    final quantity = (entry.value['quantity'] as int?) ?? 1;
                    return Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(14),
                            child: SizedBox(
                              width: 76,
                              height: 76,
                              child: CategoryProductImage(
                                imageUrl: product.imageUrl,
                                category: product.category,
                                fit: BoxFit.cover,
                              ),
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        product.name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 15.5,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                    IconButton(
                                      tooltip: 'Remove item',
                                      padding: EdgeInsets.zero,
                                      constraints: const BoxConstraints(),
                                      icon: const Icon(Icons.delete_outline_rounded,
                                          color: AppColors.danger, size: 20),
                                      onPressed: () => cart.removeItem(entry.key),
                                    ),
                                  ],
                                ),
                                Text(
                                  '${product.price.money} each',
                                  style: const TextStyle(
                                      color: AppColors.textSecondary, fontSize: 12.5),
                                ),
                                const SizedBox(height: 10),
                                Row(
                                  children: [
                                    QuantityStepper(
                                      quantity: quantity,
                                      min: 0,
                                      max: product.stock > 0 ? product.stock : 99,
                                      onChanged: (v) => cart.setQuantity(entry.key, v),
                                    ),
                                    const Spacer(),
                                    Text(
                                      (product.price * quantity).money,
                                      style: const TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
              Container(
                margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: AppColors.border),
                ),
                child: Column(
                  children: [
                    _summaryRow('Subtotal', cart.totalPrice.money),
                    const SizedBox(height: 6),
                    _summaryRow(
                      'Delivery',
                      cart.totalPrice >= freeAbove
                          ? 'FREE'
                          : deliveryFee.money,
                      valueColor: cart.totalPrice >= freeAbove
                          ? AppColors.success
                          : null,
                    ),
                    if (cart.totalPrice < freeAbove)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          'Add ${(freeAbove - cart.totalPrice).money} more for free delivery',
                          style: const TextStyle(
                              color: AppColors.primaryLight, fontSize: 12.5),
                        ),
                      ),
                    const Divider(height: 22),
                    Row(
                      children: [
                        const Text('Total',
                            style: TextStyle(
                                fontSize: 17, fontWeight: FontWeight.w700)),
                        const Spacer(),
                        Text(
                          (cart.totalPrice +
                                  (cart.totalPrice >= freeAbove ? 0 : deliveryFee))
                              .money,
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            color: AppColors.primaryLight,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    GradientButton(
                      label: 'Checkout',
                      icon: Icons.arrow_forward_rounded,
                      onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (_) => const CheckoutScreen()),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );

    if (isEmbedded) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('Your Cart'),
          actions: [
            if (cart.itemCount > 0)
              IconButton(
                tooltip: 'Clear cart',
                icon: const Icon(Icons.delete_outline_rounded),
                onPressed: () async {
                  final confirm = await showDialog<bool>(
                    context: context,
                    builder: (dialogContext) => AlertDialog(
                      title: const Text('Clear cart?'),
                      content: const Text(
                          'All items will be removed from your cart.'),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(dialogContext, false),
                          child: const Text('Cancel'),
                        ),
                        TextButton(
                          onPressed: () => Navigator.pop(dialogContext, true),
                          child: const Text('Clear',
                              style: TextStyle(color: AppColors.danger)),
                        ),
                      ],
                    ),
                  );
                  if (confirm ?? false) cart.clearCart();
                },
              ),
          ],
        ),
        body: body,
      );
    }
    return body;
  }

  Widget _summaryRow(String label, String value, {Color? valueColor}) {
    return Row(
      children: [
        Text(label,
            style: const TextStyle(color: AppColors.textSecondary, fontSize: 14)),
        const Spacer(),
        Text(value,
            style: TextStyle(
              fontWeight: FontWeight.w700,
              color: valueColor ?? Colors.white,
            )),
      ],
    );
  }
}
