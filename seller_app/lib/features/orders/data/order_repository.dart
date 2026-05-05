import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:seller_app/core/api_client.dart';
import 'package:seller_app/features/orders/data/order_model.dart';

final orderRepositoryProvider = Provider((ref) => OrderRepository(ref.read(apiClientProvider)));

class OrderRepository {
  final ApiClient _apiClient;

  OrderRepository(this._apiClient);

  Future<List<Order>> getSellerOrders() async {
    final response = await _apiClient.get('/orders');
    
    if (response.statusCode != 200) {
      throw Exception('Failed to fetch orders (${response.statusCode}): ${response.body}');
    }

    final List<dynamic> data = jsonDecode(response.body);
    return data.map((json) => Order.fromJson(json)).toList();
  }

  Future<void> processOrder(String orderId, String action) async {
    final response = await _apiClient.put('/orders/$orderId/accept-seller', {
      'action': action, // 'ACCEPT' or 'REJECT'
    });

    if (response.statusCode != 200) {
      final data = jsonDecode(response.body);
      throw Exception(data['error'] ?? 'Failed to process order');
    }
  }

  Future<void> markAsPrepared(String orderId) async {
    final response = await _apiClient.put('/orders/$orderId/prepared', {});

    if (response.statusCode != 200) {
      final data = jsonDecode(response.body);
      throw Exception(data['error'] ?? 'Failed to mark order as prepared');
    }
  }
}
