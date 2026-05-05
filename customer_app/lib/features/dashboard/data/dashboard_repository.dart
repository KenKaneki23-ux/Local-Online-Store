import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'models.dart';
import '../../../core/api_client.dart';

final dashboardRepositoryProvider = Provider((ref) => DashboardRepository(ref.read(apiClientProvider)));

class DashboardRepository {
  final ApiClient _apiClient;

  DashboardRepository(this._apiClient);

  Future<List<Category>> getCategories() async {
    // Categories are still local for now as they are static
    return [
      Category(id: 'c1', name: 'Groceries', icon: '🛒'),
      Category(id: 'c2', name: 'Electronics', icon: '📱'),
      Category(id: 'c3', name: 'Clothing', icon: '👕'),
      Category(id: 'c4', name: 'Pharmacy', icon: '💊'),
    ];
  }

  Future<List<Shop>> getFeaturedShops() async {
    final response = await _apiClient.get('/shops');
    
    if (response.statusCode == 200) {
      final List<dynamic> data = jsonDecode(response.body);
      return data.map((json) => Shop.fromJson(json)).toList();
    } else {
      throw Exception('Failed to load shops');
    }
  }

  Future<List<Product>> getProductsForShop(String shopId) async {
    final response = await _apiClient.get('/products/shop/$shopId');
    
    if (response.statusCode == 200) {
      final List<dynamic> data = jsonDecode(response.body);
      return data.map((json) => Product.fromJson(json)).toList();
    } else {
      throw Exception('Failed to load products');
    }
  }
}
