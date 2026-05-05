import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/api_client.dart';

final authRepositoryProvider = Provider((ref) => AuthRepository(ref.read(apiClientProvider)));

class AuthRepository {
  final ApiClient _apiClient;

  AuthRepository(this._apiClient);

  Future<bool> isLoggedIn() async {
    // This will check if there's a token in secure storage
    return await _apiClient.isAuthenticated;
  }

  Future<void> signUp({
    required String email,
    required String password,
    required String name,
    required String phone,
  }) async {
    final response = await _apiClient.post('/auth/signup', {
      'email': email,
      'password': password,
      'role': 'CUSTOMER',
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
    if (data['token'] != null) {
      await _apiClient.setToken(data['token']);
    }
  }

  Future<void> logout() async {
    await _apiClient.clearToken();
  }
}
