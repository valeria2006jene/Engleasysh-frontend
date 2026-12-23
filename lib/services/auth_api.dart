import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import '../core/app_config.dart';

class AuthApi {
  AuthApi._();
  static const FlutterSecureStorage _storage = FlutterSecureStorage();
  static const String _tokenKey = 'engleasysh_auth_token';

  static Future<String?> getToken() => _storage.read(key: _tokenKey);

  static Future<void> saveToken(String token) =>
      _storage.write(key: _tokenKey, value: token);

  static Future<void> clearToken() => _storage.delete(key: _tokenKey);

  static Future<String> register({
    required String email,
    required String password,
    String? nickname,
  }) => _authenticate('/register', {
        'email': email.trim(),
        'password': password,
        if (nickname != null && nickname.trim().isNotEmpty)
          'nickname': nickname.trim(),
      });

  static Future<String> login({
    required String email,
    required String password,
  }) => _authenticate('/login', {
        'email': email.trim(),
        'password': password,
      });

  static Future<String> _authenticate(
      String endpoint, Map<String, dynamic> body) async {
    final uri = Uri.parse('${AppConfig.baseUrl}/api/v1/auth$endpoint');
    final response = await http
        .post(uri,
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode(body))
        .timeout(const Duration(seconds: 25));

    final Map<String, dynamic> data = response.body.isNotEmpty
        ? jsonDecode(response.body) as Map<String, dynamic>
        : <String, dynamic>{};
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception(data['detail']?.toString() ??
          'Помилка авторизації (${response.statusCode})');
    }
    final token = data['token']?.toString();
    if (token == null || token.isEmpty) {
      throw Exception('Сервер не повернув токен авторизації');
    }
    await saveToken(token);
    return token;
  }
}
