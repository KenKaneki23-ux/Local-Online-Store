import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:seller_app/features/products/data/product_model.dart';
import 'package:seller_app/features/products/data/product_repository.dart';
import 'package:seller_app/features/auth/presentation/providers/user_provider.dart';

final productListProvider = AsyncNotifierProvider<ProductListNotifier, List<Product>>(ProductListNotifier.new);

class ProductListNotifier extends AsyncNotifier<List<Product>> {
  @override
  Future<List<Product>> build() async {
    final userProfile = await ref.watch(userProfileProvider.future);
    final shopId = (userProfile['shopId'] ?? userProfile['sellerId']).toString();
    return await ref.read(productRepositoryProvider).getMyProducts(shopId);
  }

  Future<void> refresh() async {
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(() async {
      final userProfile = await ref.read(userProfileProvider.future);
      final shopId = (userProfile['shopId'] ?? userProfile['sellerId']).toString();
      return await ref.read(productRepositoryProvider).getMyProducts(shopId);
    });
  }

  Future<void> addProduct(Product product) async {
    await ref.read(productRepositoryProvider).addProduct(product);
    await refresh();
  }

  Future<void> updateProduct(Product product) async {
    await ref.read(productRepositoryProvider).updateProduct(product);
    await refresh();
  }

  Future<void> toggleAvailability(Product product) async {
    final updatedProduct = product.copyWith(isAvailable: !product.isAvailable);
    await updateProduct(updatedProduct);
  }

  Future<void> deleteProduct(String id) async {
    await ref.read(productRepositoryProvider).deleteProduct(id);
    await refresh();
  }
}
