import 'package:flutter/material.dart';
import 'package:flutter_stripe/flutter_stripe.dart' hide Address;
import 'package:url_launcher/url_launcher.dart';
import 'package:provider/provider.dart';

import '../models/order.dart';
import '../models/user.dart';
import '../providers/auth_provider.dart';
import '../providers/cart_provider.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../widgets/category_product_image.dart';
import '../widgets/gradient_button.dart';
import '../widgets/state_panels.dart';
import 'login_screen.dart';
import 'order_success_screen.dart';

/// Real checkout:
/// 1. delivery address (saved or new)
/// 2. coupon (quoted + finally evaluated by the server)
/// 3. payment method (Cash on Delivery, or Card via Stripe when configured)
/// 4. the server re-prices everything and creates the order — client
///    prices are never trusted, and failure never shows a fake success.
class CheckoutScreen extends StatefulWidget {
  const CheckoutScreen({super.key});

  @override
  State<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends State<CheckoutScreen> {
  static const _paynowMethods = ['ecocash', 'onemoney', 'innbucks'];
  // Defaults mirror the backend constants; replaced by /api/settings on load.
  double _deliveryFee = 6.99;
  double _freeAbove = 100;

  final _formKey = GlobalKey<FormState>();
  final _fullName = TextEditingController();
  final _phone = TextEditingController();
  final _street = TextEditingController();
  final _city = TextEditingController();
  final _state = TextEditingController();
  final _postal = TextEditingController();
  final _country = TextEditingController();
  final _coupon = TextEditingController();
  final _loyalty = TextEditingController();
  int _loyaltyPreviewPoints = 0;

  List<Address> _savedAddresses = const [];
  String? _selectedAddressId; // null = use the form below
  List<Map<String, dynamic>> _methods = const [];
  String _paymentMethod = 'cod';
  String? _publishableKey;

  double _couponDiscount = 0;
  String? _appliedCoupon;
  bool _placing = false;
  bool _quoting = false;

  @override
  void initState() {
    super.initState();
    _loadAccountData();
  }

  @override
  void dispose() {
    for (final c in [
      _fullName, _phone, _street, _city, _state, _postal, _country, _coupon, _loyalty
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _loadAccountData() async {
    final methodsFuture = ApiService.instance.fetchPaymentMethods().catchError(
        (_) => {'methods': <Map<String, dynamic>>[], 'publishableKey': null});
    final auth = context.read<AuthProvider>();
    if (auth.isAuthenticated && auth.token != null) {
      if ((auth.fullName ?? '').isNotEmpty) _fullName.text = auth.fullName!;
      try {
        final profile = await ApiService.instance.fetchProfile(auth.token!);
        if (!mounted) return;
        setState(() {
          _savedAddresses = profile.addresses;
          _selectedAddressId =
              profile.addresses.isNotEmpty ? profile.addresses.first.id : null;
        });
      } catch (_) {
        // Fall back to the manual address form.
      }
    }
    try {
      final settings = await ApiService.instance.fetchSettings();
      if (mounted) {
        setState(() {
          _deliveryFee = settings.deliveryFee;
          _freeAbove = settings.freeDeliveryThreshold;
        });
      }
    } catch (_) {
      // keep built-in defaults
    }
    final methodsData = await methodsFuture;
    if (!mounted) return;
    final methods =
        (methodsData['methods'] as List<dynamic>? ?? const []).whereType<Map<String, dynamic>>().toList();
    setState(() {
      _methods = methods.isEmpty
          ? [
              {'id': 'cod', 'label': 'Cash on Delivery', 'enabled': true},
              {'id': 'card', 'label': 'Card', 'enabled': false},
            ]
          : methods;
      _publishableKey = methodsData['publishableKey']?.toString();
    });
  }

  double get _subtotal => context.read<CartProvider>().totalPrice;
  double get _loyaltyPreviewDiscount {
    final auth = context.read<AuthProvider>();
    final points = _loyaltyPreviewPoints.clamp(0, auth.loyaltyPoints);
    final cap = _subtotal - _couponDiscount;
    return (points * 0.01).clamp(0, cap < 0 ? 0 : cap).toDouble();
  }

  double get _discounted => _subtotal - _couponDiscount - _loyaltyPreviewDiscount;
  double get _fee => _discounted >= _freeAbove || _discounted == 0 ? 0 : _deliveryFee;
  double get _total => _discounted + _fee;

  Future<void> _applyCoupon() async {
    final auth = context.read<AuthProvider>();
    final code = _coupon.text.trim().toUpperCase();
    if (code.isEmpty || !auth.isAuthenticated) return;
    setState(() => _quoting = true);
    try {
      final discount =
          await ApiService.instance.quoteCoupon(auth.token!, code, _subtotal);
      if (!mounted) return;
      setState(() {
        _couponDiscount = discount;
        _appliedCoupon = code;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _couponDiscount = 0;
        _appliedCoupon = null;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Coupon: $e')),
      );
    } finally {
      if (mounted) setState(() => _quoting = false);
    }
  }

  Address? _buildFormAddress() {
    if (!(_formKey.currentState?.validate() ?? false)) return null;
    return Address(
      label: 'Home',
      fullName: _fullName.text.trim(),
      phone: _phone.text.trim(),
      street: _street.text.trim(),
      city: _city.text.trim(),
      state: _state.text.trim(),
      postalCode: _postal.text.trim(),
      country: _country.text.trim(),
    );
  }

  Future<void> _placeOrder() async {
    final auth = context.read<AuthProvider>();
    final cart = context.read<CartProvider>();
    if (!auth.isAuthenticated) {
      await Navigator.push(
          context, MaterialPageRoute(builder: (_) => const LoginScreen()));
      return;
    }
    if (cart.items.keys.any((id) => id.startsWith('demo_'))) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text(
            'These demo/offline products cannot be ordered. Please reconnect to the shop server and try again.'),
      ));
      return;
    }

    Address? formAddress;
    if (_selectedAddressId == null) {
      formAddress = _buildFormAddress();
      if (formAddress == null) return; // form shows inline errors
    }

    setState(() => _placing = true);
    ShopOrder order;
    try {
      final loyaltyToUse = int.tryParse(_loyalty.text.trim()) ?? 0;
      order = await ApiService.instance.createOrder(
        token: auth.token!,
        items: cart.items.entries.map((e) {
          final product = e.value['product'];
          final variant = e.value['variant'];
          return <String, dynamic>{
            'productId': product.id,
            'quantity': e.value['quantity'],
            if (variant is Map && variant.isNotEmpty)
              'variant': Map<String, String>.from(
                  variant.map((k, v) => MapEntry(k.toString(), v.toString()))),
          };
        }).toList(),
        shippingAddress: _selectedAddressId == null ? formAddress : null,
        addressId: _selectedAddressId,
        paymentMethod: _paymentMethod,
        couponCode: _appliedCoupon,
        loyaltyPointsRedeemed: loyaltyToUse.clamp(0, auth.loyaltyPoints),
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _placing = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Order failed: ${e.message}')),
      );
      return;
    } catch (e) {
      if (!mounted) return;
      setState(() => _placing = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Order failed: $e')),
      );
      return;
    }
    if (!mounted) return;

    var paid = false;
    if (_paymentMethod == 'card') {
      paid = await _payByCard(auth.token!, order);
      if (!mounted) return;
    } else if (_paynowMethods.contains(_paymentMethod)) {
      paid = await _payWithPaynow(auth.token!, order, _paymentMethod);
      if (!mounted) return;
    }

    cart.clearCart();
    setState(() => _placing = false);
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => OrderSuccessScreen(order: order, paid: paid),
      ),
    );
  }

