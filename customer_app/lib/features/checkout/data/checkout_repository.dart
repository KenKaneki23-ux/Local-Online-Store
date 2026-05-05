import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/api_client.dart';

final checkoutRepositoryProvider = Provider((ref) => CheckoutRepository(ref.read(apiClientProvider)));

class CheckoutRepository {
  final ApiClient _apiClient;

  CheckoutRepository(this._apiClient);

  Future<String> placeOrder({
    required List<Map<String, dynamic>> items,
    required double totalAmount,
    required String deliveryAddress,
  }) async {
    final response = await _apiClient.post('/orders', {
      'items': items,
      'totalAmount': totalAmount,
      'deliveryAddress': deliveryAddress,
    });

    if (response.statusCode >= 300) {
      try {
        final data = jsonDecode(response.body);
        throw Exception(data['error'] ?? data['details'] ?? 'Failed to place order (${response.statusCode})');
      } catch (_) {
        throw Exception('Failed to place order: ${response.statusCode}');
      }
    }

    final data = jsonDecode(response.body);
    return data['order']['orderId'];
  }
}
