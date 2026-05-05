import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:seller_app/core/api_client.dart';
import 'package:seller_app/features/products/data/product_model.dart';

final productRepositoryProvider = Provider((ref) => ProductRepository(ref.read(apiClientProvider)));

class ProductRepository {
  final ApiClient _apiClient;

  ProductRepository(this._apiClient);

  Future<List<Product>> getMyProducts(String sellerId) async {
    final response = await _apiClient.get('/products/shop/$sellerId');
    
    if (response.statusCode != 200) {
      throw Exception('Failed to fetch products');
    }

    final List<dynamic> data = jsonDecode(response.body);
    return data.map((json) => Product.fromJson(json)).toList();
  }

  Future<void> addProduct(Product product) async {
    final response = await _apiClient.post('/products', product.toJson());

    if (response.statusCode != 201) {
      final data = jsonDecode(response.body);
      throw Exception(data['error'] ?? 'Failed to add product');
    }
  }

  Future<void> updateProduct(Product product) async {
    final response = await _apiClient.put('/products/${product.id}', product.toJson());

    if (response.statusCode != 200) {
      final data = jsonDecode(response.body);
      throw Exception(data['error'] ?? 'Failed to update product');
    }
  }

  Future<void> deleteProduct(String id) async {
    final response = await _apiClient.delete('/products/$id');

    if (response.statusCode != 200) {
      final data = jsonDecode(response.body);
      throw Exception(data['error'] ?? 'Failed to delete product');
    }
  }
}
