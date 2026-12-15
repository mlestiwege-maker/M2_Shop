import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../providers/auth_provider.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../widgets/gradient_button.dart';
import 'addresses_screen.dart';
import 'edit_profile_screen.dart';
import 'login_screen.dart';
import 'admin_dashboard_screen.dart';
import 'messages_screen.dart';
import 'notifications_screen.dart';
import 'delivery_screen.dart';
import 'my_store_screen.dart';
import 'payment_history_screen.dart';
import 'seller_orders_screen.dart';
import 'support_screen.dart';
import 'orders_screen.dart';
import 'supplier_dashboard_screen.dart';

/// Profile hub (mockup layout): identity header, quick actions and settings.
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();

    if (!auth.isAuthenticated) {
      return Scaffold(
        appBar: AppBar(title: const Text('Profile')),
        body: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Icon(Icons.person_outline_rounded,
                  size: 72, color: AppColors.primaryLight),
              const SizedBox(height: 18),
              const Text('You\'re browsing as a guest',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
              const SizedBox(height: 8),
              const Text(
                'Sign in to see your orders, saved addresses and wishlist synced to your account.',
                textAlign: TextAlign.center,
                style: TextStyle(color: AppColors.textSecondary, height: 1.5),
              ),
              const SizedBox(height: 24),
              GradientButton(
                label: 'Sign in',
                icon: Icons.login_rounded,
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const LoginScreen()),
                ),
              ),
            ],
          ),
        ),
      );
    }

    final initials = (auth.fullName ?? '?')
        .trim()
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .take(2)
        .map((w) => w[0].toUpperCase())
        .join();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Profile'),
        actions: [
          IconButton(
            tooltip: 'Notifications',
            icon: const Icon(Icons.notifications_none_rounded),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const NotificationsScreen()),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
        children: [
          Center(
            child: Container(
              width: 92,
              height: 92,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: AppColors.gradientPrimary,
                border: Border.all(color: AppColors.border, width: 2),
              ),
              child: auth.profilePicUrl != null
                  ? ClipOval(
                      child: Image.network(
                        auth.profilePicUrl!,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => _initials(initials),
                      ),
                    )
                  : _initials(initials),
            ),
          ),
          const SizedBox(height: 14),
          Text(
            auth.fullName ?? 'M2 Customer',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 3),
          Text(
            auth.email ?? '',
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.textSecondary),
          ),
          if (auth.role != null) ...[
            const SizedBox(height: 8),
            Center(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: AppColors.primary.withValues(alpha: 0.5)),
                ),
                child: Text(
                  auth.isAdmin ? 'Administrator' : auth.isSupplier ? 'Seller' : 'Customer',
                  style: const TextStyle(
                      color: AppColors.primaryLight,
                      fontSize: 12,
                      fontWeight: FontWeight.w700),
                ),
              ),
            ),
          ],
          const SizedBox(height: 18),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: AppColors.gradientPromo,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Row(
              children: [
                const Icon(Icons.stars_rounded, color: Colors.white, size: 30),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${auth.loyaltyPoints} loyalty points',
                        style: const TextStyle(
                            fontSize: 17, fontWeight: FontWeight.w800),
                      ),
                      Text(
                        auth.referralCode != null
                            ? 'Referral code: ${auth.referralCode} — friends earn 50 pts with it'
                            : 'Earn 1 point per dollar when orders are delivered',
                        style: const TextStyle(color: Colors.white70, fontSize: 12.5),
                      ),
                    ],
                  ),
                ),
                if (auth.referralCode != null)
                  IconButton(
                    tooltip: 'Share referral code',
                    icon: const Icon(Icons.share_outlined, color: Colors.white),
                    onPressed: () => SharePlus.instance.share(ShareParams(
                      text:
                          'Join M2 Shop with my referral code ${auth.referralCode} and earn 50 loyalty points!',
                      subject: 'M2 Shop referral',
                    )),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          Row(
            children: [
              Expanded(
                child: _quickAction(
                  context,
                  icon: Icons.receipt_long_outlined,
                  label: 'Your Orders',
                  onTap: () => Navigator.push(context,
                      MaterialPageRoute(builder: (_) => const OrdersScreen())),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _quickAction(
                  context,
                  icon: Icons.local_shipping_outlined,
                  label: 'Track Order',
                  onTap: () => Navigator.push(context,
                      MaterialPageRoute(builder: (_) => const OrdersScreen())),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _quickAction(
                  context,
                  icon: Icons.discount_outlined,
                  label: 'Coupons',
                  onTap: () => _showCoupons(context),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _quickAction(
                  context,
                  icon: Icons.favorite_border_rounded,
                  label: 'Wishlist',
                  onTap: () => Navigator.pushNamed(context, '/wishlist'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 26),
          const _SectionLabel('Account Settings'),
          _settingsTile(
            context,
            icon: Icons.person_outline_rounded,
            title: 'Edit Profile',
            onTap: () => Navigator.push(context,
                MaterialPageRoute(builder: (_) => const EditProfileScreen())),
          ),
          _settingsTile(
            context,
            icon: Icons.location_on_outlined,
            title: 'Saved Addresses',
            onTap: () => Navigator.push(context,
                MaterialPageRoute(builder: (_) => const AddressesScreen())),
          ),
          _settingsTile(
            context,
            icon: Icons.credit_card_outlined,
            title: 'Payment Methods',
            onTap: () => _showPaymentMethods(context),
          ),
          _settingsTile(
            context,
            icon: Icons.payments_outlined,
            title: 'Payment History',
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const PaymentHistoryScreen()),
            ),
          ),
          _settingsTile(
            context,
            icon: Icons.notifications_none_rounded,
            title: 'Notifications',
            onTap: () => Navigator.push(context,
                MaterialPageRoute(builder: (_) => const NotificationsScreen())),
          ),
          _settingsTile(
            context,
            icon: Icons.chat_bubble_outline_rounded,
            title: 'Messages',
            onTap: () => Navigator.push(context,
                MaterialPageRoute(builder: (_) => const MessagesScreen())),
          ),
          const SizedBox(height: 10),
          const _SectionLabel('Support'),
          _settingsTile(
            context,
            icon: Icons.help_outline_rounded,
            title: 'Help & Support',
            onTap: () => Navigator.push(context,
                MaterialPageRoute(builder: (_) => const SupportScreen())),
          ),
          if (auth.isSupplier) ...[
            _settingsTile(
              context,
              icon: Icons.storefront_outlined,
              title: 'My Store',
              onTap: () => Navigator.push(context,
                  MaterialPageRoute(builder: (_) => const MyStoreScreen())),
            ),
            _settingsTile(
              context,
              icon: Icons.receipt_long_outlined,
              title: 'Seller Orders & Wallet',
              onTap: () => Navigator.push(context,
                  MaterialPageRoute(builder: (_) => const SellerOrdersScreen())),
            ),
          ],
          if (auth.role == 'delivery')
            _settingsTile(
              context,
              icon: Icons.local_shipping_outlined,
              title: 'My Deliveries',
              onTap: () => Navigator.push(context,
                  MaterialPageRoute(builder: (_) => const DeliveryScreen())),
            ),
          if (auth.isAdmin)
            _settingsTile(
              context,
              icon: Icons.admin_panel_settings_outlined,
              title: 'Admin Dashboard',
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                    builder: (_) => const AdminDashboardScreen()),
              ),
            ),
          if (auth.isSupplier && !auth.isAdmin)
            _settingsTile(
              context,
              icon: Icons.storefront_outlined,
              title: 'Seller Dashboard',
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                    builder: (_) => const SupplierDashboardScreen()),
              ),
            ),
          const SizedBox(height: 18),
          Material(
            color: AppColors.danger.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(16),
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () => _confirmLogout(context),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.danger.withValues(alpha: 0.4)),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.logout_rounded, color: AppColors.danger, size: 21),
                    SizedBox(width: 14),
                    Text('Log Out',
                        style: TextStyle(
                            color: AppColors.danger,
                            fontWeight: FontWeight.w700,
                            fontSize: 15)),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _initials(String initials) {
    return Center(
      child: Text(
        initials.isEmpty ? '?' : initials,
        style: const TextStyle(
            fontSize: 34, fontWeight: FontWeight.w800, color: Colors.white),
      ),
    );
  }

  Widget _quickAction(BuildContext context,
      {required IconData icon, required String label, required VoidCallback onTap}) {
    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            children: [
              Icon(icon, color: AppColors.primaryLight, size: 23),
              const SizedBox(height: 8),
              Text(label,
                  style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _settingsTile(BuildContext context,
      {required IconData icon, required String title, required VoidCallback onTap}) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: ListTile(
        onTap: onTap,
        leading: Icon(icon, color: AppColors.textSecondary),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
        trailing: const Icon(Icons.chevron_right_rounded,
            color: AppColors.textSecondary),
      ),
    );
  }

  Future<void> _confirmLogout(BuildContext context) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Log out?'),
        content: const Text('You will need to sign in again to see your orders and profile.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Log Out', style: TextStyle(color: AppColors.danger)),
          ),
        ],
      ),
    );
    if (confirm ?? false) {
      if (!context.mounted) return;
      await context.read<AuthProvider>().logout();
    }
  }

  Future<void> _showCoupons(BuildContext context) async {
    final auth = context.read<AuthProvider>();
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 26),
        child: FutureBuilder<List<Map<String, dynamic>>>(
          future: auth.token != null
              ? ApiService.instance.fetchActiveCoupons(auth.token!)
              : Future.value(const <Map<String, dynamic>>[]),
          builder: (context, snapshot) {
            final coupons = snapshot.data ?? const <Map<String, dynamic>>[];
            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('Available offers',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                const SizedBox(height: 6),
                const Text('Apply a code at checkout.',
                    style: TextStyle(color: AppColors.textSecondary)),
                const SizedBox(height: 14),
                if (snapshot.connectionState == ConnectionState.waiting)
                  const Center(
                    child: Padding(
                      padding: EdgeInsets.all(16),
                      child: CircularProgressIndicator(
                          color: AppColors.primaryLight),
                    ),
                  )
                else if (coupons.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    child: Text('No active offers right now. Check back soon!',
                        style: TextStyle(color: AppColors.textSecondary)),
                  )
                else
                  ...coupons.map(
                    (c) => Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        gradient: AppColors.gradientPromo,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.discount_rounded,
                              color: Colors.white, size: 30),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  c['code']?.toString() ?? '',
                                  style: const TextStyle(
                                      fontSize: 17,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: 1),
                                ),
                                Text(
                                  '${c['discountPercent']}% off'
                                  '${(c['description']?.toString() ?? '').isNotEmpty ? ' · ${c['description']}' : ''}',
                                  style: const TextStyle(
                                      color: Colors.white70, fontSize: 12.5),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }

  Future<void> _showPaymentMethods(BuildContext context) async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 26),
        child: FutureBuilder<Map<String, dynamic>>(
          future: ApiService.instance.fetchPaymentMethods(),
          builder: (context, snapshot) {
            final methods = (snapshot.data?['methods'] as List<dynamic>?)
                    ?.whereType<Map<String, dynamic>>()
                    .toList() ??
                const <Map<String, dynamic>>[];
            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('Payment Methods',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                const SizedBox(height: 14),
                if (snapshot.connectionState == ConnectionState.waiting)
                  const Center(
                    child: Padding(
                      padding: EdgeInsets.all(16),
                      child: CircularProgressIndicator(
                          color: AppColors.primaryLight),
                    ),
                  )
                else
                  ...methods.map(
                    (m) => ListTile(
                      leading: Icon(
                        m['id'] == 'card'
                            ? Icons.credit_card_rounded
                            : Icons.payments_outlined,
                        color: AppColors.primaryLight,
                      ),
                      title: Text(m['label']?.toString() ?? ''),
                      subtitle: Text(m['description']?.toString() ?? '',
                          style: const TextStyle(color: AppColors.textSecondary)),
                      trailing: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: (m['enabled'] == true
                                  ? AppColors.success
                                  : AppColors.warning)
                              .withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          m['enabled'] == true ? 'Available' : 'Soon',
                          style: TextStyle(
                            color: m['enabled'] == true
                                ? AppColors.success
                                : AppColors.warning,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ),
                const SizedBox(height: 8),
                const Text(
                  'Card availability depends on server configuration. Cash on Delivery is always available.',
                  style: TextStyle(color: AppColors.textSecondary, fontSize: 12.5),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Text(text,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
    );
  }
}
