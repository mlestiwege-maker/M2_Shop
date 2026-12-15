import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/auth_provider.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../widgets/state_panels.dart';
import 'login_screen.dart';

/// Courier view (delivery role): assigned deliveries with pick-up/delivered
/// actions. Status changes sync back to the seller + customer orders.
class DeliveryScreen extends StatefulWidget {
  const DeliveryScreen({super.key});

  @override
  State<DeliveryScreen> createState() => _DeliveryScreenState();
}

class _DeliveryScreenState extends State<DeliveryScreen> {
  List<Map<String, dynamic>> _deliveries = const [];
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
      final deliveries = await ApiService.instance.fetchDeliveries(auth.token!);
      if (!mounted) return;
      setState(() {
        _deliveries = deliveries;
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

  Future<void> _update(String id, String status) async {
    final auth = context.read<AuthProvider>();
    try {
      await ApiService.instance.updateDeliveryStatus(auth.token!, id, status);
      await _load();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not update delivery: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    if (!auth.isAuthenticated) {
      return Scaffold(
        appBar: AppBar(title: const Text('My Deliveries')),
        body: Padding(
          padding: const EdgeInsets.all(20),
          child: EmptyStateCard(
            icon: Icons.local_shipping_outlined,
            title: 'Courier sign-in required',
            subtitle: 'Sign in with a delivery account to see assigned parcels.',
            actionLabel: 'Sign in',
            onAction: () => Navigator.push(context,
                MaterialPageRoute(builder: (_) => const LoginScreen())),
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('My Deliveries')),
      body: _loading
          ? const Center(
              child: CircularProgressIndicator(color: AppColors.primaryLight))
          : _error != null
              ? Padding(
                  padding: const EdgeInsets.all(20),
                  child: ErrorStateCard(message: _error!, onRetry: _load),
                )
              : _deliveries.isEmpty
                  ? const Padding(
                      padding: EdgeInsets.all(20),
                      child: EmptyStateCard(
                        icon: Icons.local_shipping_outlined,
                        title: 'No deliveries assigned',
                        subtitle: 'Deliveries assigned to you will appear here.',
                      ),
                    )
                  : RefreshIndicator(
                      color: AppColors.primaryLight,
                      onRefresh: _load,
                      child: ListView.separated(
                        padding: const EdgeInsets.all(16),
                        itemCount: _deliveries.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 12),
                        itemBuilder: (context, index) {
                          final d = _deliveries[index];
                          final status = d['status']?.toString() ?? 'unassigned';
                          final seller = d['seller'];
                          final sellerName = seller is Map
                              ? (seller['fullName']?.toString() ?? '')
                              : '';
                          return Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: AppColors.surface,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: AppColors.border),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Text(
                                      'Order #${(d['sellerOrder']?.toString() ?? '').length > 8 ? d['sellerOrder'].toString().substring(d['sellerOrder'].toString().length - 8) : d['sellerOrder'] ?? ''}',
                                      style: const TextStyle(
                                          fontWeight: FontWeight.w800),
                                    ),
                                    const Spacer(),
                                    Text(status.replaceAll('_', ' '),
                                        style: const TextStyle(
                                            color: AppColors.primaryLight,
                                            fontWeight: FontWeight.w700)),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  status == 'unassigned'
                                      ? 'Waiting for assignment'
                                      : 'From seller: $sellerName',
                                  style: const TextStyle(
                                      color: AppColors.textSecondary),
                                ),
                                if ((d['notes']?.toString() ?? '').isNotEmpty) ...[
                                  const SizedBox(height: 6),
                                  Text('${d['notes']}',
                                      style: const TextStyle(
                                          color: AppColors.textSecondary,
                                          fontSize: 12.5)),
                                ],
                                const SizedBox(height: 12),
                                Row(
                                  children: [
                                    if (status == 'assigned')
                                      Expanded(
                                        child: FilledButton(
                                          onPressed: () =>
                                              _update('${d['id']}', 'picked_up'),
                                          child: const Text('Mark picked up'),
                                        ),
                                      ),
                                    if (status == 'picked_up') ...[
                                      Expanded(
                                        child: FilledButton(
                                          onPressed: () =>
                                              _update('${d['id']}', 'delivered'),
                                          child: const Text('Mark delivered'),
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: OutlinedButton(
                                          onPressed: () =>
                                              _update('${d['id']}', 'failed'),
                                          style: OutlinedButton.styleFrom(
                                            foregroundColor: AppColors.danger,
                                            side: const BorderSide(
                                                color: AppColors.danger),
                                          ),
                                          child: const Text('Failed'),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
    );
  }
}
