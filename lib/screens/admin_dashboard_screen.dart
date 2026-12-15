import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../providers/auth_provider.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../widgets/gradient_button.dart';
import '../widgets/state_panels.dart';
import 'admin_manage_screens.dart';
import 'login_screen.dart';
import 'orders_screen.dart';

/// Administration dashboard (admin role): sales stats, low-stock alerts,
/// best sellers, store settings, broadcast announcements, CSV export —
/// plus deep links into product/category/customer/coupon/review/audit
/// management. Suppliers get a reduced view (their orders via Orders).
class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  Map<String, dynamic>? _stats;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final auth = context.read<AuthProvider>();
    if (!auth.isAdmin) {
      setState(() => _loading = false);
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final stats = await ApiService.instance.fetchAdminStats(auth.token!);
      if (!mounted) return;
      setState(() {
        _stats = stats;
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

  Future<void> _exportCsv() async {
    final auth = context.read<AuthProvider>();
    if (!auth.isAdmin) return;
    try {
      final orders = await ApiService.instance.fetchMyOrders(auth.token!);
      final buffer = StringBuffer()
        ..writeln('order_id,date,status,payment_method,payment_status,total,currency_items');
      for (final o in orders) {
        buffer.writeln([
          o.id,
          o.createdAt?.toIso8601String() ?? '',
          o.status,
          o.paymentMethod,
          o.paymentStatus,
          o.total.toStringAsFixed(2),
          o.itemCount,
        ].join(','));
      }
      await SharePlus.instance.share(ShareParams(
        text: buffer.toString(),
        subject: 'M2 Shop orders report',
      ));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Export failed: $e')),
      );
    }
  }

  Future<void> _broadcast() async {
    final auth = context.read<AuthProvider>();
    final titleController = TextEditingController();
    final bodyController = TextEditingController();
    final submitted = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Send announcement'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: titleController,
              decoration: const InputDecoration(labelText: 'Title'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: bodyController,
              maxLines: 3,
              decoration: const InputDecoration(labelText: 'Message'),
            ),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Send to all users')),
        ],
      ),
    );
    if (!(submitted ?? false) || !mounted) return;
    try {
      await ApiService.instance.broadcastNotification(
          auth.token!, titleController.text.trim(), bodyController.text.trim());
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Announcement sent to all users.')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Broadcast failed: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();

    if (!auth.isAuthenticated) {
      return Scaffold(
        appBar: AppBar(title: const Text('Admin Dashboard')),
        body: Padding(
          padding: const EdgeInsets.all(20),
          child: EmptyStateCard(
            icon: Icons.lock_outline_rounded,
            title: 'Admins only',
            subtitle: 'Sign in with an administrator account to manage M2 Shop.',
            actionLabel: 'Sign in',
            onAction: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const LoginScreen()),
            ),
          ),
        ),
      );
    }

    if (!auth.isAdmin && !auth.isSupplier) {
      return Scaffold(
        appBar: AppBar(title: const Text('Admin Dashboard')),
        body: const Padding(
          padding: EdgeInsets.all(20),
          child: EmptyStateCard(
            icon: Icons.admin_panel_settings_outlined,
            title: 'No admin access',
            subtitle: 'This area is reserved for store administrators and sellers.',
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Admin Dashboard')),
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
                      if (auth.isAdmin && _stats != null) ...[
                        _statsGrid(_stats!),
                        const SizedBox(height: 22),
                        const _Title('Last 7 days'),
                        const SizedBox(height: 10),
                        ..._last7Days(_stats!),
                        const SizedBox(height: 22),
                        const _Title('Low stock alerts'),
                        const SizedBox(height: 10),
                        _lowStock(_stats!),
                        const SizedBox(height: 22),
                        const _Title('Best sellers'),
                        const SizedBox(height: 10),
                        _bestSellers(_stats!),
                        const SizedBox(height: 24),
                      ] else ...[
                        const Text(
                          'Seller view: manage your incoming orders below. Full business analytics are available to administrators.',
                          style: TextStyle(color: AppColors.textSecondary, height: 1.5),
                        ),
                        const SizedBox(height: 18),
                      ],
                      const _Title('Manage'),
                      const SizedBox(height: 10),
                      if (auth.isAdmin) ...[
                        _tile(Icons.inventory_2_outlined, 'Products & inventory',
                            'Stock levels, edits and deletions', () => _push(const AdminProductsScreen())),
                        _tile(Icons.category_outlined, 'Categories',
                            'Create and organise categories', () => _push(const AdminCategoriesScreen())),
                        _tile(Icons.discount_outlined, 'Coupons',
                            'Create promotional codes', () => _push(const AdminCouponsScreen())),
                        _tile(Icons.people_outline_rounded, 'Customers & staff',
                            'Roles and permissions', () => _push(const AdminCustomersScreen())),
                        _tile(Icons.star_outline_rounded, 'Review moderation',
                            'Remove inappropriate reviews', () => _push(const AdminReviewsScreen())),
                        _tile(Icons.settings_outlined, 'Store settings',
                            'Delivery fees, support contacts, bank details', () => _push(const AdminSettingsScreen())),
                        _tile(Icons.fact_check_outlined, 'Audit log',
                            'Administrative activity trail', () => _push(const AdminAuditScreen())),
                      ],
                      _tile(Icons.local_shipping_outlined, 'Orders',
                          'View and process incoming orders', () => _push(const OrdersScreen())),
                      if (auth.isAdmin) ...[
                        const SizedBox(height: 18),
                        GradientButton(
                          label: 'Send announcement',
                          icon: Icons.campaign_outlined,
                          onPressed: _broadcast,
                        ),
                        const SizedBox(height: 12),
                        OutlinedButton.icon(
                          onPressed: _exportCsv,
                          icon: const Icon(Icons.download_outlined),
                          label: const Text('Export orders CSV'),
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size.fromHeight(52),
                            foregroundColor: AppColors.primaryLight,
                            side: const BorderSide(color: AppColors.primary),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
    );
  }

  void _push(Widget screen) {
    Navigator.push(context, MaterialPageRoute(builder: (_) => screen))
        .then((_) => _load());
  }

  Widget _statsGrid(Map<String, dynamic> s) {
    Widget card(String label, String value, IconData icon) {
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: AppColors.primaryLight, size: 22),
            const SizedBox(height: 10),
            Text(value,
                style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
            const SizedBox(height: 2),
            Text(label,
                style: const TextStyle(color: AppColors.textSecondary, fontSize: 12.5)),
          ],
        ),
      );
    }

    final revenue = (s['revenueAllTime'] as num?)?.toDouble() ?? 0;
    final revenueToday = (s['revenueToday'] as num?)?.toDouble() ?? 0;
    return Column(
      children: [
        Row(children: [
          Expanded(child: card('Revenue (all time)', revenue.money, Icons.attach_money_rounded)),
          const SizedBox(width: 12),
          Expanded(child: card('Revenue today', revenueToday.money, Icons.today_outlined)),
        ]),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(child: card('Orders', '${s['ordersTotal'] ?? 0}', Icons.receipt_long_outlined)),
          const SizedBox(width: 12),
          Expanded(child: card('Customers', '${s['customers'] ?? 0}', Icons.people_outline_rounded)),
        ]),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(child: card('Orders today', '${s['ordersToday'] ?? 0}', Icons.shopping_bag_outlined)),
          const SizedBox(width: 12),
          Expanded(child: card('Products', '${s['products'] ?? 0}', Icons.inventory_2_outlined)),
        ]),
      ],
    );
  }

  List<Widget> _last7Days(Map<String, dynamic> s) {
    final days = (s['last7Days'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>()
        .toList();
    if (days.isEmpty) {
      return [const Text('No sales in the last 7 days.',
          style: TextStyle(color: AppColors.textSecondary))];
    }
    return days.map((d) {
      final revenue = (d['revenue'] as num?)?.toDouble() ?? 0;
      return Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Row(
          children: [
            SizedBox(width: 110,
                child: Text('${d['date'] ?? ''}',
                    style: const TextStyle(color: AppColors.textSecondary))),
            Expanded(child: Text('${d['orders'] ?? 0} orders')),
            Text(revenue.money,
                style: const TextStyle(fontWeight: FontWeight.w700)),
          ],
        ),
      );
    }).toList();
  }

  Widget _lowStock(Map<String, dynamic> s) {
    final items = (s['lowStock'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>()
        .toList();
    if (items.isEmpty) {
      return const Text('Nothing low on stock. 🎉',
          style: TextStyle(color: AppColors.textSecondary));
    }
    return Column(
      children: items.map((p) {
        final stock = (p['stock'] as num?)?.toInt() ?? 0;
        return Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
                color: stock == 0 ? AppColors.danger : AppColors.warning),
          ),
          child: Row(
            children: [
              Expanded(child: Text('${p['name'] ?? ''}',
                  style: const TextStyle(fontWeight: FontWeight.w600))),
              Text(stock == 0 ? 'Out of stock' : '$stock left',
                  style: TextStyle(
                      color: stock == 0 ? AppColors.danger : AppColors.warning,
                      fontWeight: FontWeight.w700)),
            ],
          ),
        );
      }).toList(),
    );
  }

  Widget _bestSellers(Map<String, dynamic> s) {
    final items = (s['bestSellers'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>()
        .toList();
    if (items.isEmpty) {
      return const Text('No sales recorded yet.',
          style: TextStyle(color: AppColors.textSecondary));
    }
    return Column(
      children: items.asMap().entries.map((entry) {
        final p = entry.value;
        return Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Row(
            children: [
              SizedBox(
                  width: 28,
                  child: Text('#${entry.key + 1}',
                      style: const TextStyle(
                          color: AppColors.primaryLight,
                          fontWeight: FontWeight.w800))),
              Expanded(child: Text('${p['name'] ?? ''}')),
              Text('${p['soldCount'] ?? 0} sold',
                  style: const TextStyle(color: AppColors.textSecondary)),
            ],
          ),
        );
      }).toList(),
    );
  }

  Widget _tile(IconData icon, String title, String subtitle, VoidCallback onTap) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: ListTile(
        onTap: onTap,
        leading: Icon(icon, color: AppColors.primaryLight),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Text(subtitle,
            style: const TextStyle(color: AppColors.textSecondary, fontSize: 12.5)),
        trailing: const Icon(Icons.chevron_right_rounded,
            color: AppColors.textSecondary),
      ),
    );
  }
}

class _Title extends StatelessWidget {
  const _Title(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(text,
        style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700));
  }
}
