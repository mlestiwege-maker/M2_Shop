import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/auth_provider.dart';
import '../providers/cart_provider.dart';
import '../providers/shopping_behavior_provider.dart';
import '../theme/app_theme.dart';
import 'cart_screen.dart';
import 'categories_screen.dart';
import 'compare_screen.dart';
import 'home_screen.dart';
import 'login_screen.dart';
import 'profile_screen.dart';
import 'wishlist_screen.dart';

/// App shell: Home · Categories · Wishlist · Cart · Profile.
class MainScreen extends StatefulWidget {
  const MainScreen({super.key});

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  int _currentIndex = 0;

  void _selectTab(int index) {
    final auth = context.read<AuthProvider>();
    if (index == 4 && !auth.isAuthenticated) {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const LoginScreen()),
      );
      return;
    }
    setState(() => _currentIndex = index);
  }

  Widget _badge(Widget child, int count) {
    if (count <= 0) return child;
    return Badge(
      label: Text('$count'),
      backgroundColor: AppColors.primary,
      textColor: Colors.white,
      offset: const Offset(6, -4),
      child: child,
    );
  }

  @override
  Widget build(BuildContext context) {
    final cart = context.watch<CartProvider>();
    final behavior = context.watch<ShoppingBehaviorProvider>();

    final screens = [
      HomeScreen(onOpenTab: _selectTab),
      const CategoriesScreen(),
      const WishlistScreen(),
      const CartScreen(),
      const ProfileScreen(),
    ];

    return Scaffold(
      body: Stack(
        children: [
          IndexedStack(index: _currentIndex, children: screens),
          if (behavior.compareIds.isNotEmpty && _currentIndex != 3)
            Positioned(
              left: 16,
              right: 16,
              bottom: 12,
              child: _CompareTray(count: behavior.compareIds.length),
            ),
        ],
      ),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _currentIndex,
        onTap: _selectTab,
        items: [
          const BottomNavigationBarItem(
            icon: Icon(Icons.home_rounded),
            label: 'Home',
          ),
          const BottomNavigationBarItem(
            icon: Icon(Icons.grid_view_rounded),
            label: 'Categories',
          ),
          BottomNavigationBarItem(
            icon: _badge(const Icon(Icons.favorite_border_rounded),
                behavior.wishlistIds.length),
            label: 'Wishlist',
          ),
          BottomNavigationBarItem(
            icon: _badge(const Icon(Icons.shopping_cart_outlined), cart.itemCount),
            label: 'Cart',
          ),
          const BottomNavigationBarItem(
            icon: Icon(Icons.person_outline_rounded),
            label: 'Profile',
          ),
        ],
      ),
    );
  }
}

class _CompareTray extends StatelessWidget {
  const _CompareTray({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        gradient: AppColors.gradientPrimary,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.4),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        children: [
          const Icon(Icons.balance_rounded, color: Colors.white, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              '$count item(s) in compare tray',
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const CompareScreen()),
            ),
            style: TextButton.styleFrom(foregroundColor: Colors.white),
            child: const Text('Compare', style: TextStyle(fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
  }
}
