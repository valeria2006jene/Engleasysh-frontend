import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class ProfileStorage {
  ProfileStorage._();

  static const FlutterSecureStorage _storage = FlutterSecureStorage();
  static const String _lastEmailKey = 'engleasysh_user_email';

  static String _profileKey(String email) =>
      'engleasysh_profile_${email.trim().toLowerCase()}';

  static Future<void> saveCurrentEmail(String email) =>
      _storage.write(key: _lastEmailKey, value: email.trim());

  static Future<String?> getCurrentEmail() => _storage.read(key: _lastEmailKey);

  static Future<void> saveProfile({
    required String email,
    required String name,
    required String status,
    required String phone,
    required String avatar,
  }) async {
    final normalizedEmail = email.trim();
    if (normalizedEmail.isEmpty) return;

    final data = jsonEncode({
      'email': normalizedEmail,
      'name': name,
      'status': status,
      'phone': phone,
      'avatar': avatar,
    });

    await _storage.write(key: _profileKey(normalizedEmail), value: data);
  }

  static Future<Map<String, dynamic>?> loadProfile(String email) async {
    final normalizedEmail = email.trim();
    if (normalizedEmail.isEmpty) return null;

    final raw = await _storage.read(key: _profileKey(normalizedEmail));
    if (raw == null || raw.isEmpty) return null;

    final decoded = jsonDecode(raw) as Map<String, dynamic>;
    return {
      'email': (decoded['email'] ?? normalizedEmail).toString(),
      'name': (decoded['name'] ?? '').toString(),
      'status': (decoded['status'] ?? '').toString(),
      'phone': (decoded['phone'] ?? '').toString(),
      'avatar': (decoded['avatar'] ?? '').toString(),
    };
  }
}