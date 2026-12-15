import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../models/store.dart';
import '../providers/auth_provider.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../widgets/gradient_button.dart';
import '../widgets/state_panels.dart';
import 'login_screen.dart';

/// Seller's own store: create (pending approval) or edit + logo upload.
class MyStoreScreen extends StatefulWidget {
  const MyStoreScreen({super.key});

  @override
  State<MyStoreScreen> createState() => _MyStoreScreenState();
}

class _MyStoreScreenState extends State<MyStoreScreen> {
  final _name = TextEditingController();
  final _desc = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _address = TextEditingController();
  StoreProfile? _store;
  bool _loading = true;
  bool _saving = false;
  bool _uploading = false;
  String? _error;
  final ImagePicker _picker = ImagePicker();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    for (final c in [_name, _desc, _email, _phone, _address]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    final auth = context.read<AuthProvider>();
    if (!auth.isAuthenticated) {
      setState(() => _loading = false);
      return;
    }
    try {
      final store = await ApiService.instance.fetchMyStore(auth.token!);
      if (!mounted) return;
      setState(() {
        _store = store;
        _loading = false;
        if (store != null) {
          _name.text = store.name;
          _desc.text = store.description;
          _email.text = store.contactEmail;
          _phone.text = store.contactPhone;
          _address.text = store.address;
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  Future<void> _save() async {
    final auth = context.read<AuthProvider>();
    if (!auth.isAuthenticated) return;
    final name = _name.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Store name is required')),
      );
      return;
    }
    setState(() => _saving = true);
    final draft = StoreProfile(
      id: _store?.id ?? '',
      name: name,
      slug: _store?.slug ?? '',
      description: _desc.text.trim(),
      logoUrl: _store?.logoUrl,
      contactEmail: _email.text.trim(),
      contactPhone: _phone.text.trim(),
      address: _address.text.trim(),
      status: _store?.status ?? 'pending',
    );
    try {
      final saved = _store == null
          ? await ApiService.instance.createMyStore(auth.token!, draft)
          : await ApiService.instance.updateMyStore(auth.token!, draft);
      if (!mounted) return;
      setState(() {
        _store = saved;
        _saving = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(_store?.status == 'pending'
              ? 'Store created — an administrator will review and approve it.'
              : 'Store saved.'),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not save store: $e')),
      );
    }
  }

  Future<void> _pickLogo() async {
    final auth = context.read<AuthProvider>();
    if (!auth.isAuthenticated || _store == null) return;
    final picked = await _picker.pickImage(
        source: ImageSource.gallery, maxWidth: 512, maxHeight: 512, imageQuality: 85);
    if (picked == null || !mounted) return;
    setState(() => _uploading = true);
    try {
      final bytes = await picked.readAsBytes();
      final updated =
          await ApiService.instance.uploadStoreLogo(auth.token!, bytes, picked.name);
      if (!mounted) return;
      setState(() {
        _store = updated;
        _uploading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _uploading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Logo upload failed: $e')),
      );
    }
  }

  Widget _field(TextEditingController c, String label, IconData icon,
      {int maxLines = 1}) {
    return TextField(
      controller: c,
      maxLines: maxLines,
      decoration: InputDecoration(labelText: label, prefixIcon: Icon(icon)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    if (!auth.isAuthenticated) {
      return Scaffold(
        appBar: AppBar(title: const Text('My Store')),
        body: Padding(
          padding: const EdgeInsets.all(20),
          child: EmptyStateCard(
            icon: Icons.lock_outline_rounded,
            title: 'Sign in as a seller',
            subtitle: 'Register with a seller account to open your store.',
            actionLabel: 'Sign in',
            onAction: () => Navigator.push(context,
                MaterialPageRoute(builder: (_) => const LoginScreen())),
          ),
        ),
      );
    }

    final status = _store?.status;
    final (statusText, statusColor) = switch (status) {
      'approved' => ('Approved — your products are live', AppColors.success),
      'suspended' => ('Suspended — contact support', AppColors.danger),
      'pending' => ('Pending approval by marketplace admin', AppColors.warning),
      _ => ('No store yet — create one to start selling', AppColors.textSecondary),
    };

    return Scaffold(
      appBar: AppBar(title: const Text('My Store')),
      body: _loading
          ? const Center(
              child: CircularProgressIndicator(color: AppColors.primaryLight))
          : _error != null
              ? Padding(
                  padding: const EdgeInsets.all(20),
                  child: ErrorStateCard(message: _error!, onRetry: _load),
                )
              : ListView(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
                  children: [
                    Center(
                      child: Stack(
                        children: [
                          CircleAvatar(
                            radius: 44,
                            backgroundColor:
                                AppColors.primary.withValues(alpha: 0.25),
                            backgroundImage: _store?.logoUrl != null
                                ? NetworkImage(_store!.logoUrl!)
                                : null,
                            child: _store?.logoUrl == null
                                ? const Icon(Icons.storefront_rounded,
                                    size: 34, color: AppColors.primaryLight)
                                : null,
                          ),
                          if (_store != null)
                            Positioned(
                              right: 0,
                              bottom: 0,
                              child: Material(
                                color: AppColors.primary,
                                shape: const CircleBorder(),
                                child: InkWell(
                                  customBorder: const CircleBorder(),
                                  onTap: _uploading ? null : _pickLogo,
                                  child: const SizedBox(
                                    width: 28,
                                    height: 28,
                                    child: Icon(Icons.camera_alt_rounded,
                                        size: 14, color: Colors.white),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    Center(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          color: statusColor.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                              color: statusColor.withValues(alpha: 0.5)),
                        ),
                        child: Text(statusText,
                            style: TextStyle(
                                color: statusColor,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700)),
                      ),
                    ),
                    const SizedBox(height: 22),
                    _field(_name, 'Store name', Icons.storefront_outlined),
                    const SizedBox(height: 12),
                    _field(_desc, 'Description', Icons.description_outlined,
                        maxLines: 3),
                    const SizedBox(height: 12),
                    _field(_email, 'Contact email', Icons.mail_outline_rounded),
                    const SizedBox(height: 12),
                    _field(_phone, 'Contact phone', Icons.phone_outlined),
                    const SizedBox(height: 12),
                    _field(_address, 'Store address', Icons.location_on_outlined,
                        maxLines: 2),
                    const SizedBox(height: 22),
                    GradientButton(
                      label: _store == null ? 'Create store' : 'Save changes',
                      icon: Icons.storefront_rounded,
                      loading: _saving,
                      onPressed: _saving ? null : _save,
                    ),
                    if (_store?.status == 'pending')
                      const Padding(
                        padding: EdgeInsets.only(top: 12),
                        child: Text(
                          'You can add products as soon as an administrator approves your store.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                              color: AppColors.textSecondary, fontSize: 12.5),
                        ),
                      ),
                  ],
                ),
    );
  }
}
