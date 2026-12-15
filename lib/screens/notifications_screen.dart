import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/app_notification.dart';
import '../models/product.dart';
import '../providers/auth_provider.dart';
import '../providers/shopping_behavior_provider.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../widgets/state_panels.dart';
import 'login_screen.dart';
import 'product_detail_screen.dart';

/// Notification centre.
///
/// Server notifications (order/payment/delivery/question/promo) come from
/// the API. Price-drop and back-in-stock alerts are computed on-device by
/// comparing current wishlist prices/stock against the snapshots taken when
/// each product was wishlisted.
class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  bool _orderUpdates = true;
  bool _offers = true;
  List<AppNotification> _notifications = const [];
  List<Product> _wishlistAlerts = const [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadPrefs();
    _load();
  }

  Future<void> _loadPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _orderUpdates = prefs.getBool('notif_order_updates') ?? true;
      _offers = prefs.getBool('notif_offers') ?? true;
    });
  }

  Future<void> _setPref(String key, bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(key, value);
  }

  Future<void> _load() async {
    final auth = context.read<AuthProvider>();
    if (!auth.isAuthenticated) {
      if (mounted) setState(() => _loading = false);
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final results = await Future.wait([
        ApiService.instance.fetchNotifications(auth.token!),
        ApiService.instance.fetchProducts(),
      ]);
      if (!mounted) return;
      setState(() {
        _notifications = results[0] as List<AppNotification>;
        _wishlistAlerts = results[1] as List<Product>;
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

  Future<void> _markAllRead() async {
    final auth = context.read<AuthProvider>();
    if (!auth.isAuthenticated) return;
    try {
      await ApiService.instance.markAllNotificationsRead(auth.token!);
      if (!mounted) return;
      setState(() {
        _notifications = _notifications
            .map((n) => AppNotification(
                  id: n.id,
                  type: n.type,
                  title: n.title,
                  body: n.body,
                  isRead: true,
                  createdAt: n.createdAt,
                ))
            .toList();
      });
    } catch (_) {
      // Non-fatal: the UI already reflects the optimistic state.
    }
  }

  bool _visible(AppNotification n) {
    if (n.type == 'promo') return _offers;
    if (['order', 'payment', 'delivery', 'question'].contains(n.type)) {
      return _orderUpdates;
    }
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final behavior = context.watch<ShoppingBehaviorProvider>();

    if (!auth.isAuthenticated) {
      return Scaffold(
        appBar: AppBar(title: const Text('Notifications')),
        body: Padding(
          padding: const EdgeInsets.all(20),
          child: EmptyStateCard(
            icon: Icons.notifications_none_rounded,
            title: 'Sign in for notifications',
            subtitle: 'Order updates, price drops and offers will be listed here.',
            actionLabel: 'Sign in',
            onAction: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const LoginScreen()),
            ),
          ),
        ),
      );
    }

    final visible = _notifications.where(_visible).toList();
    final unread = visible.where((n) => !n.isRead).length;

    // Local wishlist alerts from snapshots.
    final snapshots = behavior.wishlistSnapshots;
    final byId = {for (final p in _wishlistAlerts) p.id: p};
    final priceDrops = <Product>[];
    final backInStock = <Product>[];
    if (_offers) {
      for (final entry in snapshots.entries) {
        final product = byId[entry.key];
        if (product == null) continue;
        final savedPrice = (entry.value['price'] as num?)?.toDouble();
        final savedStock = (entry.value['stock'] as num?)?.toInt() ?? 0;
        if (savedPrice != null && product.price < savedPrice) {
          priceDrops.add(product);
        } else if (savedStock == 0 && product.stock > 0) {
          backInStock.add(product);
        }
      }
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Notifications'),
        actions: [
          if (unread > 0)
            TextButton(
              onPressed: _markAllRead,
              child: const Text('Mark all read'),
            ),
        ],
      ),
      body: _loading
          ? const Center(
              child: CircularProgressIndicator(color: AppColors.primaryLight))
          : _error != null
              ? Padding(
                  padding: const EdgeInsets.all(20),
                  child: ErrorStateCard(message: _error!, onRetry: _load),
                )
              : RefreshIndicator(
                  color: AppColors.primaryLight,
                  onRefresh: _load,
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
                    children: [
                      _toggle(
                        icon: Icons.local_shipping_outlined,
                        title: 'Order updates',
                        subtitle: 'Status changes and tracking for your orders',
                        value: _orderUpdates,
                        onChanged: (v) {
                          setState(() => _orderUpdates = v);
                          _setPref('notif_order_updates', v);
                        },
                      ),
                      _toggle(
                        icon: Icons.discount_outlined,
                        title: 'Offers & deals',
                        subtitle: 'Promotions, price drops and back-in-stock alerts',
                        value: _offers,
                        onChanged: (v) {
                          setState(() => _offers = v);
                          _setPref('notif_offers', v);
                        },
                      ),
                      if (priceDrops.isNotEmpty || backInStock.isNotEmpty) ...[
                        const SizedBox(height: 18),
                        const _SectionTitle('Wishlist alerts'),
                        const SizedBox(height: 10),
                        ...priceDrops.map((p) => _alertTile(
                              icon: Icons.trending_down_rounded,
                              color: AppColors.success,
                              title: '${p.name} dropped in price',
                              subtitle:
                                  'Now ${p.price.money} (was ${snapshots[p.id]?['price']})',
                              onTap: () => _openProduct(p),
                            )),
                        ...backInStock.map((p) => _alertTile(
                              icon: Icons.inventory_2_outlined,
                              color: AppColors.primaryLight,
                              title: '${p.name} is back in stock',
                              subtitle: 'Grab it before it sells out again.',
                              onTap: () => _openProduct(p),
                            )),
                      ],
                      const SizedBox(height: 18),
                      const _SectionTitle('Latest updates'),
                      const SizedBox(height: 10),
                      if (visible.isEmpty)
                        const Text(
                          'No notifications yet. Order confirmations, payment updates and offers will appear here.',
                          style: TextStyle(color: AppColors.textSecondary, height: 1.5),
                        )
                      else
                        ...visible.map(_notificationTile),
                      const SizedBox(height: 14),
                      const Text(
                        'Push notifications activate once the server is connected to Firebase (FCM); until then this inbox is the reliable source.',
                        style: TextStyle(color: AppColors.textSecondary, fontSize: 12.5, height: 1.5),
                      ),
                    ],
                  ),
                ),
    );
  }

  void _openProduct(Product product) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => ProductDetailScreen(product: product)),
    );
  }

  Widget _notificationTile(AppNotification n) {
    final (icon, color) = switch (n.type) {
      'payment' => (Icons.payments_outlined, AppColors.success),
      'delivery' => (Icons.local_shipping_outlined, AppColors.primaryLight),
      'promo' => (Icons.discount_outlined, AppColors.warning),
      'question' => (Icons.help_outline_rounded, const Color(0xFF38BDF8)),
      _ => (Icons.receipt_long_outlined, AppColors.primaryLight),
    };
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: n.isRead ? AppColors.surface : AppColors.surfaceAlt,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: color, size: 21),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(n.title,
                          style: const TextStyle(fontWeight: FontWeight.w700)),
                    ),
                    if (!n.isRead)
                      Container(
                        width: 9,
                        height: 9,
                        decoration: const BoxDecoration(
                          color: AppColors.primaryLight,
                          shape: BoxShape.circle,
                        ),
                      ),
                  ],
                ),
                if (n.body.isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Text(n.body,
                      style: const TextStyle(
                          color: AppColors.textSecondary, fontSize: 13, height: 1.4)),
                ],
                if (n.createdAt != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    '${n.createdAt!.day}/${n.createdAt!.month}/${n.createdAt!.year}',
                    style: const TextStyle(color: AppColors.textSecondary, fontSize: 11.5),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _alertTile({
    required IconData icon,
    required Color color,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.45)),
      ),
      child: ListTile(
        onTap: onTap,
        leading: Icon(icon, color: color),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Text(subtitle,
            style: const TextStyle(color: AppColors.textSecondary, fontSize: 12.5)),
        trailing: const Icon(Icons.chevron_right_rounded,
            color: AppColors.textSecondary),
      ),
    );
  }

  Widget _toggle({
    required IconData icon,
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: SwitchListTile(
        value: value,
        onChanged: onChanged,
        activeThumbColor: AppColors.primary,
        secondary: Icon(icon, color: AppColors.primaryLight),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Text(subtitle,
            style: const TextStyle(color: AppColors.textSecondary, fontSize: 12.5)),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(text,
        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700));
  }
}
