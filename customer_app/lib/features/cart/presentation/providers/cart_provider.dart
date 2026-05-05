import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../../../dashboard/data/models.dart';

class CartItem {
  final Product product;
  int quantity;

  CartItem({required this.product, this.quantity = 1});
  
  double get totalPrice => product.price * quantity;

  Map<String, dynamic> toJson() {
    return {
      'product': product.toJson(),
      'quantity': quantity,
    };
  }

  factory CartItem.fromJson(Map<String, dynamic> json) {
    return CartItem(
      product: Product.fromJson(json['product']),
      quantity: json['quantity'] ?? 1,
    );
  }
}

final cartProvider = NotifierProvider<CartNotifier, List<CartItem>>(CartNotifier.new);

class CartNotifier extends Notifier<List<CartItem>> {
  final _storage = const FlutterSecureStorage();
  static const _cartKey = 'saved_cart';

  @override
  List<CartItem> build() {
    _loadCart();
    return [];
  }

  Future<void> _loadCart() async {
    try {
      final cartString = await _storage.read(key: _cartKey);
      if (cartString != null && cartString.isNotEmpty) {
        final List<dynamic> decoded = jsonDecode(cartString);
        state = decoded.map((item) => CartItem.fromJson(item)).toList();
      }
    } catch (e) {
      // Ignored
    }
  }

  Future<void> _saveCart() async {
    try {
      final encoded = jsonEncode(state.map((item) => item.toJson()).toList());
      await _storage.write(key: _cartKey, value: encoded);
    } catch (e) {
      // Ignored
    }
  }

  void addProduct(Product product) {
    final index = state.indexWhere((item) => item.product.id == product.id);
    if (index != -1) {
      state[index].quantity++;
      state = [...state];
    } else {
      state = [...state, CartItem(product: product)];
    }
    _saveCart();
  }

  void removeProduct(String productId) {
    state = state.where((item) => item.product.id != productId).toList();
    _saveCart();
  }

  void updateQuantity(String productId, int quantity) {
    if (quantity < 1) return; // Enforce minimum 1
    
    final index = state.indexWhere((item) => item.product.id == productId);
    if (index != -1) {
      state[index].quantity = quantity;
      state = [...state];
      _saveCart();
    }
  }

  double get totalAmount {
    return state.fold(0, (total, item) => total + item.totalPrice);
  }

  void clear() {
    state = [];
    _saveCart();
  }
}
