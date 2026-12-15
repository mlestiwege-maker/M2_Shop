import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/product.dart';
import '../models/store_settings.dart';
import '../providers/auth_provider.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../widgets/category_product_image.dart';
import '../widgets/gradient_button.dart';
import '../widgets/rating_stars.dart';
import '../widgets/state_panels.dart';

String _tokenOf(BuildContext context) =>
    context.read<AuthProvider>().token ?? '';

Future<void> _showError(BuildContext context, Object e) async {
  if (!context.mounted) return;
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(content: Text('Failed: $e')),
  );
}

// ---------------------------------------------------------------------------
// Products & inventory
// ---------------------------------------------------------------------------

class AdminProductsScreen extends StatefulWidget {
  const AdminProductsScreen({super.key});

  @override
  State<AdminProductsScreen> createState() => _AdminProductsScreenState();
}

class _AdminProductsScreenState extends State<AdminProductsScreen> {
  List<Product> _products = const [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final products =
          await ApiService.instance.fetchProducts(sort: 'newest');
      if (!mounted) return;
      setState(() {
        _products = products;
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

  Future<void> _adjustStock(Product product, int delta) async {
    final token = _tokenOf(context);
    final newStock = (product.stock + delta).clamp(0, 1000000);
    final ok = await ApiService.instance
        .updateProduct(product.id, product.copyWith(stock: newStock), token);
    if (!mounted) return;
    if (ok) {
      setState(() {
        _products = _products
            .map((p) => p.id == product.id ? p.copyWith(stock: newStock) : p)
            .toList();
      });
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not update stock.')),
      );
    }
  }

  Future<void> _delete(Product product) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete product?'),
        content: Text('${product.name} will be removed from the shop.'),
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
    if (!(confirm ?? false) || !mounted) return;
    final ok = await ApiService.instance
        .deleteProduct(product.id, _tokenOf(context));
    if (!mounted) return;
    if (ok) {
      setState(() => _products = _products.where((p) => p.id != product.id).toList());
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not delete product.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Products & Inventory')),
      body: _loading
          ? const Center(
              child: CircularProgressIndicator(color: AppColors.primaryLight))
          : _error != null
              ? Padding(
                  padding: const EdgeInsets.all(20),
                  child: ErrorStateCard(message: _error!, onRetry: _load),
                )
              : _products.isEmpty
                  ? const Padding(
                      padding: EdgeInsets.all(20),
                      child: EmptyStateCard(
                        icon: Icons.inventory_2_outlined,
                        title: 'No products',
                        subtitle: 'Products added by sellers will appear here.',
                      ),
                    )
                  : RefreshIndicator(
                      color: AppColors.primaryLight,
                      onRefresh: _load,
                      child: ListView.separated(
                        padding: const EdgeInsets.all(16),
                        itemCount: _products.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 12),
                        itemBuilder: (context, index) {
                          final product = _products[index];
                          return Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: AppColors.surface,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: AppColors.border),
                            ),
                            child: Row(
                              children: [
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(12),
                                  child: SizedBox(
                                    width: 56,
                                    height: 56,
                                    child: CategoryProductImage(
                                      imageUrl: product.imageUrl,
                                      category: product.category,
                                      fit: BoxFit.cover,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(product.name,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                              fontWeight: FontWeight.w700)),
                                      Text(
                                        '${product.price.money} · ${product.category}',
                                        style: const TextStyle(
                                            color: AppColors.textSecondary,
                                            fontSize: 12.5),
                                      ),
                                      const SizedBox(height: 6),
                                      Row(
                                        children: [
                                          _stockButton(Icons.remove,
                                              () => _adjustStock(product, -1)),
                                          SizedBox(
                                            width: 86,
                                            child: Text(
                                              '${product.stock} in stock',
                                              textAlign: TextAlign.center,
                                              style: TextStyle(
                                                color: product.stock == 0
                                                    ? AppColors.danger
                                                    : product.stock <= 5
                                                        ? AppColors.warning
                                                        : Colors.white,
                                                fontWeight: FontWeight.w700,
                                                fontSize: 13,
                                              ),
                                            ),
                                          ),
                                          _stockButton(Icons.add,
                                              () => _adjustStock(product, 1)),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                                IconButton(
                                  tooltip: 'Delete product',
                                  icon: const Icon(Icons.delete_outline_rounded,
                                      color: AppColors.danger),
                                  onPressed: () => _delete(product),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
    );
  }

  Widget _stockButton(IconData icon, VoidCallback onTap) {
    return Material(
      color: AppColors.surfaceAlt,
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: onTap,
        child: SizedBox(
          width: 30,
          height: 30,
          child: Icon(icon, size: 16),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Categories
// ---------------------------------------------------------------------------

class AdminCategoriesScreen extends StatefulWidget {
  const AdminCategoriesScreen({super.key});

  @override
  State<AdminCategoriesScreen> createState() => _AdminCategoriesScreenState();
}

class _AdminCategoriesScreenState extends State<AdminCategoriesScreen> {
  List<Map<String, dynamic>> _categories = const [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final categories = await ApiService.instance.fetchCategoryInfos();
      if (!mounted) return;
      setState(() {
        _categories = categories;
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

  Future<void> _create() async {
    final controller = TextEditingController();
    final submitted = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('New category'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(labelText: 'Category name'),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Create')),
        ],
      ),
    );
    final name = controller.text.trim();
    if (!(submitted ?? false) || name.isEmpty || !mounted) return;
    try {
      await ApiService.instance.createCategory(_tokenOf(context), name);
      if (!mounted) return;
      _load();
    } catch (e) {
      await _showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Categories')),
      floatingActionButton: FloatingActionButton(
        onPressed: _create,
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
              : ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: _categories.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final c = _categories[index];
                    return ListTile(
                      tileColor: AppColors.surface,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                        side: const BorderSide(color: AppColors.border),
                      ),
                      leading: const Icon(Icons.category_outlined,
                          color: AppColors.primaryLight),
                      title: Text('${c['name'] ?? ''}',
                          style: const TextStyle(fontWeight: FontWeight.w600)),
                      trailing: Text(
                        '${c['productCount'] ?? 0} products',
                        style: const TextStyle(color: AppColors.textSecondary),
                      ),
                    );
                  },
                ),
    );
  }
}

// ---------------------------------------------------------------------------
// Coupons
// ---------------------------------------------------------------------------

class AdminCouponsScreen extends StatefulWidget {
  const AdminCouponsScreen({super.key});

  @override
  State<AdminCouponsScreen> createState() => _AdminCouponsScreenState();
}

class _AdminCouponsScreenState extends State<AdminCouponsScreen> {
  List<Map<String, dynamic>> _coupons = const [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final coupons =
          await ApiService.instance.fetchActiveCoupons(_tokenOf(context));
      if (!mounted) return;
      setState(() {
        _coupons = coupons;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      await _showError(context, e);
    }
  }

  Future<void> _create() async {
    final codeController = TextEditingController();
    final percentController = TextEditingController(text: '10');
    final descController = TextEditingController();
    final submitted = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('New coupon'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: codeController,
              textCapitalization: TextCapitalization.characters,
              decoration: const InputDecoration(labelText: 'Code (e.g. SAVE20)'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: percentController,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Discount % (1–90)'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: descController,
              decoration: const InputDecoration(labelText: 'Description (optional)'),
            ),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Create')),
        ],
      ),
    );
    final code = codeController.text.trim().toUpperCase();
    final percent = double.tryParse(percentController.text.trim()) ?? 0;
    if (!(submitted ?? false) || code.isEmpty || percent < 1 || percent > 90 || !mounted) {
      return;
    }
    try {
      await ApiService.instance.createCoupon(
        _tokenOf(context),
        code: code,
        discountPercent: percent,
        description: descController.text.trim(),
      );
      if (!mounted) return;
      _load();
    } catch (e) {
      await _showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Coupons')),
      floatingActionButton: FloatingActionButton(
        onPressed: _create,
        backgroundColor: AppColors.primary,
        child: const Icon(Icons.add_rounded, color: Colors.white),
      ),
      body: _loading
          ? const Center(
              child: CircularProgressIndicator(color: AppColors.primaryLight))
          : _coupons.isEmpty
              ? const Padding(
                  padding: EdgeInsets.all(20),
                  child: EmptyStateCard(
                    icon: Icons.discount_outlined,
                    title: 'No active coupons',
                    subtitle: 'Tap + to create a promotional code.',
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: _coupons.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final c = _coupons[index];
                    return Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        gradient: AppColors.gradientPromo,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.discount_rounded, color: Colors.white),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('${c['code'] ?? ''}',
                                    style: const TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: 1)),
                                Text(
                                  '${c['discountPercent']}% off${(c['description']?.toString() ?? '').isNotEmpty ? ' · ${c['description']}' : ''}',
                                  style: const TextStyle(
                                      color: Colors.white70, fontSize: 12.5),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
    );
  }
}

// ---------------------------------------------------------------------------
// Customers & staff
// ---------------------------------------------------------------------------

class AdminCustomersScreen extends StatefulWidget {
  const AdminCustomersScreen({super.key});

  @override
  State<AdminCustomersScreen> createState() => _AdminCustomersScreenState();
}

class _AdminCustomersScreenState extends State<AdminCustomersScreen> {
  List<Map<String, dynamic>> _users = const [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final users = await ApiService.instance.fetchAdminUsers(_tokenOf(context));
      if (!mounted) return;
      setState(() {
        _users = users;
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

  Future<void> _setRole(Map<String, dynamic> user, String role) async {
    try {
      await ApiService.instance
          .setUserRole(_tokenOf(context), '${user['id']}', role);
      if (!mounted) return;
      _load();
    } catch (e) {
      await _showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    return Scaffold(
      appBar: AppBar(title: const Text('Customers & Staff')),
      body: _loading
          ? const Center(
              child: CircularProgressIndicator(color: AppColors.primaryLight))
          : _error != null
              ? Padding(
                  padding: const EdgeInsets.all(20),
                  child: ErrorStateCard(message: _error!, onRetry: _load),
                )
              : ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: _users.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final user = _users[index];
                    final role = user['role']?.toString() ?? 'buyer';
                    final isSelf = '${user['id']}' == auth.userId;
                    return ListTile(
                      tileColor: AppColors.surface,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                        side: const BorderSide(color: AppColors.border),
                      ),
                      leading: CircleAvatar(
                        backgroundColor: AppColors.primary.withValues(alpha: 0.25),
                        child: Text(
                          (user['fullName']?.toString().isNotEmpty ?? false)
                              ? user['fullName'].toString()[0].toUpperCase()
                              : '?',
                          style: const TextStyle(
                              color: AppColors.primaryLight,
                              fontWeight: FontWeight.w700),
                        ),
                      ),
                      title: Text('${user['fullName'] ?? ''}',
                          style: const TextStyle(fontWeight: FontWeight.w600)),
                      subtitle: Text(
                        '${user['email'] ?? ''}\n$role · ${user['loyaltyPoints'] ?? 0} pts',
                      ),
                      isThreeLine: true,
                      trailing: isSelf
                          ? const Text('You',
                              style: TextStyle(color: AppColors.textSecondary))
                          : PopupMenuButton<String>(
                              icon: const Icon(Icons.more_vert_rounded),
                              onSelected: (r) => _setRole(user, r),
                              itemBuilder: (context) => const [
                                PopupMenuItem(value: 'buyer', child: Text('Make customer')),
                                PopupMenuItem(value: 'supplier', child: Text('Make seller')),
                                PopupMenuItem(value: 'admin', child: Text('Make admin')),
                              ],
                            ),
                    );
                  },
                ),
    );
  }
}

// ---------------------------------------------------------------------------
// Review moderation
// ---------------------------------------------------------------------------

class AdminReviewsScreen extends StatefulWidget {
  const AdminReviewsScreen({super.key});

  @override
  State<AdminReviewsScreen> createState() => _AdminReviewsScreenState();
}

class _AdminReviewsScreenState extends State<AdminReviewsScreen> {
  List<Map<String, dynamic>> _reviews = const [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final reviews =
          await ApiService.instance.fetchAdminReviews(_tokenOf(context));
      if (!mounted) return;
      setState(() {
        _reviews = reviews;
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Review Moderation')),
      body: _loading
          ? const Center(
              child: CircularProgressIndicator(color: AppColors.primaryLight))
          : _error != null
              ? Padding(
                  padding: const EdgeInsets.all(20),
                  child: ErrorStateCard(message: _error!, onRetry: _load),
                )
              : _reviews.isEmpty
                  ? const Padding(
                      padding: EdgeInsets.all(20),
                      child: EmptyStateCard(
                        icon: Icons.rate_review_outlined,
                        title: 'No reviews',
                        subtitle: 'Customer reviews will be listed here for moderation.',
                      ),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.all(16),
                      itemCount: _reviews.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 12),
                      itemBuilder: (context, index) {
                        final r = _reviews[index];
                        final user = r['user'];
                        final userName = user is Map
                            ? (user['fullName']?.toString() ?? 'Customer')
                            : 'Customer';
                        return Container(
                          padding: const EdgeInsets.all(14),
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
                                  Expanded(
                                    child: Text(
                                      '${r['productName'] ?? 'Product'} · $userName',
                                      style: const TextStyle(
                                          fontWeight: FontWeight.w700),
                                    ),
                                  ),
                                  RatingStars(
                                      rating: (r['rating'] as num?)?.toDouble() ?? 0,
                                      size: 14),
                                  IconButton(
                                    tooltip: 'Delete review',
                                    icon: const Icon(
                                        Icons.delete_outline_rounded,
                                        color: AppColors.danger),
                                    onPressed: () async {
                                      final messenger =
                                          ScaffoldMessenger.of(context);
                                      try {
                                        await ApiService.instance.deleteAdminReview(
                                            _tokenOf(context), '${r['id']}');
                                        if (!mounted) return;
                                        _load();
                                      } catch (e) {
                                        messenger.showSnackBar(
                                          SnackBar(
                                              content:
                                                  Text('Failed: $e')),
                                        );
                                      }
                                    },
                                  ),
                                ],
                              ),
                              if ((r['comment']?.toString() ?? '').isNotEmpty)
                                Text('${r['comment']}',
                                    style: const TextStyle(
                                        color: AppColors.textSecondary, height: 1.45)),
                            ],
                          ),
                        );
                      },
                    ),
    );
  }
}

// ---------------------------------------------------------------------------
// Audit log
// ---------------------------------------------------------------------------

class AdminAuditScreen extends StatefulWidget {
  const AdminAuditScreen({super.key});

  @override
  State<AdminAuditScreen> createState() => _AdminAuditScreenState();
}

class _AdminAuditScreenState extends State<AdminAuditScreen> {
  List<Map<String, dynamic>> _entries = const [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final entries =
          await ApiService.instance.fetchAuditLog(_tokenOf(context));
      if (!mounted) return;
      setState(() {
        _entries = entries;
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Audit Log')),
      body: _loading
          ? const Center(
              child: CircularProgressIndicator(color: AppColors.primaryLight))
          : _error != null
              ? Padding(
                  padding: const EdgeInsets.all(20),
                  child: ErrorStateCard(message: _error!, onRetry: _load),
                )
              : _entries.isEmpty
                  ? const Padding(
                      padding: EdgeInsets.all(20),
                      child: EmptyStateCard(
                        icon: Icons.fact_check_outlined,
                        title: 'No activity yet',
                        subtitle: 'Administrative actions will be recorded here.',
                      ),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.all(16),
                      itemCount: _entries.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 10),
                      itemBuilder: (context, index) {
                        final e = _entries[index];
                        final created = e['createdAt']?.toString() ?? '';
                        final dateLabel = created.length >= 10
                            ? created.substring(0, 10)
                            : created;
                        return ListTile(
                          tileColor: AppColors.surface,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                            side: const BorderSide(color: AppColors.border),
                          ),
                          leading: const Icon(Icons.history_rounded,
                              color: AppColors.primaryLight),
                          title: Text('${e['action'] ?? ''}',
                              style: const TextStyle(fontWeight: FontWeight.w600)),
                          subtitle: Text(
                              '${e['actorName'] ?? ''} · $dateLabel${(e['entity']?.toString() ?? '').isNotEmpty ? ' · ${e['entity']}' : ''}'),
                        );
                      },
                    ),
    );
  }
}

// ---------------------------------------------------------------------------
// Store settings
// ---------------------------------------------------------------------------

class AdminSettingsScreen extends StatefulWidget {
  const AdminSettingsScreen({super.key});

  @override
  State<AdminSettingsScreen> createState() => _AdminSettingsScreenState();
}

class _AdminSettingsScreenState extends State<AdminSettingsScreen> {
  final _storeName = TextEditingController();
  final _supportEmail = TextEditingController();
  final _supportPhone = TextEditingController();
  final _whatsapp = TextEditingController();
  final _deliveryFee = TextEditingController();
  final _freeAbove = TextEditingController();
  final _bank = TextEditingController();
  bool _loading = true;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    for (final c in [_storeName, _supportEmail, _supportPhone, _whatsapp, _deliveryFee, _freeAbove, _bank]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final s = await ApiService.instance.fetchSettings();
      if (!mounted) return;
      setState(() {
        _storeName.text = s.storeName;
        _supportEmail.text = s.supportEmail;
        _supportPhone.text = s.supportPhone;
        _whatsapp.text = s.whatsappNumber;
        _deliveryFee.text = s.deliveryFee.toString();
        _freeAbove.text = s.freeDeliveryThreshold.toString();
        _bank.text = s.bankTransferInstructions;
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

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      final s = await ApiService.instance.updateSettings(
        _tokenOf(context),
        StoreSettings(
          storeName: _storeName.text.trim(),
          supportEmail: _supportEmail.text.trim(),
          supportPhone: _supportPhone.text.trim(),
          whatsappNumber: _whatsapp.text.trim(),
          deliveryFee: double.tryParse(_deliveryFee.text.trim()) ?? 6.99,
          freeDeliveryThreshold: double.tryParse(_freeAbove.text.trim()) ?? 100,
          bankTransferInstructions: _bank.text.trim(),
        ),
      );
      if (!mounted) return;
      setState(() {
        _deliveryFee.text = s.deliveryFee.toString();
        _freeAbove.text = s.freeDeliveryThreshold.toString();
        _saving = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Store settings saved.')),
      );
      Navigator.pop(context);
    } catch (e) {
      await _showError(context, e);
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _field(TextEditingController c, String label, IconData icon,
      {TextInputType? keyboard}) {
    return TextField(
      controller: c,
      keyboardType: keyboard,
      decoration: InputDecoration(labelText: label, prefixIcon: Icon(icon)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Store Settings')),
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
                    _field(_storeName, 'Store name', Icons.store_outlined),
                    const SizedBox(height: 12),
                    _field(_supportEmail, 'Support email', Icons.mail_outline_rounded,
                        keyboard: TextInputType.emailAddress),
                    const SizedBox(height: 12),
                    _field(_supportPhone, 'Support phone', Icons.phone_outlined,
                        keyboard: TextInputType.phone),
                    const SizedBox(height: 12),
                    _field(_whatsapp, 'WhatsApp number', Icons.chat_bubble_outline_rounded,
                        keyboard: TextInputType.phone),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(child: _field(_deliveryFee, 'Delivery fee (\$)',
                            Icons.local_shipping_outlined,
                            keyboard: TextInputType.numberWithOptions(decimal: true))),
                        const SizedBox(width: 12),
                        Expanded(child: _field(_freeAbove, 'Free delivery above (\$)',
                            Icons.loyalty_outlined,
                            keyboard: TextInputType.numberWithOptions(decimal: true))),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _bank,
                      maxLines: 4,
                      decoration: const InputDecoration(
                        labelText: 'Bank transfer instructions',
                        prefixIcon: Icon(Icons.account_balance_outlined),
                      ),
                    ),
                    const SizedBox(height: 22),
                    GradientButton(
                      label: 'Save settings',
                      loading: _saving,
                      onPressed: _saving ? null : _save,
                    ),
                  ],
                ),
    );
  }
}
