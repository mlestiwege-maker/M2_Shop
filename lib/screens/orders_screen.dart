import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/order.dart';
import '../models/product.dart';
import '../providers/auth_provider.dart';
import '../providers/cart_provider.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../widgets/category_product_image.dart';
import '../utils/receipt_pdf.dart';
import '../widgets/state_panels.dart';
import 'login_screen.dart';

/// Order history + live tracking timeline. Staff (supplier/admin) accounts
/// see incoming orders and can advance their delivery status.
class OrdersScreen extends StatefulWidget {
  const OrdersScreen({super.key});

  @override
  State<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends State<OrdersScreen> {
  List<ShopOrder> _orders = const [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final auth = context.read<AuthProvider>();
    if (!auth.isAuthenticated) {
      setState(() => _loading = false);
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final orders = await ApiService.instance.fetchMyOrders(auth.token!);
      if (!mounted) return;
      setState(() {
        _orders = orders;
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

  Color _statusColor(String status) => switch (status) {
        'confirmed' => const Color(0xFF38BDF8),
        'packed' => const Color(0xFFF59E0B),
        'shipped' => AppColors.primaryLight,
        'delivered' => AppColors.success,
        'cancelled' => AppColors.danger,
        _ => AppColors.textSecondary,
      };

  String _statusLabel(String status) => status[0].toUpperCase() + status.substring(1);

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();

    if (!auth.isAuthenticated) {
      return Scaffold(
        appBar: AppBar(title: const Text('My Orders')),
        body: Padding(
          padding: const EdgeInsets.all(20),
          child: EmptyStateCard(
            icon: Icons.lock_outline_rounded,
            title: 'Sign in to see your orders',
            subtitle: 'Your order history and tracking live here once you sign in.',
            actionLabel: 'Sign in',
            onAction: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const LoginScreen()),
            ),
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(auth.isSupplier && !auth.isAdmin ? 'Incoming Orders' : 'My Orders'),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: AppColors.primaryLight))
          : _error != null
              ? Padding(
                  padding: const EdgeInsets.all(20),
                  child: ErrorStateCard(message: _error!, onRetry: _load),
                )
              : _orders.isEmpty
                  ? const Padding(
                      padding: EdgeInsets.all(20),
                      child: EmptyStateCard(
                        icon: Icons.receipt_long_outlined,
                        title: 'No orders yet',
                        subtitle: 'When you place an order it will show up here with tracking.',
                      ),
                    )
                  : RefreshIndicator(
                      color: AppColors.primaryLight,
                      onRefresh: _load,
                      child: ListView.separated(
                        padding: const EdgeInsets.all(16),
                        itemCount: _orders.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 12),
                        itemBuilder: (context, index) =>
                            _orderCard(_orders[index], auth),
                      ),
                    ),
    );
  }

  Widget _orderCard(ShopOrder order, AuthProvider auth) {
    final shortId =
        '#${order.id.length > 8 ? order.id.substring(order.id.length - 8) : order.id}';
    final date = order.createdAt;
    final dateLabel = date == null
        ? ''
        : '${date.day}/${date.month}/${date.year} · ${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';

    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () => _showOrderDetail(order, auth),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(shortId,
                      style: const TextStyle(
                          fontSize: 15.5, fontWeight: FontWeight.w800)),
                  const SizedBox(width: 4),
                  Text(dateLabel,
                      style: const TextStyle(
                          color: AppColors.textSecondary, fontSize: 12)),
                  const Spacer(),
                  _chip(_statusLabel(order.status), _statusColor(order.status)),
                ],
              ),
              const SizedBox(height: 12),
              ...order.items.take(3).map(
                    (item) => Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Row(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(10),
                            child: SizedBox(
                              width: 42,
                              height: 42,
                              child: CategoryProductImage(
                                imageUrl: item.imageUrl ?? '',
                                category: '',
                                fit: BoxFit.cover,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${item.name} × ${item.quantity}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontWeight: FontWeight.w600),
                                ),
                                if (item.variantLabel.isNotEmpty)
                                  Text(item.variantLabel,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                          color: AppColors.textSecondary, fontSize: 11.5)),
                              ],
                            ),
                          ),
                          Text(item.lineTotal.money,
                              style: const TextStyle(color: AppColors.textSecondary)),
                        ],
                      ),
                    ),
                  ),
              if (order.items.length > 3)
                Text('+ ${order.items.length - 3} more items',
                    style: const TextStyle(
                        color: AppColors.textSecondary, fontSize: 12.5)),
              const Divider(height: 20),
              Row(
                children: [
                  _chip(
                    order.paymentMethod == 'cod'
                        ? (order.paymentStatus == 'paid' ? 'Paid' : 'Pay on delivery')
                        : (order.paymentStatus == 'paid' ? 'Card · Paid' : 'Card · Pending'),
                    order.paymentStatus == 'paid'
                        ? AppColors.success
                        : AppColors.warning,
                  ),
                  const Spacer(),
                  Text(
                    order.total.money,
                    style: const TextStyle(
                        fontSize: 16.5, fontWeight: FontWeight.w800),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _chip(String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.5)),
      ),
      child: Text(label,
          style: TextStyle(
              color: color, fontSize: 11.5, fontWeight: FontWeight.w700)),
    );
  }

  Future<void> _showOrderDetail(ShopOrder order, AuthProvider auth) async {
    final canManage = auth.isSupplier;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) => _OrderDetailSheet(
        order: order,
        canManage: canManage,
        statusColor: _statusColor(order.status),
        onReceipt: () async {
          try {
            await shareReceiptPdf(order);
          } catch (e) {
            if (!mounted) return;
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('Could not create receipt: $e')),
            );
          }
        },
        onReorder: () async {
          final navigator = Navigator.of(sheetContext);
          final cart = context.read<CartProvider>();
          var added = 0;
          for (final item in order.items) {
            Product? fresh;
            try {
              fresh = await ApiService.instance.fetchProductById(item.productId);
            } catch (_) {
              fresh = null;
            }
            final product = fresh ??
                Product(
                  id: item.productId,
                  name: item.name,
                  price: item.priceAtPurchase,
                  imageUrl: item.imageUrl ?? '',
                  stock: 99,
                );
            if (product.stock <= 0 && fresh != null) continue;
            cart.addItem(product, quantity: item.quantity);
            added++;
          }
          navigator.pop();
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(added > 0
                  ? '$added item(s) added back to your cart.'
                  : 'Those items are currently unavailable.'),
              action: SnackBarAction(
                label: 'View cart',
                textColor: AppColors.primaryLight,
                onPressed: () => Navigator.pushNamed(context, '/cart'),
              ),
            ),
          );
        },
        onCancelOrder: (!canManage &&
                (order.status == 'confirmed' || order.status == 'packed'))
            ? () async {
                final navigator = Navigator.of(sheetContext);
                final messenger = ScaffoldMessenger.of(context);
                final confirm = await showDialog<bool>(
                  context: context,
                  builder: (dialogContext) => AlertDialog(
                    title: const Text('Cancel this order?'),
                    content: const Text(
                        'Items will return to stock and any loyalty points used will be refunded.'),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(dialogContext, false),
                        child: const Text('Keep order'),
                      ),
                      TextButton(
                        onPressed: () => Navigator.pop(dialogContext, true),
                        child: const Text('Cancel order',
                            style: TextStyle(color: AppColors.danger)),
                      ),
                    ],
                  ),
                );
                if (!(confirm ?? false)) return;
                try {
                  await ApiService.instance.cancelOrder(order.id, auth.token!);
                  navigator.pop();
                  _load();
                } catch (e) {
                  messenger.showSnackBar(
                    SnackBar(content: Text('Could not cancel order: $e')),
                  );
                }
              }
            : null,
        onAdvance: canManage
            ? (nextStatus) async {
                final navigator = Navigator.of(sheetContext);
                try {
                  await ApiService.instance.updateOrderStatus(
                    order.id,
                    nextStatus,
                    auth.token!,
                    trackingNumber: nextStatus == 'shipped'
                        ? 'M2-${order.id.substring(order.id.length - 6).toUpperCase()}'
                        : null,
                  );
                  navigator.pop();
                  _load();
                } catch (e) {
                  if (!mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Could not update order: $e')),
                  );
                }
              }
            : null,
      ),
    );
    _load();
  }
}

