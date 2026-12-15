import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/seller_order.dart';
import '../providers/auth_provider.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../widgets/state_panels.dart';

// ---------------------------------------------------------------------------
// Seller console: own orders + wallet/payouts (backend enforces ownership).
// ---------------------------------------------------------------------------

class SellerOrdersScreen extends StatefulWidget {
  const SellerOrdersScreen({super.key});

  @override
  State<SellerOrdersScreen> createState() => _SellerOrdersScreenState();
}

class _SellerOrdersScreenState extends State<SellerOrdersScreen> {
  List<SellerOrder> _orders = const [];
  SellerWallet _wallet = const SellerWallet();
  bool _loading = true;
  String? _error;
  String? _filter;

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
      final results = await Future.wait([
        ApiService.instance.fetchSellerOrders(auth.token!, status: _filter),
        ApiService.instance.fetchSellerWallet(auth.token!),
      ]);
      if (!mounted) return;
      setState(() {
        _orders = results[0] as List<SellerOrder>;
        _wallet = results[1] as SellerWallet;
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

  Future<void> _advance(SellerOrder order) async {
    final auth = context.read<AuthProvider>();
    final next = switch (order.status) {
      'confirmed' => 'packed',
      'packed' => 'shipped',
      'shipped' => 'delivered',
      _ => null,
    };
    if (next == null) return;

    String? tracking;
    if (next == 'shipped') {
      final controller = TextEditingController(
          text: order.trackingNumber ?? 'M2-${order.id.substring(order.id.length - 6).toUpperCase()}');
      final ok = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Tracking number'),
          content: TextField(
            controller: controller,
            decoration: const InputDecoration(labelText: 'Tracking number'),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('Cancel')),
            FilledButton(
                onPressed: () => Navigator.pop(dialogContext, true),
                child: const Text('Ship order')),
          ],
        ),
      );
      tracking = controller.text.trim();
      if (!(ok ?? false)) return;
    }

