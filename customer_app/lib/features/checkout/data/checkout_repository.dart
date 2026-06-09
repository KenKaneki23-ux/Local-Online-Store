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
    String? deliveryCoordinates, // "lat,lng" from device GPS, optional
  }) async {
    final body = <String, dynamic>{
      'items': items,
      'totalAmount': totalAmount,
      'deliveryAddress': deliveryAddress,
    };

    // Include GPS coordinates if available so the backend can store them
    // directly in orders.delivery_location (avoids Nominatim geocoding)
    if (deliveryCoordinates != null) {
      body['deliveryCoordinates'] = deliveryCoordinates;
    }

    final response = await _apiClient.post('/orders', body);

    if (response.statusCode >= 300) {
      try {
        final data = jsonDecode(response.body);
        throw Exception(data['error'] ?? data['details'] ?? 'Failed to place order (${response.statusCode})');
      } catch (_) {
        throw Exception('Failed to place order: ${response.statusCode}');
      }
    }

    final data = jsonDecode(response.body);
    return data['order']['id'] ?? data['order']['orderId'];
  }
}
