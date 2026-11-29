class VocabWord {
  final String id;
  final String wordEn;
  final String translationUa;

  VocabWord({
    required this.id,
    required this.wordEn,
    required this.translationUa,
  });

  factory VocabWord.fromJson(Map<String, dynamic> json) => VocabWord(
        id: json['id'] ?? '',
        wordEn: json['word_en'] ?? '',
        translationUa: json['translation_ua'] ?? '',
      );
}