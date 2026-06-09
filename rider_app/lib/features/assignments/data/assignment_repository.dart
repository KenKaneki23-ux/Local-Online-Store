import 'dart:convert';
import 'package:rider_app/core/api_client.dart';
import 'package:rider_app/features/assignments/models/assignment_model.dart';

/// Fetches delivery assignments from GET /api/orders and parses them
/// into typed [AssignmentModel] objects.
///
/// Requirements: 3.1, 3.2
class AssignmentRepository {
  final ApiClient _apiClient;

  AssignmentRepository(this._apiClient);

  Future<List<AssignmentModel>> getAssignments() async {
    final response = await _apiClient.get('/orders');
    if (response.statusCode != 200) {
      throw Exception('Failed to fetch assignments (${response.statusCode})');
    }
    final List<dynamic> raw = jsonDecode(response.body) as List<dynamic>;
    return raw
        .map((json) => AssignmentModel.fromJson(json as Map<String, dynamic>))
        .toList();
  }

  Future<void> updateStatus(String orderId, String status) async {
    final response = await _apiClient.put(
      '/orders/$orderId/status',
      {'status': status},
    );
    if (response.statusCode != 200) {
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      throw Exception(data['error'] ?? 'Failed to update status');
    }
  }
}
