import 'package:flutter_test/flutter_test.dart';
import 'package:customer_app/features/dashboard/data/models.dart';

Shop _makeShop({
  String id = 's1',
  String name = 'Shop A',
  String address = '123 Main St',
  List<String> categories = const ['Groceries'],
}) {
  return Shop(
    id: id,
    name: name,
    address: address,
    imageUrl: '',
    rating: 4.5,
    categories: categories,
  );
}

List<Shop> _filterShops(List<Shop> shops, String query, String? category) {
  return shops.where((shop) {
    final matchesSearch = query.isEmpty ||
        shop.name.toLowerCase().contains(query.toLowerCase()) ||
        shop.address.toLowerCase().contains(query.toLowerCase());
    final matchesCategory = category == null || shop.categories.contains(category);
    return matchesSearch && matchesCategory;
  }).toList();
}

void main() {
  group('Shop search filter', () {
    final shops = [
      _makeShop(id: 's1', name: 'Fresh Mart', address: '10 Elm St', categories: ['Groceries', 'Produce']),
      _makeShop(id: 's2', name: 'Tech Hub', address: '20 Oak Ave', categories: ['Electronics']),
      _makeShop(id: 's3', name: 'Bake House', address: '30 Pine Rd', categories: ['Bakery', 'Groceries']),
    ];

    test('empty query and no category returns all shops', () {
      expect(_filterShops(shops, '', null).length, 3);
    });

    test('name query filters correctly', () {
      final result = _filterShops(shops, 'mart', null);
      expect(result.length, 1);
      expect(result.first.name, 'Fresh Mart');
    });

    test('address query filters correctly', () {
      final result = _filterShops(shops, 'Oak', null);
      expect(result.length, 1);
      expect(result.first.id, 's2');
    });

    test('category filter returns only matching shops', () {
      final result = _filterShops(shops, '', 'Groceries');
      expect(result.length, 2);
      expect(result.map((s) => s.id).toList(), containsAll(['s1', 's3']));
    });

    test('combined query + category both must match', () {
      final result = _filterShops(shops, 'bake', 'Groceries');
      expect(result.length, 1);
      expect(result.first.name, 'Bake House');
    });

    test('combined filter that matches no shop returns empty', () {
      final result = _filterShops(shops, 'tech', 'Groceries');
      expect(result, isEmpty);
    });

    test('case insensitive name search', () {
      expect(_filterShops(shops, 'FRESH', null).length, 1);
    });
  });
}
