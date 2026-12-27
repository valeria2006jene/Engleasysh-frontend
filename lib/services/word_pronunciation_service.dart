import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_tts/flutter_tts.dart';
import '../main.dart' show globalSelectedVoice;

class WordPronunciationService {
  final FlutterTts _tts = FlutterTts();
  bool _initialized = false;
  String? _appliedVoiceLabel;

  Future<void> _initialize() async {
    if (_initialized) return;
    if (!kIsWeb) {
      await _tts.awaitSpeakCompletion(true);
    }
    await _tts.setSpeechRate(0.42);
    await _tts.setVolume(1.0);
    _initialized = true;
  }

  Future<void> _applyVoiceSetting(String voiceLabel) async {
    if (_appliedVoiceLabel == voiceLabel) return;

    final isMale = voiceLabel.contains('Чоловічий');
    final locale = voiceLabel.contains('Британський')
        ? 'en-GB'
        : voiceLabel.contains('Австралійський')
            ? 'en-AU'
            : 'en-US';

    try {
      await _tts.setLanguage(locale);
    } catch (_) {
      await _tts.setLanguage('en-US');
    }

    try {
      await _tts.setPitch(isMale ? 0.85 : 1.05);
    } catch (_) {}

    if (!kIsWeb) {
      try {
        final rawVoices = await _tts.getVoices;
        if (rawVoices is List) {
          final voices = rawVoices
              .whereType()
              .map((v) => v.map((k, val) => MapEntry(k.toString(), val.toString())))
              .where((v) => (v['locale'] ?? '').toLowerCase().startsWith(locale.toLowerCase()))
              .toList();

          final hints = isMale
              ? ['male', 'daniel', 'arthur', 'guy', 'ryan', 'aaron', 'gordon']
              : ['female', 'samantha', 'victoria', 'kate', 'serena', 'karen', 'zira'];

          Map<String, String>? matched;
          for (final v in voices) {
            final name = (v['name'] ?? '').toLowerCase();
            if (hints.any((h) => name.contains(h))) {
              matched = v;
              break;
            }
          }

          if (matched != null && matched['name'] != null && matched['locale'] != null) {
            await _tts.setVoice({
              'name': matched['name']!,
              'locale': matched['locale']!,
            });
          }
        }
      } catch (_) {}
    }

    _appliedVoiceLabel = voiceLabel;
  }

  Future<void> speak(String word, {String? voiceLabel}) async {
    final text = word.trim();
    if (text.isEmpty) return;

    await _initialize();
    await _applyVoiceSetting(voiceLabel ?? globalSelectedVoice);
    await _tts.speak(text);
  }

  Future<void> stop() async {
    try {
      await _tts.stop();
    } catch (_) {}
  }

  Future<void> dispose() async {
    try {
      await _tts.stop();
    } catch (_) {}
  }
}