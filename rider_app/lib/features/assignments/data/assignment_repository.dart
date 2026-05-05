import 'dart:convert';
import 'package:rider_app/core/api_client.dart';

class AssignmentRepository {
  final ApiClient _apiClient;

  AssignmentRepository(this._apiClient);

  Future<List<dynamic>> getAssignments() async {
    final response = await _apiClient.get('/orders');
    if (response.statusCode != 200) {
      throw Exception('Failed to fetch assignments');
    }
    return jsonDecode(response.body);
  }

  Future<void> updateStatus(String orderId, String status) async {
    final response = await _apiClient.put(
      '/orders/$orderId/status',
      {'status': status},
    );
    if (response.statusCode != 200) {
      final data = jsonDecode(response.body);
      throw Exception(data['error'] ?? 'Failed to update status');
    }
  }
}
