import 'dart:convert';
import 'package:http/http.dart' as http;
import '../core/app_config.dart';
import '../models/vocab_word.dart';

class VocabApi {
  Future<List<VocabWord>> getWords() async {
    final res = await http
        .get(Uri.parse('${AppConfig.baseUrl}/api/v1/words'))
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
          Uri.parse('${AppConfig.baseUrl}/api/v1/words'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({'words': words}),
        )
        .timeout(const Duration(seconds: 30));
    if (res.statusCode != 200) {
      throw Exception('Сервер повернув ${res.statusCode}: ${utf8.decode(res.bodyBytes)}');
    }
  }
}