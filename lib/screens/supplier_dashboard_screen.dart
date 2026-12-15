import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import '../services/api_service.dart';

class SupplierDashboardScreen extends StatefulWidget {
  const SupplierDashboardScreen({super.key});

  @override
  State<SupplierDashboardScreen> createState() => _SupplierDashboardScreenState();
}

class _SupplierDashboardScreenState extends State<SupplierDashboardScreen> {
  late final Future<List<Map<String, dynamic>>> _suppliers;
  late final Future<List<Map<String, dynamic>>> _orders;
  late final Future<List<Map<String, dynamic>>> _rfqs;

  @override
  void initState() {
    super.initState();
    final token = context.read<AuthProvider>().token;
    _suppliers = ApiService.instance.fetchSuppliers();
    _orders = ApiService.instance.fetchOrders(token: token);
    _rfqs = ApiService.instance.fetchRfqs(token: token);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).canvasColor,
      floatingActionButton: const _CompareFab(),
      appBar: AppBar(
        backgroundColor: Theme.of(context).canvasColor,
        title: const Text('Supplier Dashboard'),
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          setState(() {
            final token = context.read<AuthProvider>().token;
            _suppliers = ApiService.instance.fetchSuppliers();
            _orders = ApiService.instance.fetchOrders(token: token);
            _rfqs = ApiService.instance.fetchRfqs(token: token);
          });
        },
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              LayoutBuilder(builder: (context, constraints) {
                final wide = constraints.maxWidth > 720;
                return wide
                    ? Row(children: [
                        Expanded(child: _metricCard('My Orders', _orders, Icons.receipt_long)),
                        const SizedBox(width: 12),
                        Expanded(child: _metricCard('My RFQs', _rfqs, Icons.request_quote)),
                        const SizedBox(width: 12),
                        Expanded(child: _metricCard('Suppliers', _suppliers, Icons.storefront)),
                      ])
                    : Column(children: [
                        _metricCard('My Orders', _orders, Icons.receipt_long),
                        const SizedBox(height: 12),
                        _metricCard('My RFQs', _rfqs, Icons.request_quote),
                        const SizedBox(height: 12),
                        _metricCard('Suppliers', _suppliers, Icons.storefront),
                      ]);
              }),
              const SizedBox(height: 20),
              const Text('Quick Actions',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
              const SizedBox(height: 8),
              LayoutBuilder(builder: (context, constraints) {
                final wide = constraints.maxWidth > 720;
                final actions = [
                  _QuickChip(label: 'Create RFQ', icon: Icons.add, onTap: () => _open(context, '/rfq')),
                  _QuickChip(label: 'Contact Supplier', icon: Icons.chat, onTap: () => _open(context, '/messages')),
                  _QuickChip(label: 'Track Order', icon: Icons.local_shipping, onTap: () => _open(context, '/orders')),
                  _QuickChip(label: 'Saved Suppliers', icon: Icons.bookmark, onTap: () => _open(context, '/suppliers')),
                ];
                if (wide) {
                  return Wrap(spacing: 10, runSpacing: 10, children: actions);
                }
                return Column(children: [for (final a in actions) ...[a, const SizedBox(height: 8)]]);
              }),
              const SizedBox(height: 20),
              const Text('Top Suppliers',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
              const SizedBox(height: 8),
              FutureBuilder<List<Map<String, dynamic>>>(
                future: _suppliers,
                builder: (context, snapshot) {
                  final items = snapshot.data;
                  if (snapshot.hasError || items == null) {
                    return const _StateCard(icon: Icons.error, title: 'Could not load', subtitle: 'No supplier data right now.');
                  }
                  if (items.isEmpty) {
                    return const _StateCard(icon: Icons.storefront_outlined, title: 'No suppliers yet', subtitle: 'Check back later for new suppliers.');
                  }
                  return ListView.separated(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: items.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (context, i) {
                      final s = items[i];
                      final verified = s['verified'] == true;
                      return Card(
                        child: ListTile(
                          leading: CircleAvatar(
                            backgroundColor: Colors.indigo.withValues(alpha: 0.15),
                            child: Icon(
                              verified ? Icons.verified_user : Icons.store,
                              color: Colors.indigo,
                            ),
                          ),
                          title: Row(children: [
                            Expanded(child: Text(s['name']?.toString() ?? 'Unnamed supplier', maxLines: 1, overflow: TextOverflow.ellipsis)),
                            if (verified) const SizedBox(width: 6),
                            if (verified) const Icon(Icons.verified, color: Colors.amber, size: 16),
                          ]),
                          subtitle: Text('${s['country'] ?? '—'} · ${s['category'] ?? '—'} · ${s['yearsInBusiness'] ?? 0}y'),
                          trailing: chip('${s['rating']} \u2B50'),
                        ),
                      );
                    },
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget chip(String label) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: Colors.indigo.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(label, style: const TextStyle(color: Colors.indigo, fontSize: 12)),
      );

  void _open(BuildContext context, String route) {
    if (!mounted) return;
    Navigator.of(context).pushNamed(route);
  }

  Widget _metricCard(String title, Future<List<dynamic>> future, IconData icon) =>
      FutureBuilder<List>(
        future: future,
        builder: (context, snapshot) {
          final count = snapshot.data?.length ?? 0;
          return Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  Icon(icon, color: Colors.indigo, size: 26),
                  const SizedBox(height: 8),
                  Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
                  const SizedBox(height: 8),
                  Text('$count', style: const TextStyle(fontSize: 28, fontWeight: FontWeight.bold)),
                ],
              ),
            ),
          );
        },
      );
}

class _QuickChip extends StatelessWidget {
  final String label;
  final IconData icon;
  final VoidCallback onTap;

  const _QuickChip({required this.label, required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFF2E3340)),
        ),
        child: Row(children: [
          Icon(icon, color: Colors.indigo, size: 18),
          const SizedBox(width: 8),
          Text(label, style: const TextStyle(color: Colors.white70)),
        ]),
      ),
    );
  }
}

class _CompareFab extends StatelessWidget {
  const _CompareFab();

  @override
  Widget build(BuildContext context) {
    return FloatingActionButton.extended(
      onPressed: () => Navigator.of(context).pushNamed('/buyer-dashboard'),
      icon: const Icon(Icons.dashboard),
      label: const Text('Buyer View'),
      backgroundColor: Colors.indigo,
    );
  }
}

class _StateCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;

  const _StateCard({required this.icon, required this.title, required this.subtitle});

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(children: [
          Icon(icon, color: Colors.white70, size: 34),
          const SizedBox(height: 10),
          Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 6),
          Text(subtitle, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white70)),
        ]),
      ),
    );
  }
}
