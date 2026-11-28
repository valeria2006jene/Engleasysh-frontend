import 'dart:convert';
import 'dart:io' show Platform;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:http/http.dart' as http;

class VocabWord {
  final String id;
  final String wordEn;
  final String translationUa;
  VocabWord({required this.id, required this.wordEn, required this.translationUa});

  factory VocabWord.fromJson(Map<String, dynamic> json) => VocabWord(
        id: json['id'] ?? '',
        wordEn: json['word_en'] ?? '',
        translationUa: json['translation_ua'] ?? '',
      );
}

class VocabApi {
  static String get baseUrl {
    if (kIsWeb) return 'http://localhost:8000';
    if (Platform.isAndroid) return 'http://10.0.2.2:8000'; // реальний телефон: IP комп'ютера
    return 'http://localhost:8000';
  }

  Future<List<VocabWord>> getWords() async {
    final res = await http
        .get(Uri.parse('$baseUrl/api/words'))
        .timeout(const Duration(seconds: 15));
    if (res.statusCode != 200) {
      throw Exception('Сервер повернув ${res.statusCode}: ${utf8.decode(res.bodyBytes)}');
    }
    final List data = jsonDecode(utf8.decode(res.bodyBytes));
    return data.map((e) => VocabWord.fromJson(e)).toList();
  }

  Future<void> addWords(List<String> words) async {
    final res = await http
        .post(
          Uri.parse('$baseUrl/api/words'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({'words': words}),
        )
        .timeout(const Duration(seconds: 30));
    if (res.statusCode != 200) {
      throw Exception('Сервер повернув ${res.statusCode}: ${utf8.decode(res.bodyBytes)}');
    }
  }
}
