import 'package:flutter/material.dart';

import '../models/order.dart';
import '../theme/app_theme.dart';
import '../widgets/gradient_button.dart';
import 'main_screen.dart';
import 'orders_screen.dart';

/// Shown only after the backend has created a real order.
class OrderSuccessScreen extends StatelessWidget {
  const OrderSuccessScreen({
    super.key,
    required this.order,
    required this.paid,
  });

  final ShopOrder order;
  final bool paid;

  @override
  Widget build(BuildContext context) {
    final isCod = order.paymentMethod == 'cod';
    final isBank = order.paymentMethod == 'bank_transfer';
    final methodLabel = switch (order.paymentMethod) {
      'card' => paid ? 'Card · Paid' : 'Card · Pending',
      'ecocash' => paid ? 'EcoCash · Paid' : 'EcoCash · Pending',
      'onemoney' => paid ? 'OneMoney · Paid' : 'OneMoney · Pending',
      'innbucks' => paid ? 'InnBucks · Paid' : 'InnBucks · Pending',
      'bank_transfer' => 'Bank Transfer · Instructions sent',
      _ => 'Cash on Delivery',
    };
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 96,
                  height: 96,
                  decoration: BoxDecoration(
                    gradient: AppColors.gradientPrimary,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.primary.withValues(alpha: 0.45),
                        blurRadius: 28,
                        offset: const Offset(0, 10),
                      ),
                    ],
                  ),
                  child: const Icon(Icons.check_rounded,
                      color: Colors.white, size: 52),
                ),
              ),
              const SizedBox(height: 26),
              const Text(
                'Order placed!',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 27, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 10),
              Text(
                paid
                    ? 'Payment confirmed. We are preparing your order.'
                    : isCod
                        ? 'Pay ${order.total.money} in cash when your order arrives.'
                        : isBank
                            ? 'Please complete your bank transfer using the details from our support team. Your order ships once payment is confirmed.'
                            : 'Your order is saved. Complete the payment to confirm it — you can check its status any time in My Orders.',
                textAlign: TextAlign.center,
                style: const TextStyle(
                    color: AppColors.textSecondary, height: 1.5),
              ),
              const SizedBox(height: 22),
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: AppColors.border),
                ),
                child: Column(
                  children: [
                    _row('Order ID',
                        '#${order.id.length > 8 ? order.id.substring(order.id.length - 8) : order.id}'),
                    const SizedBox(height: 8),
                    _row('Items', '${order.itemCount}'),
                    const SizedBox(height: 8),
                    _row('Payment', methodLabel),
                    const SizedBox(height: 8),
                    _row('Total', order.total.money, bold: true),
                  ],
                ),
              ),
              const SizedBox(height: 28),
              GradientButton(
                label: 'Track my order',
                icon: Icons.local_shipping_outlined,
                onPressed: () => Navigator.pushReplacement(
                  context,
                  MaterialPageRoute(builder: (_) => const OrdersScreen()),
                ),
              ),
              const SizedBox(height: 12),
              OutlinedButton(
                onPressed: () => Navigator.pushAndRemoveUntil(
                  context,
                  MaterialPageRoute(builder: (_) => const MainScreen()),
                  (route) => false,
                ),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(52),
                ),
                child: const Text('Continue shopping'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _row(String label, String value, {bool bold = false}) {
    return Row(
      children: [
        Text(label, style: const TextStyle(color: AppColors.textSecondary)),
        const Spacer(),
        Text(value,
            style: TextStyle(
              fontWeight: bold ? FontWeight.w800 : FontWeight.w600,
              fontSize: bold ? 16 : 14,
            )),
      ],
    );
  }
}
