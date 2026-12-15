import 'package:flutter/material.dart';
import 'package:flutter_stripe/flutter_stripe.dart';
import 'package:provider/provider.dart';

import 'providers/auth_provider.dart';
import 'providers/cart_provider.dart';
import 'providers/shopping_behavior_provider.dart';
import 'screens/admin_dashboard_screen.dart';
import 'screens/addresses_screen.dart';
import 'screens/buyer_dashboard_screen.dart';
import 'screens/cart_screen.dart';
import 'screens/checkout_screen.dart';
import 'screens/compare_screen.dart';
import 'screens/contact_screen.dart';
import 'screens/login_screen.dart';
import 'screens/main_screen.dart';
import 'screens/messages_screen.dart';
import 'screens/notifications_screen.dart';
import 'screens/orders_screen.dart';
import 'screens/delivery_screen.dart';
import 'screens/my_store_screen.dart';
import 'screens/payment_history_screen.dart';
import 'screens/seller_orders_screen.dart';
import 'screens/stores_screen.dart';
import 'screens/support_screen.dart';
import 'screens/profile_screen.dart';
import 'screens/recently_viewed_screen.dart';
import 'screens/register_screen.dart';
import 'screens/rfq_screen.dart';
import 'screens/splash_screen.dart';
import 'screens/supplier_dashboard_screen.dart';
import 'screens/suppliers_screen.dart';
import 'screens/wishlist_screen.dart';
import 'theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Optional: enables the Stripe payment sheet when a publishable key is
  // supplied at build time, e.g.
  //   flutter run --dart-define=STRIPE_PUBLISHABLE_KEY=pk_test_...
  // Cash on Delivery works without any keys.
  const stripePublishableKey = String.fromEnvironment('STRIPE_PUBLISHABLE_KEY');
  if (stripePublishableKey.isNotEmpty) {
    Stripe.publishableKey = stripePublishableKey;
  }

  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => CartProvider()..loadCart()),
        ChangeNotifierProvider(create: (_) => AuthProvider()..loadSession()),
        ChangeNotifierProvider(
            create: (_) => ShoppingBehaviorProvider()..loadState()),
      ],
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        title: 'M2 Shop',
        theme: AppTheme.dark(),
        home: const SplashScreen(),
        routes: {
          '/login': (_) => const LoginScreen(),
          '/register': (_) => const RegisterScreen(),
          '/profile': (_) => const ProfileScreen(),
          '/main': (_) => const MainScreen(),
          '/cart': (_) => const CartScreen(),
          '/checkout': (_) => const CheckoutScreen(),
          '/orders': (_) => const OrdersScreen(),
          '/addresses': (_) => const AddressesScreen(),
          '/notifications': (_) => const NotificationsScreen(),
          '/transactions': (_) => const PaymentHistoryScreen(),
          '/admin': (_) => const AdminDashboardScreen(),
          '/stores': (_) => const StoresScreen(),
          '/my-store': (_) => const MyStoreScreen(),
          '/seller-orders': (_) => const SellerOrdersScreen(),
          '/deliveries': (_) => const DeliveryScreen(),
          '/support': (_) => const SupportScreen(),
          '/contact': (_) => const ContactScreen(),
          '/suppliers': (_) => const SuppliersScreen(),
          '/rfq': (_) => const RfqScreen(),
          '/buyer-dashboard': (_) => const BuyerDashboardScreen(),
          '/supplier-dashboard': (_) => const SupplierDashboardScreen(),
          '/messages': (_) => const MessagesScreen(),
          '/wishlist': (_) => const WishlistScreen(),
          '/recently-viewed': (_) => const RecentlyViewedScreen(),
          '/compare': (_) => const CompareScreen(),
        },
      ),
    );
  }
}
