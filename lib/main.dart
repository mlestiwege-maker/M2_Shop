// lib/main.dart
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:m2/providers/cart_provider.dart';
import 'package:m2/providers/auth_provider.dart';
import 'package:m2/providers/shopping_behavior_provider.dart';
import 'package:m2/screens/login_screen.dart';
import 'package:m2/screens/main_screen.dart';
import 'package:m2/screens/register_screen.dart';
import 'package:m2/screens/profile_screen.dart';
import 'package:m2/screens/contact_screen.dart';
import 'package:m2/screens/compare_screen.dart';
import 'package:m2/screens/suppliers_screen.dart';
import 'package:m2/screens/rfq_screen.dart';
import 'package:m2/screens/buyer_dashboard_screen.dart';
import 'package:m2/screens/supplier_dashboard_screen.dart';
import 'package:m2/screens/messages_screen.dart';
import 'package:m2/screens/order_tracking_screen.dart';
import 'package:m2/screens/recently_viewed_screen.dart';
import 'package:m2/screens/wishlist_screen.dart';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => CartProvider()),
        ChangeNotifierProvider(create: (_) => AuthProvider()..loadToken()),
        ChangeNotifierProvider(create: (_) => ShoppingBehaviorProvider()..loadState()),
      ],
      child: Consumer<AuthProvider>(
        builder: (context, auth, _) {
          return MaterialApp(
            debugShowCheckedModeBanner: false,
            title: 'M2 Shop',
            theme: ThemeData(
              useMaterial3: true,
              brightness: Brightness.dark,
              colorScheme: ColorScheme.fromSeed(
                seedColor: Colors.indigo,
                brightness: Brightness.dark,
                surface: const Color(0xFF14171E),
              ),
              scaffoldBackgroundColor: const Color(0xFF0F1115),
              canvasColor: const Color(0xFF0F1115),
              cardColor: const Color(0xFF1B1F29),
              appBarTheme: const AppBarTheme(
                backgroundColor: Colors.transparent,
                foregroundColor: Colors.white,
                elevation: 0,
                centerTitle: true,
                titleTextStyle: TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 20,
                  color: Colors.white,
                ),
                iconTheme: IconThemeData(color: Colors.white70),
              ),
              cardTheme: CardThemeData(
                color: const Color(0xFF1B1F29),
                elevation: 2,
                shadowColor: Colors.black54,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              elevatedButtonTheme: ElevatedButtonThemeData(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.indigo,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 20),
                  textStyle: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
              outlinedButtonTheme: OutlinedButtonThemeData(
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.indigo,
                  side: const BorderSide(color: Colors.indigo),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 20),
                ),
              ),
              inputDecorationTheme: InputDecorationTheme(
                filled: true,
                fillColor: const Color(0xFF1B1F29),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(color: Color(0xFF2E3340)),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                ),
                labelStyle: const TextStyle(color: Color(0xFF64748B)),
                prefixIconColor: Color(0xFF64748B),
                hintStyle: const TextStyle(color: Color(0xFFCBD5E1)),
              ),
              bottomNavigationBarTheme: const BottomNavigationBarThemeData(
                backgroundColor: Color(0xFF1B1F29),
                selectedItemColor: Colors.indigo,
                unselectedItemColor: Color(0xFF94A3B8),
                showUnselectedLabels: true,
                type: BottomNavigationBarType.fixed,
              ),
              snackBarTheme: SnackBarThemeData(
                backgroundColor: Colors.grey[800],
                contentTextStyle: const TextStyle(color: Colors.white),
                behavior: SnackBarBehavior.floating,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              floatingActionButtonTheme: const FloatingActionButtonThemeData(
                backgroundColor: Colors.indigo,
                foregroundColor: Colors.white,
              ),
            ),
            // Professional guest-first flow:
            // let users browse first, then authenticate when needed.
            home: const MainScreen(),
            routes: {
              '/login': (_) => const LoginScreen(),
              '/register': (_) => const RegisterScreen(),
              '/profile': (_) => const ProfileScreen(),
              '/main': (_) => const MainScreen(),
              '/contact': (_) => const ContactScreen(),
              '/suppliers': (_) => const SuppliersScreen(),
              '/rfq': (_) => const RfqScreen(),
              '/buyer-dashboard': (_) => const BuyerDashboardScreen(),
              '/supplier-dashboard': (_) => const SupplierDashboardScreen(),
              '/messages': (_) => const MessagesScreen(),
              '/orders': (_) => const OrderTrackingScreen(),
              '/wishlist': (_) => const WishlistScreen(),
              '/recently-viewed': (_) => const RecentlyViewedScreen(),
              '/compare': (_) => const CompareScreen(),
            },
          );
        },
      ),
    );
  }
}
