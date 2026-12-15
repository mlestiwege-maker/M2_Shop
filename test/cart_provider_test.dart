import 'package:flutter_test/flutter_test.dart';
import 'package:m2/models/product.dart';
import 'package:m2/providers/cart_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _book = Product(id: 'p1', name: 'Book', price: 20, category: 'Books', stock: 10);
const _pen = Product(id: 'p2', name: 'Pen', price: 5, category: 'Books', stock: 10);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('add, quantity, totals and removal', () {
    final cart = CartProvider();
    cart.addItem(_book);
    cart.addItem(_book);
    cart.addItem(_pen);

    expect(cart.lineCount, 2);
    expect(cart.itemCount, 3);
    expect(cart.totalPrice, 45);
    expect(cart.quantityOf('p1'), 2);

    cart.removeSingleItem('p1');
    expect(cart.quantityOf('p1'), 1);

    cart.setQuantity('p1', 0);
    expect(cart.quantityOf('p1'), 0);
    expect(cart.lineCount, 1);

    cart.clearCart();
    expect(cart.itemCount, 0);
    expect(cart.totalPrice, 0);
  });

  test('variant selections are distinct cart lines', () async {
    SharedPreferences.setMockInitialValues({});
    final cart = CartProvider();
    cart.addItem(_book, variant: const {'Size': '41'});
    cart.addItem(_book, variant: const {'Size': '42'});
    cart.addItem(_book, variant: const {'Size': '41'});

    expect(cart.lineCount, 2);
    expect(cart.quantityOf('p1', variant: const {'Size': '41'}), 2);
    expect(cart.quantityOf('p1', variant: const {'Size': '42'}), 1);
    expect(cart.quantityOf('p1'), 0);

    await Future<void>.delayed(Duration.zero);
    final restored = CartProvider();
    await restored.loadCart();
    expect(restored.lineCount, 2);
    expect(restored.quantityOf('p1', variant: const {'Size': '41'}), 2);
  });

  test('cart persists across provider instances', () async {
    final cart = CartProvider();
    cart.addItem(_book, quantity: 2);
    // _persist is fire-and-forget microtask-bound; let it land.
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);

    final restored = CartProvider();
    await restored.loadCart();
    expect(restored.quantityOf('p1'), 2);
    expect(restored.totalPrice, 40);
  });
}