    try {
      await ApiService.instance.updateSellerOrderStatus(
          auth.token!, order.id, next,
          trackingNumber: tracking);
      await _load();
    } catch (e) {
      await _showError(e);
    }
  }

  Future<void> _showError(Object e) async {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Failed: $e')),
    );
  }

  Color _statusColor(String status) => switch (status) {
        'confirmed' => const Color(0xFF38BDF8),
        'packed' => AppColors.warning,
        'shipped' => AppColors.primaryLight,
        'delivered' => AppColors.success,
        _ => AppColors.danger,
      };

  @override
  Widget build(BuildContext context) {
    const filters = [null, 'confirmed', 'packed', 'shipped', 'delivered'];
    return Scaffold(
      appBar: AppBar(title: const Text('Seller Orders')),
      body: _loading
          ? const Center(
              child: CircularProgressIndicator(color: AppColors.primaryLight))
          : _error != null
              ? Padding(
                  padding: const EdgeInsets.all(20),
                  child: ErrorStateCard(message: _error!, onRetry: _load),
                )
              : Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                      child: _walletCard(context),
                    ),
                    SizedBox(
                      height: 44,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        itemCount: filters.length,
                        separatorBuilder: (_, _) => const SizedBox(width: 8),
                        itemBuilder: (context, index) {
                          final f = filters[index];
                          return ChoiceChip(
                            label: Text(f == null
                                ? 'All'
                                : '${f[0].toUpperCase()}${f.substring(1)}'),
                            selected: _filter == f,
                            onSelected: (_) {
                              setState(() => _filter = f);
                              _load();
                            },
                          );
                        },
                      ),
                    ),
                    Expanded(
                      child: _orders.isEmpty
                          ? const Padding(
                              padding: EdgeInsets.all(20),
                              child: EmptyStateCard(
                                icon: Icons.receipt_long_outlined,
                                title: 'No seller orders',
                                subtitle:
                                    'Orders for your store products will appear here.',
                              ),
                            )
                          : RefreshIndicator(
                              color: AppColors.primaryLight,
                              onRefresh: _load,
                              child: ListView.separated(
                                padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                                itemCount: _orders.length,
                                separatorBuilder: (_, _) =>
                                    const SizedBox(height: 12),
                                itemBuilder: (context, index) =>
                                    _orderCard(_orders[index]),
                              ),
                            ),
                    ),
                  ],
                ),
    );
  }

  Widget _walletCard(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: AppColors.gradientPromo,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          const Icon(Icons.account_balance_wallet_outlined,
              color: Colors.white, size: 30),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Available ${ _wallet.availableBalance.money}',
                    style: const TextStyle(
                        fontSize: 17, fontWeight: FontWeight.w800)),
                Text(
                  'Pending ${_wallet.pendingBalance.money} · Commission paid ${_wallet.totalCommission.money}',
                  style: const TextStyle(color: Colors.white70, fontSize: 12.5),
                ),
              ],
            ),
          ),
          FilledButton(
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const SellerWalletScreen()),
            ).then((_) => _load()),
            style: FilledButton.styleFrom(
              backgroundColor: Colors.white,
              foregroundColor: AppColors.primaryDark,
            ),
            child: const Text('Payouts'),
          ),
        ],
      ),
    );
  }

  Widget _orderCard(SellerOrder order) {
    final color = _statusColor(order.status);
    final nextLabel = switch (order.status) {
      'confirmed' => 'Mark packed',
      'packed' => 'Ship order',
      'shipped' => 'Mark delivered',
      _ => null,
    };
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
          Row(
            children: [
              Text('#${order.id.length > 8 ? order.id.substring(order.id.length - 8) : order.id}',
                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
              if (order.buyerName != null)
                Text(' · ${order.buyerName}',
                    style: const TextStyle(color: AppColors.textSecondary)),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: color.withValues(alpha: 0.5)),
                ),
                child: Text(order.status,
                    style: TextStyle(
                        color: color, fontSize: 11.5, fontWeight: FontWeight.w700)),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ...order.items.map((item) => Padding(
                padding: const EdgeInsets.only(bottom: 5),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${item.name} × ${item.quantity}${item.variantLabel.isNotEmpty ? ' (${item.variantLabel})' : ''}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    Text(item.lineTotal.money,
                        style: const TextStyle(color: AppColors.textSecondary)),
                  ],
                ),
              )),
          const Divider(height: 20),
          Row(
            children: [
              Text('You earn ${order.sellerEarnings.money}',
                  style: const TextStyle(fontWeight: FontWeight.w700)),
              const Spacer(),
              if (nextLabel != null)
                FilledButton(
                  onPressed: () => _advance(order),
                  child: Text(nextLabel),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Wallet & payouts
// ---------------------------------------------------------------------------

class SellerWalletScreen extends StatefulWidget {
  const SellerWalletScreen({super.key});

  @override
  State<SellerWalletScreen> createState() => _SellerWalletScreenState();
}

class _SellerWalletScreenState extends State<SellerWalletScreen> {
  SellerWallet _wallet = const SellerWallet();
  List<Payout> _payouts = const [];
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
      final results = await Future.wait([
        ApiService.instance.fetchSellerWallet(auth.token!),
        ApiService.instance.fetchMyPayouts(auth.token!),
      ]);
      if (!mounted) return;
      setState(() {
        _wallet = results[0] as SellerWallet;
        _payouts = results[1] as List<Payout>;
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

  Future<void> _requestPayout() async {
    final auth = context.read<AuthProvider>();
    final amountController =
        TextEditingController(text: _wallet.availableBalance.toStringAsFixed(2));
    String method = 'bank_transfer';
    final submitted = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Request payout'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: amountController,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(
                  labelText: 'Amount (available ${_wallet.availableBalance.money})',
                ),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: method,
                decoration: const InputDecoration(labelText: 'Method'),
                items: const [
                  DropdownMenuItem(value: 'bank_transfer', child: Text('Bank transfer')),
                  DropdownMenuItem(value: 'ecocash', child: Text('EcoCash')),
                  DropdownMenuItem(value: 'onemoney', child: Text('OneMoney')),
                  DropdownMenuItem(value: 'innbucks', child: Text('InnBucks')),
                ],
                onChanged: (v) =>
                    setDialogState(() => method = v ?? 'bank_transfer'),
              ),
            ],
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('Cancel')),
            FilledButton(
                onPressed: () => Navigator.pop(dialogContext, true),
                child: const Text('Request')),
          ],
        ),
      ),
    );
    final amount = double.tryParse(amountController.text.trim()) ?? 0;
    if (!(submitted ?? false) || amount <= 0 || !mounted) return;
    try {
      await ApiService.instance.requestPayout(auth.token!, amount, method);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Payout requested — an admin will process it.')),
      );
      _load();
    } catch (e) {
      await _showError(e);
    }
  }

  Future<void> _showError(Object e) async {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Failed: $e')),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Wallet & Payouts')),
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
                    padding: const EdgeInsets.all(16),
                    children: [
                      Container(
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          gradient: AppColors.gradientPromo,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('Available balance',
                                style: TextStyle(color: Colors.white70)),
                            Text(_wallet.availableBalance.money,
                                style: const TextStyle(
                                    fontSize: 30, fontWeight: FontWeight.w800)),
                            const SizedBox(height: 6),
                            Text(
                              'Pending ${_wallet.pendingBalance.money} · Earned ${_wallet.totalEarned.money} · Commission ${_wallet.totalCommission.money} · Withdrawn ${_wallet.totalWithdrawn.money}',
                              style: const TextStyle(
                                  color: Colors.white70, fontSize: 12.5),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      FilledButton.icon(
                        onPressed:
                            _wallet.availableBalance <= 0 ? null : _requestPayout,
                        icon: const Icon(Icons.payments_outlined),
                        label: const Text('Request payout'),
                        style: FilledButton.styleFrom(
                          minimumSize: const Size.fromHeight(52),
                        ),
                      ),
                      const SizedBox(height: 22),
                      const Text('Payout history',
                          style: TextStyle(
                              fontSize: 17, fontWeight: FontWeight.w700)),
                      const SizedBox(height: 10),
                      if (_payouts.isEmpty)
                        const Text('No payouts yet.',
                            style: TextStyle(color: AppColors.textSecondary))
                      else
                        ..._payouts.map((p) => Container(
                              margin: const EdgeInsets.only(bottom: 10),
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: AppColors.surface,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(color: AppColors.border),
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(p.amount.money,
                                            style: const TextStyle(
                                                fontWeight: FontWeight.w800,
                                                fontSize: 15.5)),
                                        Text(
                                          '${p.method}${p.createdAt != null ? ' · ${p.createdAt!.day}/${p.createdAt!.month}/${p.createdAt!.year}' : ''}',
                                          style: const TextStyle(
                                              color: AppColors.textSecondary,
                                              fontSize: 12.5),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Text(
                                    p.status[0].toUpperCase() +
                                        p.status.substring(1),
                                    style: TextStyle(
                                      color: p.status == 'paid'
                                          ? AppColors.success
                                          : p.status == 'rejected'
                                              ? AppColors.danger
                                              : AppColors.warning,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            )),
                    ],
                  ),
                ),
    );
  }
}
