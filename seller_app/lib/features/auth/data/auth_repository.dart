import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:seller_app/core/api_client.dart';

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
    required String shopName,
    required String phone,
    required String address,
    required String category,
    String? coordinates,
  }) async {
    final response = await _apiClient.post('/auth/signup', {
      'email': email,
      'password': password,
      'role': 'SELLER',
      'shopName': shopName,
      'phone': phone,
      'address': address,
      'category': category,
      if (coordinates != null) 'coordinates': coordinates,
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
    
    // Check if the role is actually SELLER
    if (data['role']?.toString().toLowerCase() != 'seller') {
      throw Exception('This account is not registered as a Seller');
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

  Future<void> logout() async {
    await _apiClient.clearToken();
  }
}
