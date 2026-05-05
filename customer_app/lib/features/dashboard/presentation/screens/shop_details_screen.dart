import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/dashboard_repository.dart';
import '../../data/models.dart';
import '../../../cart/presentation/providers/cart_provider.dart';
import '../../../../core/utils/currency.dart';
import '../../../../core/widgets/app_async_widgets.dart';
import 'package:go_router/go_router.dart';

final productsProvider = FutureProvider.family<List<Product>, String>((ref, shopId) {
  final repo = ref.watch(dashboardRepositoryProvider);
  return repo.getProductsForShop(shopId);
});

class ShopSearchNotifier extends Notifier<String> {
  @override
  String build() => '';
  void updateQuery(String value) => state = value;
}

final shopSearchProvider = NotifierProvider<ShopSearchNotifier, String>(() {
  return ShopSearchNotifier();
});

class ShopDetailsScreen extends ConsumerWidget {
  final Shop shop;
  const ShopDetailsScreen({super.key, required this.shop});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final productsAsync = ref.watch(productsProvider(shop.id));
    final searchQuery = ref.watch(shopSearchProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(shop.name),
        actions: [
          IconButton(
            icon: const Icon(Icons.shopping_cart_outlined),
            onPressed: () => context.go('/cart'),
          )
        ],
      ),
      body: productsAsync.when(
        loading: () => const AppLoadingIndicator(label: 'Loading products...'),
        error: (err, _) => AppErrorWidget(
          message: 'Could not load products.',
          onRetry: () => ref.invalidate(productsProvider(shop.id)),
        ),
        data: (products) {
          final filteredProducts = products.where((p) {
            final query = searchQuery.toLowerCase();
            return p.name.toLowerCase().contains(query) ||
                p.description.toLowerCase().contains(query) ||
                p.category.toLowerCase().contains(query);
          }).toList();

          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(16.0),
                child: TextField(
                  onChanged: (val) => ref.read(shopSearchProvider.notifier).updateQuery(val),
                  decoration: InputDecoration(
                    hintText: 'Search products in ${shop.name}',
                    prefixIcon: const Icon(Icons.search),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ),
              Expanded(
                child: filteredProducts.isEmpty
                    ? AppEmptyWidget(
                        icon: Icons.search_off,
                        title: 'No products found',
                        subtitle: searchQuery.isNotEmpty ? 'Try a different search term.' : null,
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        itemCount: filteredProducts.length,
                        separatorBuilder: (_, __) => const Divider(),
                        itemBuilder: (context, index) {
                          final product = filteredProducts[index];
                          return ListTile(
                            leading: ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: Image.network(product.imageUrl, width: 50, height: 50, fit: BoxFit.cover),
                            ),
                            title: Text(product.name,
                                style: const TextStyle(fontWeight: FontWeight.bold)),
                            subtitle: Text(
                              product.description,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(formatCurrency(product.price),
                                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                                const SizedBox(width: 8),
                                IconButton(
                                  icon: const Icon(Icons.add_circle, color: Colors.green),
                                  onPressed: () {
                                    ref.read(cartProvider.notifier).addProduct(product);
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text('${product.name} added to cart'),
                                        duration: const Duration(seconds: 1),
                                      ),
                                    );
                                  },
                                )
                              ],
                            ),
                            onTap: () => context.push('/home/shop/product', extra: product),
                          );
                        },
                      ),
              ),
            ],
          );
        },
      ),
    );
  }
}
