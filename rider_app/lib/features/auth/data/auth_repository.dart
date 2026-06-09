import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rider_app/core/api_client.dart';

final authRepositoryProvider = Provider((ref) => AuthRepository(ref.read(apiClientProvider)));

class AuthRepository {
  final ApiClient _apiClient;

  AuthRepository(this._apiClient);

  Future<bool> isLoggedIn() async {
    return await _apiClient.isAuthenticated;
  }

  Future<void> signUp({
    required String email,
    required String password,
    required String name,
    required String phone,
    required String role,
  }) async {
    final response = await _apiClient.post('/auth/signup', {
      'email': email,
      'password': password,
      'role': role,
      'name': name,
      'phone': phone,
    });

    if (response.statusCode != 201) {
      final data = jsonDecode(response.body);
      throw Exception(data['error'] ?? 'Failed to sign up');
    }

    final data = jsonDecode(response.body);
    if (data['token'] != null) {
      await _apiClient.setToken(data['token']);
    }
  }

  Future<void> signIn({
    required String email,
    required String password,
  }) async {
    final response = await _apiClient.post('/auth/login', {
      'email': email,
      'password': password,
    });

    if (response.statusCode != 200) {
      final data = jsonDecode(response.body);
      throw Exception(data['error'] ?? 'Invalid email or password');
    }

    final data = jsonDecode(response.body);
    
    // Check if the role is actually RIDER
    if (data['role']?.toString().toLowerCase() != 'rider') {
      throw Exception('This account is not registered as a Rider');
    }

    if (data['token'] != null) {
      await _apiClient.setToken(data['token']);
    }
  }

  Future<Map<String, dynamic>> getProfile() async {
    final response = await _apiClient.get('/auth/me');
    if (response.statusCode != 200) {
      throw Exception('Failed to fetch profile');
    }
    final data = jsonDecode(response.body);
    return data['profile'];
  }

  Future<void> updateStatus({bool? isOnline, String? currentLocation}) async {
    final body = <String, dynamic>{};
    if (isOnline != null) {
      body['isOnline'] = isOnline;
    }
    if (currentLocation != null) {
      body['currentLocation'] = currentLocation;
    }
    final response = await _apiClient.put('/auth/status', body);
    if (response.statusCode != 200) {
      final data = jsonDecode(response.body);
      throw Exception(data['error'] ?? 'Failed to update status');
    }
  }

  Future<void> logout() async {
    await _apiClient.clearToken();
  }
}
