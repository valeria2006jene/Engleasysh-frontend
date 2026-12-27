import 'dart:async';
import 'package:flutter/material.dart';
import '../../services/word_pronunciation_service.dart';
import '../../services/vocab_api.dart';
import '../../core/widgets.dart';
import '../../models/vocab_word.dart';

class DictionaryScreen extends StatefulWidget {
  final String userName;
  final String avatarUrl;

  const DictionaryScreen({
    super.key,
    required this.userName,
    required this.avatarUrl,
  });

  @override
  State<DictionaryScreen> createState() => _DictionaryScreenState();
}

class _DictionaryScreenState extends State<DictionaryScreen> {
  final VocabApi _api = VocabApi();
  final WordPronunciationService _pronunciation = WordPronunciationService();
  String? _speakingWordId;
  final TextEditingController _searchController = TextEditingController();

  List<VocabWord> _allWords = [];
  List<VocabWord> _filteredWords = [];
  bool _isLoading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loadWords();
    _searchController.addListener(_filterWords);
  }

  Future<void> _loadWords() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final words = await _api.getWords();
      if (!mounted) return;
      setState(() {
        _allWords = words;
        _isLoading = false;
      });
      _filterWords();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = e.toString().replaceFirst('Exception: ', '');
        _isLoading = false;
      });
    }
  }

  void _filterWords() {
    final query = _searchController.text.trim().toLowerCase();
    setState(() {
      if (query.isEmpty) {
        _filteredWords = List.from(_allWords);
      } else {
        _filteredWords = _allWords
            .where((item) =>
                item.wordEn.toLowerCase().contains(query) ||
                item.translationUa.toLowerCase().contains(query))
            .toList();
      }
    });
  }

  Future<void> _speakWord(VocabWord word) async {
    setState(() => _speakingWordId = word.id);
    try {
      await _pronunciation.speak(word.wordEn);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Не вдалося озвучити слово: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _speakingWordId = null);
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    unawaited(_pronunciation.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      color: bgColor,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: 22,
            vertical: 18,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              HeaderRight(
                userName: widget.userName,
                avatarUrl: widget.avatarUrl,
              ),
              const SizedBox(height: 32),
              const Text(
                "Dictionary",
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  color: fontColor,
                ),
              ),
              const SizedBox(height: 18),
              Container(
                height: 52,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(28),
                ),
                child: TextField(
                  controller: _searchController,
                  decoration: InputDecoration(
                    border: InputBorder.none,
                    hintText: "Search word...",
                    hintStyle: const TextStyle(
                      color: Color(0xff8996A6),
                      fontSize: 15,
                    ),
                    prefixIcon: const Icon(
                      Icons.search,
                      color: Color(0xff8996A6),
                    ),
                    suffixIcon: _searchController.text.isNotEmpty
                        ? IconButton(
                            icon: const Icon(
                              Icons.close,
                              color: Color(0xff8996A6),
                              size: 20,
                            ),
                            onPressed: () {
                              _searchController.clear();
                            },
                          )
                        : null,
                    contentPadding: const EdgeInsets.symmetric(
                      vertical: 14,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 24),
              Expanded(
                child: _buildBody(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const Center(
        child: CircularProgressIndicator(color: fontColor),
      );
    }

    if (_errorMessage != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              "Не вдалося завантажити слова:\n$_errorMessage",
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: fontColor,
                fontSize: 14,
              ),
            ),
            const SizedBox(height: 14),
            ElevatedButton(
              onPressed: _loadWords,
              style: ElevatedButton.styleFrom(
                backgroundColor: fontColor,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                ),
              ),
              child: const Text("Повторити"),
            ),
          ],
        ),
      );
    }

    if (_filteredWords.isEmpty) {
      return Center(
        child: Text(
          _allWords.isEmpty
              ? "У словнику поки немає слів"
              : "Нічого не знайдено за вашим запитом",
          style: const TextStyle(
            color: Color(0xff8996A6),
            fontSize: 15,
          ),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _loadWords,
      color: fontColor,
      child: ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(
          parent: BouncingScrollPhysics(),
        ),
        itemCount: _filteredWords.length,
        itemBuilder: (context, index) {
          final word = _filteredWords[index];
          return Container(
            margin: const EdgeInsets.only(
              bottom: 16,
            ),
            padding: const EdgeInsets.symmetric(
              horizontal: 18,
              vertical: 24,
            ),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(22),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.04),
                  blurRadius: 15,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    word.wordEn,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w600,
                      color: fontColor,
                    ),
                  ),
                ),
                Expanded(
                  child: Text(
                    word.translationUa,
                    textAlign: TextAlign.right,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w400,
                      color: fontColor,
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                IconButton(
                  tooltip: 'Озвучити ${word.wordEn}',
                  onPressed: () => _speakWord(word),
                  icon: Icon(
                    _speakingWordId == word.id ? Icons.volume_up : Icons.volume_up_outlined,
                    size: 22,
                    color: fontColor,
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}