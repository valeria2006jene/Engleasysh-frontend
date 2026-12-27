import 'package:flutter/foundation.dart' show kIsWeb;
import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import '../core/app_config.dart';
import 'auth_api.dart';

class SessionsApi {
  static String get _base => '${AppConfig.baseUrl}/api/v1/sessions';

  static Future<Map<String, dynamic>> createSession() async {
    final response = await http
        .post(Uri.parse(_base), headers: await _headers())
        .timeout(const Duration(seconds: 25));
    return _decodeResponse(response);
  }

  static Future<Map<String, dynamic>> uploadAudioChunk({
    required String sessionId,
    required String filePath,
  }) async {
    final token = await AuthApi.getToken();
    if (token == null || token.isEmpty) {
      throw Exception('Сесію авторизації втрачено. Увійдіть знову.');
    }

    final request = http.MultipartRequest(
      'POST',
      Uri.parse('$_base/$sessionId/audio'),
    );
    request.headers['Authorization'] = 'Bearer $token';

    if (kIsWeb) {
      final blobResponse = await http.get(Uri.parse(filePath));
      if (blobResponse.statusCode != 200) {
        throw Exception('Не вдалося прочитати аудіо з браузера.');
      }
      request.files.add(http.MultipartFile.fromBytes(
        'audio',
        blobResponse.bodyBytes,
        filename: 'audio_chunk.wav',
        contentType: MediaType('audio', 'wav'),
      ));
    } else {
      request.files.add(await http.MultipartFile.fromPath(
        'audio',
        filePath,
        filename: 'audio_chunk.wav',
        contentType: MediaType('audio', 'wav'),
      ));
    }

    try {
      final streamed =
          await request.send().timeout(const Duration(seconds: 90));
      final response = await http.Response.fromStream(streamed);
      return _decodeResponse(response);
    } on SocketException {
      throw Exception(
          'Немає з’єднання із сервером. Аудіофрагмент не надіслано.');
    }
  }

  static Future<String> getHint({
    required String sessionId,
    required int silenceSeconds,
  }) async {
    final uri = Uri.parse('$_base/$sessionId/hint')
        .replace(queryParameters: {'silence_seconds': '$silenceSeconds'});
    final response = await http
        .post(uri, headers: await _headers())
        .timeout(const Duration(seconds: 35));
    final data = _decodeResponse(response);
    return (data['hint'] ?? '').toString().trim();
  }

  static Future<Map<String, dynamic>> getSession(String sessionId) async {
    final response = await http
        .get(Uri.parse('$_base/$sessionId'), headers: await _headers())
        .timeout(const Duration(seconds: 25));
    return _decodeResponse(response);
  }

  static Future<Map<String, dynamic>> finishSession(String sessionId) async {
    final response = await http
        .post(Uri.parse('$_base/$sessionId/finish'), headers: await _headers())
        .timeout(const Duration(seconds: 120));
    return _decodeResponse(response);
  }

  static Future<Map<String, String>> _headers() async {
    final token = await AuthApi.getToken();
    if (token == null || token.isEmpty) {
      throw Exception('Потрібно увійти в обліковий запис.');
    }
    return {
      'Authorization': 'Bearer $token',
      'Content-Type': 'application/json',
    };
  }

  static Map<String, dynamic> _decodeResponse(http.Response response) {
    Map<String, dynamic> data = {};
    if (response.body.isNotEmpty) {
      try {
        data = jsonDecode(utf8.decode(response.bodyBytes))
            as Map<String, dynamic>;
      } catch (_) {
        throw Exception('Сервер повернув некоректну відповідь.');
      }
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception(data['detail']?.toString() ??
          'Помилка сервера (${response.statusCode})');
    }
    return data;
  }
}