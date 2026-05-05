import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:customer_app/features/cart/presentation/providers/cart_provider.dart';
import 'package:customer_app/features/dashboard/data/models.dart';

Product _makeProduct({String id = 'p1', String name = 'Apple', double price = 1.5}) {
  return Product(id: id, shopId: 's1', name: name, description: 'desc', price: price, imageUrl: '', category: 'Fruit');
}

void main() {
  group('CartNotifier', () {
    late ProviderContainer container;

    setUp(() {
      container = ProviderContainer();
    });

    tearDown(() {
      container.dispose();
    });

    test('starts empty', () {
      expect(container.read(cartProvider), isEmpty);
    });

    test('addProduct adds item', () {
      container.read(cartProvider.notifier).addProduct(_makeProduct());
      final cart = container.read(cartProvider);
      expect(cart.length, 1);
      expect(cart.first.product.name, 'Apple');
      expect(cart.first.quantity, 1);
    });

    test('addProduct same product increments quantity', () {
      final notifier = container.read(cartProvider.notifier);
      notifier.addProduct(_makeProduct());
      notifier.addProduct(_makeProduct());
      final cart = container.read(cartProvider);
      expect(cart.length, 1);
      expect(cart.first.quantity, 2);
    });

    test('addProduct different products creates separate entries', () {
      final notifier = container.read(cartProvider.notifier);
      notifier.addProduct(_makeProduct(id: 'p1'));
      notifier.addProduct(_makeProduct(id: 'p2', name: 'Banana'));
      expect(container.read(cartProvider).length, 2);
    });

    test('updateQuantity sets quantity', () {
      final notifier = container.read(cartProvider.notifier);
      notifier.addProduct(_makeProduct());
      notifier.updateQuantity('p1', 5);
      expect(container.read(cartProvider).first.quantity, 5);
    });

    test('updateQuantity below 1 is rejected — quantity stays at 1', () {
      final notifier = container.read(cartProvider.notifier);
      notifier.addProduct(_makeProduct());
      notifier.updateQuantity('p1', 0);  // should be ignored
      expect(container.read(cartProvider).first.quantity, 1);
    });

    test('updateQuantity with negative value is rejected', () {
      final notifier = container.read(cartProvider.notifier);
      notifier.addProduct(_makeProduct());
      notifier.updateQuantity('p1', -3);
      expect(container.read(cartProvider).first.quantity, 1);
    });

    test('removeProduct removes the correct item', () {
      final notifier = container.read(cartProvider.notifier);
      notifier.addProduct(_makeProduct(id: 'p1'));
      notifier.addProduct(_makeProduct(id: 'p2', name: 'Banana'));
      notifier.removeProduct('p1');
      final cart = container.read(cartProvider);
      expect(cart.length, 1);
      expect(cart.first.product.id, 'p2');
    });

    test('clear empties the cart', () {
      final notifier = container.read(cartProvider.notifier);
      notifier.addProduct(_makeProduct());
      notifier.addProduct(_makeProduct(id: 'p2', name: 'Banana'));
      notifier.clear();
      expect(container.read(cartProvider), isEmpty);
    });

    test('totalAmount sums correctly', () {
      final notifier = container.read(cartProvider.notifier);
      notifier.addProduct(_makeProduct(id: 'p1', price: 2.0));
      notifier.addProduct(_makeProduct(id: 'p2', price: 3.0));
      notifier.updateQuantity('p1', 3); // 3 x 2.0 = 6.0
      expect(notifier.totalAmount, 9.0); // 6.0 + 3.0
    });
  });
}