  /// Paynow (EcoCash / OneMoney / InnBucks): initiate, open the provider
  /// prompt/link, then poll until Paynow confirms. Returns true only when
  /// the backend reports the payment as paid.
  Future<bool> _payWithPaynow(String token, ShopOrder order, String method) async {
    Map<String, dynamic> initiated;
    try {
      initiated = await ApiService.instance.initiatePaynow(token, order.id, method);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Mobile money payment could not start: $e')),
        );
      }
      return false;
    }

    final browserUrl = initiated['browserUrl']?.toString() ?? '';
    final instructions = initiated['instructions']?.toString() ?? '';
    if (browserUrl.isNotEmpty) {
      try {
        await launchUrl(Uri.parse(browserUrl),
            mode: LaunchMode.externalApplication);
      } catch (_) {
        // The dialog below still shows instructions + the link text.
      }
    }

    if (!mounted) return false;
    while (true) {
      final choice = await showDialog<String>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) => AlertDialog(
          title: Text('Complete $method payment'),
          content: Text(
            instructions.isNotEmpty
                ? instructions
                : 'Approve the payment prompt on your phone, then come back and check the status.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, 'later'),
              child: const Text('Pay later'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, 'check'),
              child: const Text('I have paid — check status'),
            ),
          ],
        ),
      );
      if (choice != 'check' || !mounted) return false;
      try {
        final result = await ApiService.instance.pollPaynow(token, order.id);
        if (result['paid'] == true) return true;
        if (!mounted) return false;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text(
                  'Not confirmed yet (status: ${result['status'] ?? 'pending'}).')),
        );
        // Loop back to the dialog so the shopper can retry the check.
      } catch (e) {
        if (!mounted) return false;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not check payment status: $e')),
        );
        return false;
      }
    }
  }

  /// Returns true only when Stripe confirms the payment.
  Future<bool> _payByCard(String token, ShopOrder order) async {
    try {
      final intent = await ApiService.instance.createPaymentIntent(token, order.id);
      final clientSecret = intent['clientSecret']?.toString();
      final publishableKey =
          intent['publishableKey']?.toString() ?? _publishableKey;
      if (clientSecret == null || publishableKey == null) {
        throw const ApiException('Card payments are not configured yet.');
      }
      Stripe.publishableKey = publishableKey;
      await Stripe.instance.initPaymentSheet(
        paymentSheetParameters: SetupPaymentSheetParameters(
          paymentIntentClientSecret: clientSecret,
          merchantDisplayName: 'M2 Shop',
        ),
      );
      await Stripe.instance.presentPaymentSheet();
      await ApiService.instance.confirmPayment(
        token,
        order.id,
        intent['paymentIntentId']?.toString() ?? '',
      );
      return true;
    } on StripeException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
                'Card payment not completed (${e.error.localizedMessage ?? 'cancelled'}). Your order is saved as unpaid — you can pay from My Orders.'),
          ),
        );
      }
      return false;
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Card payment could not be completed: $e')),
        );
      }
      return false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final cart = context.watch<CartProvider>();

    if (!auth.isAuthenticated) {
      return Scaffold(
        appBar: AppBar(title: const Text('Checkout')),
        body: Padding(
          padding: const EdgeInsets.all(20),
          child: EmptyStateCard(
            icon: Icons.lock_outline_rounded,
            title: 'Sign in to check out',
            subtitle:
                'You need an account so we can deliver your order and show tracking updates.',
            actionLabel: 'Sign in',
            onAction: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const LoginScreen()),
            ),
          ),
        ),
      );
    }

    if (cart.itemCount == 0) {
      return Scaffold(
        appBar: AppBar(title: const Text('Checkout')),
        body: const Padding(
          padding: EdgeInsets.all(20),
          child: EmptyStateCard(
            icon: Icons.shopping_cart_outlined,
            title: 'Your cart is empty',
            subtitle: 'Add something you love, then come back here to check out.',
          ),
        ),
      );
    }

    final cardMethod = _methods.where((m) => m['id'] == 'card').firstOrNull;
    final cardEnabled = cardMethod?['enabled'] == true;

    return Scaffold(
      appBar: AppBar(title: const Text('Checkout')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        children: [
          const _SectionTitle('Delivery address'),
          const SizedBox(height: 10),
          RadioGroup<String?>(
            groupValue: _selectedAddressId,
            onChanged: (value) => setState(() => _selectedAddressId = value),
            child: Column(
              children: [
                ..._savedAddresses.map(
                  (address) => _addressTile(address, selected: _selectedAddressId == address.id),
                ),
                _addressTile(null, selected: _selectedAddressId == null),
              ],
            ),
          ),
          if (_selectedAddressId == null) ...[
            const SizedBox(height: 12),
            Form(
              key: _formKey,
              child: Column(
                children: [
                  _field(_fullName, 'Full name', Icons.person_outline),
                  const SizedBox(height: 10),
                  _field(_phone, 'Phone', Icons.phone_outlined),
                  const SizedBox(height: 10),
                  _field(_street, 'Street address', Icons.location_on_outlined,
                      required: true),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(child: _field(_city, 'City', Icons.location_city_outlined, required: true)),
                      const SizedBox(width: 10),
                      Expanded(child: _field(_state, 'State / region', Icons.map_outlined)),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(child: _field(_postal, 'Postal code', Icons.markunread_mailbox_outlined)),
                      const SizedBox(width: 10),
                      Expanded(child: _field(_country, 'Country', Icons.public_outlined)),
                    ],
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 24),
          const _SectionTitle('Payment method'),
          const SizedBox(height: 10),
          RadioGroup<String>(
            groupValue: _paymentMethod,
            onChanged: (value) {
              if (value != null) setState(() => _paymentMethod = value);
            },
            child: Column(
              children: _methods.map((method) {
            final id = method['id']?.toString() ?? 'cod';
            final enabled = method['enabled'] != false;
            return Container(
              margin: const EdgeInsets.only(bottom: 10),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: _paymentMethod == id ? AppColors.primary : AppColors.border,
                  width: _paymentMethod == id ? 1.6 : 1,
                ),
              ),
              child: RadioListTile<String>(
                value: id,
                enabled: enabled,
                activeColor: AppColors.primary,
                title: Text(method['label']?.toString() ?? id,
                    style: TextStyle(color: enabled ? Colors.white : AppColors.textSecondary)),
                subtitle: Text(
                  enabled
                      ? (method['description']?.toString() ?? '')
                      : 'Card payments are being configured — please use Cash on Delivery for now.',
                  style: const TextStyle(color: AppColors.textSecondary, fontSize: 12.5),
                ),
                secondary: Icon(
                  id == 'card' ? Icons.credit_card_rounded : Icons.payments_outlined,
                  color: enabled ? AppColors.primaryLight : AppColors.textSecondary,
                ),
              ),
            );
              }).toList(),
            ),
          ),
          if (!cardEnabled)
            const Padding(
              padding: EdgeInsets.only(bottom: 4),
              child: Text(
                'Secure card payments activate automatically once Stripe keys are configured on the server.',
                style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
              ),
            ),
          if (auth.loyaltyPoints > 0) ...[
            const SizedBox(height: 14),
            const _SectionTitle('Loyalty points'),
            const SizedBox(height: 10),
            TextField(
              controller: _loyalty,
              keyboardType: TextInputType.number,
              onChanged: (v) => setState(
                  () => _loyaltyPreviewPoints = int.tryParse(v.trim()) ?? 0),
              decoration: InputDecoration(
                hintText: 'Points to redeem (balance: ${auth.loyaltyPoints})',
                prefixIcon: const Icon(Icons.stars_rounded),
              ),
            ),
            if (_loyaltyPreviewDiscount > 0)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  'That saves ${_loyaltyPreviewDiscount.money} on this order.',
                  style: const TextStyle(color: AppColors.success, fontSize: 13),
                ),
              ),
          ],
          const SizedBox(height: 14),
          const _SectionTitle('Coupon code'),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _coupon,
                  textCapitalization: TextCapitalization.characters,
                  decoration: const InputDecoration(
                    hintText: 'e.g. WELCOME10',
                    prefixIcon: Icon(Icons.discount_outlined),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              FilledButton(
                onPressed: _quoting ? null : _applyCoupon,
                style: FilledButton.styleFrom(minimumSize: const Size(96, 52)),
                child: _quoting
                    ? const SizedBox(
                        width: 18, height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : const Text('Apply'),
              ),
            ],
          ),
          if (_appliedCoupon != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                'Coupon $_appliedCoupon applied — you save ${_couponDiscount.money}.',
                style: const TextStyle(color: AppColors.success, fontSize: 13),
              ),
            ),
          const SizedBox(height: 24),
          const _SectionTitle('Order summary'),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              children: [
                ...cart.items.values.map((item) {
                  final product = item['product'];
                  final qty = (item['quantity'] as int?) ?? 1;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Row(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: SizedBox(
                            width: 46,
                            height: 46,
                            child: CategoryProductImage(
                              imageUrl: product.imageUrl,
                              category: product.category,
                              fit: BoxFit.cover,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            product.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ),
                        Text('$qty × ${product.price.money}',
                            style: const TextStyle(color: AppColors.textSecondary)),
                        const SizedBox(width: 10),
                        Text((product.price * qty).money,
                            style: const TextStyle(fontWeight: FontWeight.w700)),
                      ],
                    ),
                  );
                }),
                const Divider(height: 20),
                _summaryRow('Subtotal', _subtotal.money),
                if (_couponDiscount > 0)
                  _summaryRow('Coupon discount', '-${_couponDiscount.money}',
                      color: AppColors.success),
                if (_loyaltyPreviewDiscount > 0)
                  _summaryRow(
                      'Loyalty discount', '-${_loyaltyPreviewDiscount.money}',
                      color: AppColors.success),
                _summaryRow('Delivery', _fee == 0 ? 'FREE' : _fee.money,
                    color: _fee == 0 ? AppColors.success : null),
                const SizedBox(height: 8),
                Row(
                  children: [
                    const Text('Total',
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                    const Spacer(),
                    Text(_total.money,
                        style: const TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.w800,
                            color: AppColors.primaryLight)),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          GradientButton(
            label: _paymentMethod == 'card' ? 'Pay ${_total.money}' : 'Place order',
            icon: Icons.lock_rounded,
            loading: _placing,
            onPressed: _placing ? null : _placeOrder,
          ),
          const SizedBox(height: 10),
          const Text(
            'Prices and availability are confirmed by the server when your order is placed.',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
          ),
        ],
      ),
    );
  }

  Widget _addressTile(Address? address, {required bool selected}) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: selected ? AppColors.primary : AppColors.border,
          width: selected ? 1.6 : 1,
        ),
      ),
      child: RadioListTile<String?>(
        value: address?.id,
        activeColor: AppColors.primary,
        title: Text(address == null ? 'New address' : address.label),
        subtitle: Text(
          address == null
              ? 'Enter a delivery address below'
              : address.summary,
          style: const TextStyle(color: AppColors.textSecondary, fontSize: 12.5),
        ),
      ),
    );
  }

  Widget _field(TextEditingController controller, String label, IconData icon,
      {bool required = false}) {
    return TextFormField(
      controller: controller,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon),
      ),
      validator: required
          ? (value) =>
              (value == null || value.trim().isEmpty) ? '$label is required' : null
          : null,
    );
  }

  Widget _summaryRow(String label, String value, {Color? color}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Text(label, style: const TextStyle(color: AppColors.textSecondary)),
          const Spacer(),
          Text(value,
              style: TextStyle(
                fontWeight: FontWeight.w700,
                color: color ?? Colors.white,
              )),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(text,
        style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700));
  }
}
