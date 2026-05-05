import 'dart:convert';
import 'package:http/http.dart' as http;

void main() async {
  try {
    final response = await http.post(
      Uri.parse('http://172.29.90.127:3000/api/auth/signup'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'email': 'dart_test@seller.com',
        'password': 'password123',
        'role': 'SELLER',
        'shopName': 'Dart Shop',
        'phone': '1231231234',
        'address': 'Dart Address',
      }),
    );
    
    print('Status: ${response.statusCode}');
    print('Body: ${response.body}');
  } catch (e) {
    print('Error: $e');
  }
}
