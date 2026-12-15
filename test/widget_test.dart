import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:m2/models/product.dart';
import 'package:m2/providers/auth_provider.dart';
import 'package:m2/providers/cart_provider.dart';
import 'package:m2/providers/shopping_behavior_provider.dart';
import 'package:m2/screens/checkout_screen.dart';
import 'package:m2/screens/login_screen.dart';
import 'package:m2/screens/splash_screen.dart';
import 'package:m2/theme/app_theme.dart';
import 'package:m2/widgets/product_card.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
  });

  Widget wrap(Widget child, {List<dynamic>? extraProviders}) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => CartProvider()),
        ChangeNotifierProvider(create: (_) => AuthProvider()),
        ChangeNotifierProvider(create: (_) => ShoppingBehaviorProvider()),
        ...?extraProviders,
      ],
      child: MaterialApp(theme: AppTheme.dark(), home: child),
    );
  }

  testWidgets('splash shows M2 branding and tagline', (tester) async {
    await tester.pumpWidget(wrap(const SplashScreen()));
    await tester.pump();
    expect(find.text('M2'), findsWidgets);
    expect(find.text('Shop Smart. Live Better.'), findsOneWidget);

    // Let the splash boot timer fire so no Timer is left pending, then
    // unmount the tree to flush the navigation animation.
    await tester.pump(const Duration(milliseconds: 1600));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
  });

  testWidgets('login validates empty fields inline', (tester) async {
    await tester.pumpWidget(wrap(const LoginScreen()));
    await tester.pump();
    await tester.tap(find.text('Login'));
    await tester.pump();
    expect(find.text('Email is required'), findsOneWidget);
    expect(find.text('Password is required'), findsOneWidget);
  });

  testWidgets('product card shows price and Add increments the cart', (tester) async {
    final cart = CartProvider();
    const product = Product(
      id: 'p1',
      name: 'Wireless Headphones',
      price: 79.99,
      category: 'Electronics',
      imageUrl: '',
      stock: 10,
    );

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: cart),
          ChangeNotifierProvider(create: (_) => ShoppingBehaviorProvider()),
        ],
        child: MaterialApp(
          theme: AppTheme.dark(),
          home: Scaffold(
            body: SizedBox(
              width: 180,
              height: 280,
              child: ProductCard(product: product, onTap: () {}),
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Wireless Headphones'), findsOneWidget);
    expect(find.text('\$79.99'), findsOneWidget);

    await tester.tap(find.text('Add'));
    await tester.pump();
    expect(cart.itemCount, 1);
    expect(cart.totalPrice, 79.99);
  });

  testWidgets('checkout gates guests behind sign-in', (tester) async {
    await tester.pumpWidget(wrap(const CheckoutScreen()));
    await tester.pump();
    expect(find.text('Sign in to check out'), findsOneWidget);
  });
}
