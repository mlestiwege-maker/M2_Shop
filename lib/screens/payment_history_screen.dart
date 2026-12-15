import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/payment_transaction.dart';
import '../providers/auth_provider.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../widgets/state_panels.dart';
import 'login_screen.dart';

/// Transaction history for the signed-in user (all attempts, incl. COD).
class PaymentHistoryScreen extends StatefulWidget {
  const PaymentHistoryScreen({super.key});

  @override
  State<PaymentHistoryScreen> createState() => _PaymentHistoryScreenState();
}

class _PaymentHistoryScreenState extends State<PaymentHistoryScreen> {
  List<PaymentTransaction> _txns = const [];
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
      final txns = await ApiService.instance.fetchTransactions(auth.token!);
      if (!mounted) return;
      setState(() {
        _txns = txns;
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
        'paid' => AppColors.success,
        'failed' => AppColors.danger,
        'refunded' => AppColors.warning,
        'cancelled' => AppColors.textSecondary,
        _ => AppColors.primaryLight,
      };

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    if (!auth.isAuthenticated) {
      return Scaffold(
        appBar: AppBar(title: const Text('Payment History')),
        body: Padding(
          padding: const EdgeInsets.all(20),
          child: EmptyStateCard(
            icon: Icons.lock_outline_rounded,
            title: 'Sign in to see payments',
            subtitle: 'Your payment transactions will be listed here.',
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
      appBar: AppBar(title: const Text('Payment History')),
      body: _loading
          ? const Center(
              child: CircularProgressIndicator(color: AppColors.primaryLight))
          : _error != null
              ? Padding(
                  padding: const EdgeInsets.all(20),
                  child: ErrorStateCard(message: _error!, onRetry: _load),
                )
              : _txns.isEmpty
                  ? const Padding(
                      padding: EdgeInsets.all(20),
                      child: EmptyStateCard(
                        icon: Icons.payments_outlined,
                        title: 'No transactions yet',
                        subtitle: 'Payments you make will be recorded here with receipts.',
                      ),
                    )
                  : RefreshIndicator(
                      color: AppColors.primaryLight,
                      onRefresh: _load,
                      child: ListView.separated(
                        padding: const EdgeInsets.all(16),
                        itemCount: _txns.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 12),
                        itemBuilder: (context, index) {
                          final txn = _txns[index];
                          final color = _statusColor(txn.status);
                          final date = txn.createdAt;
                          return Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: AppColors.surface,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: AppColors.border),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 44,
                                  height: 44,
                                  decoration: BoxDecoration(
                                    color: color.withValues(alpha: 0.14),
                                    borderRadius: BorderRadius.circular(13),
                                  ),
                                  child: Icon(
                                    txn.status == 'paid'
                                        ? Icons.check_circle_outline_rounded
                                        : Icons.payments_outlined,
                                    color: color,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(txn.label,
                                          style: const TextStyle(
                                              fontWeight: FontWeight.w700)),
                                      const SizedBox(height: 2),
                                      Text(
                                        'Order #${txn.orderId.length > 8 ? txn.orderId.substring(txn.orderId.length - 8) : txn.orderId}'
                                        '${date != null ? ' · ${date.day}/${date.month}/${date.year}' : ''}',
                                        style: const TextStyle(
                                            color: AppColors.textSecondary,
                                            fontSize: 12.5),
                                      ),
                                    ],
                                  ),
                                ),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Text(
                                      '${txn.currency} ${txn.amount.toStringAsFixed(2)}',
                                      style: const TextStyle(
                                          fontWeight: FontWeight.w800, fontSize: 15),
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      txn.status[0].toUpperCase() +
                                          txn.status.substring(1),
                                      style: TextStyle(
                                          color: color,
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700),
                                    ),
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