class _OrderDetailSheet extends StatelessWidget {
  const _OrderDetailSheet({
    required this.order,
    required this.canManage,
    required this.statusColor,
    this.onAdvance,
    this.onCancelOrder,
    this.onReorder,
    this.onReceipt,
  });

  final ShopOrder order;
  final bool canManage;
  final Color statusColor;
  final ValueChanged<String>? onAdvance;
  final VoidCallback? onCancelOrder;
  final VoidCallback? onReorder;
  final VoidCallback? onReceipt;

  String _formatDate(DateTime d) {
    const months = ['Jan','Feb','Mar','Apr','May','Jun','Jul','Aug','Sep','Oct','Nov','Dec'];
    return '${d.day} ${months[d.month - 1]} ${d.year}';
  }

  @override
  Widget build(BuildContext context) {
    final currentStep = ShopOrder.statusSteps.indexOf(order.status);
    final cancelled = order.status == 'cancelled';
    final nextStatus = currentStep >= 0 && currentStep < ShopOrder.statusSteps.length - 1
        ? ShopOrder.statusSteps[currentStep + 1]
        : null;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 44,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.border,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Order #${order.id.length > 8 ? order.id.substring(order.id.length - 8) : order.id}',
              style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 18),
            if (cancelled)
              Row(
                children: [
                  const Icon(Icons.cancel_outlined, color: AppColors.danger),
                  const SizedBox(width: 8),
                  const Text('This order was cancelled.',
                      style: TextStyle(color: AppColors.danger, fontWeight: FontWeight.w600)),
                ],
              )
            else
              ...ShopOrder.statusSteps.asMap().entries.map((entry) {
                final i = entry.key;
                final done = currentStep >= i;
                final label = entry.value[0].toUpperCase() + entry.value.substring(1);
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  child: Row(
                    children: [
                      Icon(
                        done ? Icons.check_circle_rounded : Icons.circle_outlined,
                        color: done ? AppColors.success : AppColors.textSecondary,
                        size: 20,
                      ),
                      const SizedBox(width: 10),
                      Text(label,
                          style: TextStyle(
                            fontWeight: done ? FontWeight.w700 : FontWeight.w500,
                            color: done ? Colors.white : AppColors.textSecondary,
                          )),
                      if (i == currentStep)
                        Padding(
                          padding: const EdgeInsets.only(left: 8),
                          child: Text('current',
                              style: TextStyle(color: statusColor, fontSize: 12)),
                        ),
                    ],
                  ),
                );
              }),
            if (order.trackingNumber != null) ...[
              const SizedBox(height: 14),
              Row(
                children: [
                  const Icon(Icons.local_shipping_outlined,
                      color: AppColors.primaryLight, size: 18),
                  const SizedBox(width: 8),
                  Text('Tracking: ${order.trackingNumber}',
                      style: const TextStyle(fontWeight: FontWeight.w600)),
                ],
              ),
            ],
            const SizedBox(height: 14),
            Text('Deliver to: ${order.shippingAddress.summary}',
                style: const TextStyle(color: AppColors.textSecondary)),
            if (order.estimatedDeliveryAt != null) ...[
              const SizedBox(height: 6),
              Text(
                'Estimated delivery: ${_formatDate(order.estimatedDeliveryAt!)}',
                style: const TextStyle(
                    color: AppColors.primaryLight, fontWeight: FontWeight.w600),
              ),
            ],
            if (order.loyaltyDiscount > 0) ...[
              const SizedBox(height: 6),
              Text(
                'Loyalty: -${order.loyaltyDiscount.money} (${order.loyaltyPointsRedeemed} pts)',
                style: const TextStyle(color: AppColors.success),
              ),
            ],
            const SizedBox(height: 18),
            ...order.items.map(
              (item) => Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${item.name} × ${item.quantity}${item.variantLabel.isEmpty ? '' : ' (${item.variantLabel})'}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    Text(item.lineTotal.money,
                        style: const TextStyle(fontWeight: FontWeight.w600)),
                  ],
                ),
              ),
            ),
            const Divider(height: 20),
            Row(
              children: [
                const Text('Total paid / due',
                    style: TextStyle(color: AppColors.textSecondary)),
                const Spacer(),
                Text(order.total.money,
                    style: const TextStyle(
                        fontSize: 17, fontWeight: FontWeight.w800)),
              ],
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                if (onReceipt != null)
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: onReceipt,
                      icon: const Icon(Icons.receipt_long_outlined, size: 17),
                      label: const Text('Receipt'),
                    ),
                  ),
                if (onReceipt != null && onReorder != null)
                  const SizedBox(width: 10),
                if (onReorder != null)
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: onReorder,
                      icon: const Icon(Icons.replay_rounded, size: 17),
                      label: const Text('Reorder'),
                    ),
                  ),
              ],
            ),
            if (onCancelOrder != null) ...[
              const SizedBox(height: 10),
              TextButton(
                onPressed: onCancelOrder,
                style: TextButton.styleFrom(foregroundColor: AppColors.danger),
                child: const Text('Cancel this order'),
              ),
            ],
            if (canManage && nextStatus != null) ...[
              const SizedBox(height: 18),
              FilledButton(
                onPressed: () => onAdvance?.call(nextStatus),
                child: Text('Mark as ${nextStatus[0].toUpperCase()}${nextStatus.substring(1)}'),
              ),
            ],
            if (canManage && !cancelled) ...[
              const SizedBox(height: 8),
              TextButton(
                onPressed: () => onAdvance?.call('cancelled'),
                style: TextButton.styleFrom(foregroundColor: AppColors.danger),
                child: const Text('Cancel order'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
