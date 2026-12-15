import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/order.dart';
import '../providers/auth_provider.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../widgets/state_panels.dart';
import 'login_screen.dart';

/// Notification centre.
///
/// Order updates are derived live from your real orders (the same data the
/// tracking screen uses). Push delivery requires Firebase/FCM credentials on
/// the server — until those are configured, this screen is the reliable
/// in-app inbox, and the toggles below control which in-app alerts appear.
class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  bool _orderUpdates = true;
  bool _offers = true;
  List<ShopOrder> _orders = const [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadPrefs();
    _loadOrders();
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

  Future<void> _loadOrders() async {
    final auth = context.read<AuthProvider>();
    if (!auth.isAuthenticated) {
      if (mounted) setState(() => _loading = false);
      return;
    }
    try {
      final orders = await ApiService.instance.fetchMyOrders(auth.token!);
      if (!mounted) return;
      setState(() {
        _orders = orders;
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();

    if (!auth.isAuthenticated) {
      return Scaffold(
        appBar: AppBar(title: const Text('Notifications')),
        body: Padding(
          padding: const EdgeInsets.all(20),
          child: EmptyStateCard(
            icon: Icons.notifications_none_rounded,
            title: 'Sign in for notifications',
            subtitle: 'Order updates and offers will be listed here.',
            actionLabel: 'Sign in',
            onAction: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const LoginScreen()),
            ),
          ),
        ),
      );
    }

    final activeOrders = _orders.where((o) => o.status != 'delivered' && o.status != 'cancelled').toList();

    return Scaffold(
      appBar: AppBar(title: const Text('Notifications')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
        children: [
          const Text('Preferences',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
          const SizedBox(height: 10),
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
            subtitle: 'Daily deals and promotional offers',
            value: _offers,
            onChanged: (v) {
              setState(() => _offers = v);
              _setPref('notif_offers', v);
            },
          ),
          const SizedBox(height: 18),
          const Text('Latest updates',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
          const SizedBox(height: 10),
          if (_loading)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(20),
                child: CircularProgressIndicator(color: AppColors.primaryLight),
              ),
            )
          else if (!_orderUpdates)
            const _Note('Order notifications are turned off.')
          else if (activeOrders.isEmpty)
            const _Note('No active orders right now. Order updates will appear here.')
          else
            ...activeOrders.map(
              (order) => Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.border),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: AppColors.primary.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(Icons.local_shipping_outlined,
                          color: AppColors.primaryLight, size: 21),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Order #${order.id.length > 8 ? order.id.substring(order.id.length - 8) : order.id} is ${order.status}',
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            order.trackingNumber != null
                                ? 'Tracking ${order.trackingNumber}'
                                : 'Total ${order.total.money} · ${order.paymentMethod == 'cod' ? 'Pay on delivery' : order.paymentStatus}',
                            style: const TextStyle(
                                color: AppColors.textSecondary, fontSize: 12.5),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 14),
          const _Note(
              'Tips: offers like WELCOME10 can be applied at checkout. Push notifications activate once the server is connected to Firebase (FCM).'),
        ],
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

class _Note extends StatelessWidget {
  const _Note(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Text(text,
          style: const TextStyle(color: AppColors.textSecondary, height: 1.5)),
    );
  }
}
