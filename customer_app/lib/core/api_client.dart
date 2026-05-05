import 'dart:convert';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class ApiClient {
  final String baseUrl = dotenv.get('API_BASE_URL');
  final _storage = const FlutterSecureStorage();
  String? _token;

  Future<void> init() async {
    _token = await _storage.read(key: 'auth_token');
  }

  Future<void> setToken(String token) async {
    _token = token;
    await _storage.write(key: 'auth_token', value: token);
  }

  Future<void> clearToken() async {
    _token = null;
    await _storage.delete(key: 'auth_token');
  }

  Future<bool> get isAuthenticated async {
    if (_token != null) return true;
    _token = await _storage.read(key: 'auth_token');
    return _token != null;
  }

  final String _anonKey = dotenv.get('SUPABASE_ANON_KEY');

  Future<Map<String, String>> _getHeaders() async {
    if (_token == null) {
      _token = await _storage.read(key: 'auth_token');
    }

    final headers = {
      'Content-Type': 'application/json',
      'apikey': _anonKey,
      'bypass-tunnel-reminder': 'true',
    };

    if (_token != null) {
      headers['Authorization'] = 'Bearer $_token';
      print('[API_CLIENT] Sending request with User Token and ApiKey');
    } else {
      print('[API_CLIENT] Sending request with ApiKey only (No User Token)');
    }

    return headers;
  }

  Future<http.Response> get(String endpoint) async {
    final headers = await _getHeaders();
    final response = await http.get(
      Uri.parse('$baseUrl$endpoint'),
      headers: headers,
    );
    return response;
  }

  Future<http.Response> post(String endpoint, Map<String, dynamic> body) async {
    final headers = await _getHeaders();
    final response = await http.post(
      Uri.parse('$baseUrl$endpoint'),
      headers: headers,
      body: jsonEncode(body),
    );
    return response;
  }

  Future<http.Response> put(String endpoint, Map<String, dynamic> body) async {
    final headers = await _getHeaders();
    final response = await http.put(
      Uri.parse('$baseUrl$endpoint'),
      headers: headers,
      body: jsonEncode(body),
    );
    return response;
  }

  Future<http.Response> delete(String endpoint) async {
    final headers = await _getHeaders();
    final response = await http.delete(
      Uri.parse('$baseUrl$endpoint'),
      headers: headers,
    );
    return response;
  }
}

final apiClientProvider = Provider<ApiClient>((ref) => ApiClient());
