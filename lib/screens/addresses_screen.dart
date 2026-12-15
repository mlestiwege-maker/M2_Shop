import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/user.dart';
import '../providers/auth_provider.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../widgets/gradient_button.dart';
import '../widgets/state_panels.dart';

/// Saved delivery addresses, managed via the API (max 10).
class AddressesScreen extends StatefulWidget {
  const AddressesScreen({super.key});

  @override
  State<AddressesScreen> createState() => _AddressesScreenState();
}

class _AddressesScreenState extends State<AddressesScreen> {
  List<Address> _addresses = const [];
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
      final profile = await ApiService.instance.fetchProfile(auth.token!);
      if (!mounted) return;
      setState(() {
        _addresses = profile.addresses;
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

  Future<void> _delete(Address address) async {
    final auth = context.read<AuthProvider>();
    if (!auth.isAuthenticated || address.id == null) return;
    final confirm = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete address?'),
        content: Text('${address.label} — ${address.summary}'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Delete', style: TextStyle(color: AppColors.danger)),
          ),
        ],
      ),
    );
    if (!(confirm ?? false)) return;
    try {
      await ApiService.instance.deleteAddress(auth.token!, address.id!);
      await _load();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not delete address: $e')),
      );
    }
  }

  Future<void> _add() async {
    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => const _AddressFormScreen()),
    );
    if (saved ?? false) _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Saved Addresses')),
      floatingActionButton: FloatingActionButton(
        onPressed: _add,
        backgroundColor: AppColors.primary,
        child: const Icon(Icons.add_rounded, color: Colors.white),
      ),
      body: _loading
          ? const Center(
              child: CircularProgressIndicator(color: AppColors.primaryLight))
          : _error != null
              ? Padding(
                  padding: const EdgeInsets.all(20),
                  child: ErrorStateCard(message: _error!, onRetry: _load),
                )
              : _addresses.isEmpty
                  ? const Padding(
                      padding: EdgeInsets.all(20),
                      child: EmptyStateCard(
                        icon: Icons.location_off_outlined,
                        title: 'No saved addresses',
                        subtitle:
                            'Tap + to add a delivery address you can reuse at checkout.',
                      ),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.all(16),
                      itemCount: _addresses.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 12),
                      itemBuilder: (context, index) {
                        final address = _addresses[index];
                        return Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: AppColors.surface,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: AppColors.border),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.location_on_outlined,
                                  color: AppColors.primaryLight),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(address.label,
                                        style: const TextStyle(
                                            fontWeight: FontWeight.w700)),
                                    const SizedBox(height: 3),
                                    Text(address.summary,
                                        style: const TextStyle(
                                            color: AppColors.textSecondary,
                                            fontSize: 13)),
                                    if (address.phone.isNotEmpty)
                                      Text(address.phone,
                                          style: const TextStyle(
                                              color: AppColors.textSecondary,
                                              fontSize: 13)),
                                  ],
                                ),
                              ),
                              IconButton(
                                tooltip: 'Delete address',
                                icon: const Icon(Icons.delete_outline_rounded,
                                    color: AppColors.danger),
                                onPressed: () => _delete(address),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
    );
  }
}

class _AddressFormScreen extends StatefulWidget {
  const _AddressFormScreen();

  @override
  State<_AddressFormScreen> createState() => _AddressFormScreenState();
}

class _AddressFormScreenState extends State<_AddressFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _label = TextEditingController(text: 'Home');
  final _fullName = TextEditingController();
  final _phone = TextEditingController();
  final _street = TextEditingController();
  final _city = TextEditingController();
  final _state = TextEditingController();
  final _postal = TextEditingController();
  final _country = TextEditingController();
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _fullName.text = context.read<AuthProvider>().fullName ?? '';
  }

  @override
  void dispose() {
    for (final c in [_label, _fullName, _phone, _street, _city, _state, _postal, _country]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final auth = context.read<AuthProvider>();
    if (!auth.isAuthenticated) return;
    setState(() => _saving = true);
    try {
      await ApiService.instance.addAddress(
        auth.token!,
        Address(
          label: _label.text.trim().isEmpty ? 'Home' : _label.text.trim(),
          fullName: _fullName.text.trim(),
          phone: _phone.text.trim(),
          street: _street.text.trim(),
          city: _city.text.trim(),
          state: _state.text.trim(),
          postalCode: _postal.text.trim(),
          country: _country.text.trim(),
        ),
      );
      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not save address: $e')),
      );
    }
  }

  Widget _field(TextEditingController c, String label, IconData icon,
      {bool required = false}) {
    return TextFormField(
      controller: c,
      decoration: InputDecoration(labelText: label, prefixIcon: Icon(icon)),
      validator: required
          ? (v) => (v == null || v.trim().isEmpty) ? '$label is required' : null
          : null,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Add address')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
          children: [
            _field(_label, 'Label (Home, Office...)', Icons.label_outline_rounded),
            const SizedBox(height: 12),
            _field(_fullName, 'Full name', Icons.person_outline_rounded),
            const SizedBox(height: 12),
            _field(_phone, 'Phone', Icons.phone_outlined),
            const SizedBox(height: 12),
            _field(_street, 'Street address', Icons.location_on_outlined, required: true),
            const SizedBox(height: 12),
            _field(_city, 'City', Icons.location_city_outlined, required: true),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(child: _field(_state, 'State / region', Icons.map_outlined)),
                const SizedBox(width: 12),
                Expanded(child: _field(_postal, 'Postal code', Icons.markunread_mailbox_outlined)),
              ],
            ),
            const SizedBox(height: 12),
            _field(_country, 'Country', Icons.public_outlined),
            const SizedBox(height: 22),
            GradientButton(
              label: 'Save address',
              loading: _saving,
              onPressed: _saving ? null : _save,
            ),
          ],
        ),
      ),
    );
  }
}
