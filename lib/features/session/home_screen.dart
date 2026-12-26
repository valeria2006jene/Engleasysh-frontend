import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import '../../core/widgets.dart';
import '../../models/audio_chunk.dart';
import '../../services/audio_recorder_service.dart';
import '../../services/sessions_api.dart';

class HomeScreen extends StatefulWidget {
  final String userName;
  final String avatarUrl;

  const HomeScreen({
    super.key,
    required this.userName,
    required this.avatarUrl,
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

enum ConversationState {
  speaking,
  thinking,
  listening,
}

class _ConversationMessage {
  final String text;
  final bool isUser;

  const _ConversationMessage({
    required this.text,
    required this.isUser,
  });
}

class _HomeScreenState extends State<HomeScreen>
    with SingleTickerProviderStateMixin {
  ConversationState _currentState = ConversationState.listening;

  final List<_ConversationMessage> _messages = [];
  final ScrollController _scrollController = ScrollController();

  late final AnimationController _pulseController;
  late final Animation<double> _pulseAnimation;
  late final AudioRecorderService _recorderService;

  bool _isConversationActive = false;
  bool _demoFinished = false;
  bool _isRunning = false;
  bool _isStarting = false;
  String? _sessionId;
  bool _isUploadingChunk = false;
  bool _isFinishing = false;
  bool _isPaused = false;
  final ValueNotifier<double> _voiceLevelNotifier = ValueNotifier<double>(0.0);
  final List<AudioChunk> _failedChunks = [];

  Timer? _silenceTimer;
  int _silenceSeconds = 0;
  bool _showSilenceHint = false;

  // ======================================================
  // ІНІЦІАЛІЗАЦІЯ
  // ======================================================

  @override
  void initState() {
    super.initState();

    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    );

    _pulseAnimation = Tween<double>(
      begin: 1.0,
      end: 1.13,
    ).animate(
      CurvedAnimation(
        parent: _pulseController,
        curve: Curves.easeInOut,
      ),
    );

    _recorderService = AudioRecorderService(
      onSpeechStateChanged: _onSpeechStateChanged,
      onAmplitudeChanged: (level) {
        if (!mounted || !_isConversationActive || _isPaused) return;
        if (level > 0.15 && _showSilenceHint) {
          _resetSilenceTimer();
        }
        if ((level - _voiceLevelNotifier.value).abs() > 0.03 || level == 0.0) {
          _voiceLevelNotifier.value = level;
        }
      },
      onChunkReady: _handleNewChunk,
      onError: _showErrorSnackBar,
    );
  }

  void _resetSilenceTimer() {
    _silenceSeconds = 0;
    if (_showSilenceHint && mounted) {
      setState(() => _showSilenceHint = false);
    }
  }

  void _startSilenceMonitor() {
    _silenceTimer?.cancel();
    _silenceSeconds = 0;
    _showSilenceHint = false;

    _silenceTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted ||
          !_isConversationActive ||
          !_isRunning ||
          _isPaused ||
          _isFinishing ||
          _demoFinished ||
          _currentState == ConversationState.speaking ||
          _currentState == ConversationState.thinking) {
        return;
      }

      _silenceSeconds++;

      if (_silenceSeconds == 15 && !_showSilenceHint) {
        setState(() => _showSilenceHint = true);
      } else if (_silenceSeconds >= 30) {
        _silenceTimer?.cancel();
        _togglePause();
      }
    });
  }

  void _stopSilenceMonitor() {
    _silenceTimer?.cancel();
    _silenceTimer = null;
    _silenceSeconds = 0;
    _showSilenceHint = false;
  }

  void _onSpeechStateChanged(bool isSpeaking) {
    if (!mounted || !_isConversationActive) return;

    if (isSpeaking) {
      _resetSilenceTimer();
    } else {
      _voiceLevelNotifier.value = 0.0;
    }

    setState(() {
      _currentState = isSpeaking
          ? ConversationState.speaking
          : ConversationState.listening;
    });

    if (isSpeaking) {
      _pulseController.repeat(reverse: true);
    } else {
      _pulseController.stop();
    }
  }

  Future<void> _handleNewChunk(AudioChunk chunk) async {
    final sessionId = _sessionId;
    if (sessionId == null) return;

    if (mounted) {
      _currentState = ConversationState.thinking;
      setState(() => _isUploadingChunk = true);
    }
    var uploadSucceeded = false;
    try {
      final result = await SessionsApi.uploadAudioChunk(
        sessionId: sessionId,
        filePath: chunk.filePath,
      );
      uploadSucceeded = true;
      _failedChunks.removeWhere((item) => item.filePath == chunk.filePath);
      final transcript = (result['transcript'] ?? '').toString().trim();
      final feedback = (result['feedback'] ?? '').toString().trim();
      if (transcript.isNotEmpty) _addMessage(transcript, true);
      if (feedback.isNotEmpty) _addMessage(feedback, false);
      final newWords = result['new_words'];
      if (newWords is List && newWords.isNotEmpty) {
        debugPrint('Додано нових слів до словника: ${newWords.length}');
      }
      if (result['end_session'] == true) {
        // Даємо recorder завершити поточну ротацію чанка перед stopSession.
        Future<void>.delayed(const Duration(milliseconds: 200), () {
          if (mounted && _isRunning) _endConversation();
        });
      }
    } catch (e) {
      if (!_failedChunks.any((item) => item.filePath == chunk.filePath)) {
        _failedChunks.add(chunk);
      }
      _showErrorSnackBar('Не вдалося надіслати аудіофрагмент. Спробую повторити перед завершенням сесії.');
      debugPrint('Chunk upload failed: $e');
    } finally {
      if (uploadSucceeded) {
        try {
          final file = File(chunk.filePath);
          if (await file.exists()) await file.delete();
        } catch (_) {
          // Тимчасовий файл не впливає на завершення голосової сесії.
        }
      }
      if (mounted) {
        setState(() => _isUploadingChunk = false);
        if (_isConversationActive &&
            _currentState == ConversationState.thinking) {
          _currentState = ConversationState.listening;
        }
      }
    }
  }

  void _showErrorSnackBar(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.redAccent,
      ),
    );
  }

  // ======================================================
  // ПОЧАТОК РОЗМОВИ
  // ======================================================

  Future<void> _startConversation() async {
    if (_isRunning || _isStarting) return;
    setState(() {
      _isStarting = true;
      _demoFinished = false;
    });
    try {
      final session = await SessionsApi.createSession();
      final serverSessionId = session['id']?.toString();
      if (serverSessionId == null || serverSessionId.isEmpty) {
        throw Exception('Сервер не повернув ID голосової сесії.');
      }

      final started = await _recorderService.startSession(
        sessionId: serverSessionId,
      );
      if (!started) {
        // Не залишаємо порожню активну сесію, якщо користувач не надав доступ до мікрофона.
        await SessionsApi.finishSession(serverSessionId);
        return;
      }
      if (!mounted) {
        await _recorderService.stopSession();
        await SessionsApi.finishSession(serverSessionId);
        return;
      }

      _voiceLevelNotifier.value = 0.0;
      setState(() {
        _sessionId = serverSessionId;
        _isConversationActive = true;
        _demoFinished = false;
        _isRunning = true;
        _isPaused = false;
        _currentState = ConversationState.listening;
        _messages.clear();
      });
      _startSilenceMonitor();
    } catch (e) {
      _showErrorSnackBar('Не вдалося розпочати сесію: $e');
    } finally {
      if (mounted) {
        setState(() => _isStarting = false);
      }
    }
  }

  Future<void> _togglePause() async {
    if (!_isRunning || _isFinishing) return;
    if (_isPaused) {
      await _recorderService.resumeSession();
      if (!mounted) return;
      _voiceLevelNotifier.value = 0.0;
      setState(() {
        _isPaused = false;
        _currentState = ConversationState.listening;
      });
      _startSilenceMonitor();
    } else {
      _stopSilenceMonitor();
      await _recorderService.pauseSession();
      _pulseController.stop();
      if (!mounted) return;
      _voiceLevelNotifier.value = 0.0;
      setState(() {
        _isPaused = true;
        _currentState = ConversationState.listening;
      });
    }
  }

  // ignore: unused_element
  void _addMessage(String text, bool isUser) {
    if (!mounted) return;

    setState(() {
      _messages.add(
        _ConversationMessage(
          text: text,
          isUser: isUser,
        ),
      );
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 280),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _endConversation() async {
    if (!_isRunning || _isFinishing) return;
    _stopSilenceMonitor();
    _isRunning = false;
    setState(() => _isFinishing = true);
    final sessionId = _sessionId;

    try {
      // stopSession чекає на відправлення останнього аудіофрагмента.
      await _recorderService.stopSession();
      _pulseController.stop();
      if (sessionId == null) throw Exception('Не знайдено ID сесії.');

      // Повторно надсилаємо чанки, які не вдалося передати під час запису.
      for (final failedChunk in List<AudioChunk>.from(_failedChunks)) {
        await _handleNewChunk(failedChunk);
      }
      if (_failedChunks.isNotEmpty) {
        throw Exception('Не вдалося передати ${_failedChunks.length} аудіофрагмент(и). Перевір інтернет і повтори завершення.');
      }

      final finished = await SessionsApi.finishSession(sessionId);
      final report = finished['report'];
      if (!mounted) return;

      _voiceLevelNotifier.value = 0.0;
      setState(() {
        _isConversationActive = true;
        _demoFinished = true;
        _isPaused = false;
        _currentState = ConversationState.listening;
        _sessionId = null;
        _failedChunks.clear();
      });
      if (report is Map<String, dynamic>) {
        await _showSessionReport(report);
      } else {
        _showErrorSnackBar(
          (finished['report_note'] ?? 'Сесію завершено, але звіт недоступний.')
              .toString(),
        );
      }
    } catch (e) {
      if (mounted) {
        // Залишаємо екран активним: повторне натискання кнопки завершення
        // повторить передачу чанків або запит /finish.
        setState(() {
          _isConversationActive = true;
          _isRunning = true;
          _currentState = ConversationState.listening;
        });
        _showErrorSnackBar('Не вдалося завершити сесію: $e. Натисни кнопку завершення ще раз після перевірки з’єднання.');
      }
    } finally {
      if (mounted) {
        setState(() => _isFinishing = false);
      }
    }
  }

  Future<void> _showSessionReport(Map<String, dynamic> report) async {
    final metrics = report['metrics'] is Map
        ? Map<String, dynamic>.from(report['metrics'] as Map)
        : <String, dynamic>{};
    final breakdown = report['breakdown'] is Map
        ? Map<String, dynamic>.from(report['breakdown'] as Map)
        : <String, dynamic>{};
    String metric(String key) => (metrics[key] ?? '—').toString();

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(
          report['cefr_level'] == null
              ? 'Сесію завершено'
              : 'Результат: ${report['cefr_level']}',
          style: const TextStyle(color: fontColor, fontWeight: FontWeight.bold),
        ),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (report['overall_score'] != null)
                Text('Загальна оцінка: ${report['overall_score']} / 100'),
              const SizedBox(height: 8),
              Text('Тривалість: ${metric('duration_seconds')} с'),
              Text('Слів: ${metric('total_words')}'),
              Text('Англійських слів: ${metric('english_words')}'),
              Text('Частка англійської: ${metric('english_ratio')}%'),
              Text('Реплік: ${metric('turn_count')}'),
              Text('Унікальних англійських слів: ${metric('unique_english_words')}'),
              Text('Нових слів у словнику: ${metric('new_words')}'),
              if (report['confidence_score'] != null)
                Text('Впевненість ШІ: ${(100 * (report['confidence_score'] as num)).toStringAsFixed(0)}%'),
              const Divider(height: 20),
              for (final entry in breakdown.entries)
                if (entry.value is Map) ...[
                  Text(
                    '${entry.key}: ${(entry.value as Map)['score'] ?? '—'} / 100',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  Text((entry.value as Map)['feedback']?.toString() ?? ''),
                  const SizedBox(height: 8),
                ],
              if (report['key_mistakes'] is List &&
                  (report['key_mistakes'] as List).isNotEmpty) ...[
                const Text('Типові помилки',
                    style: TextStyle(fontWeight: FontWeight.bold)),
                for (final mistake in report['key_mistakes'] as List)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text('• ${mistake.toString()}'),
                  ),
                const SizedBox(height: 8),
              ],
              if (report['recommendation'] != null) ...[
                const Text('Рекомендація',
                    style: TextStyle(fontWeight: FontWeight.bold)),
                Text(report['recommendation'].toString()),
              ],
              if (report['note'] != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(report['note'].toString()),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Закрити'),
          ),
        ],
      ),
    );
  }

  String get _statusText {
    if (_isStarting) {
      return 'Запускаю сесію...';
    }
    if (_isFinishing) {
      return 'Завершую сесію та формую звіт...';
    }
    if (_isPaused) {
      return 'На паузі';
    }
    if (_showSilenceHint) {
      return 'Не чую тебе - перевір мікрофон або говори';
    }
    switch (_currentState) {
      case ConversationState.speaking:
        return 'Ти говориш...';

      case ConversationState.thinking:
        return 'Думаю над відповіддю...';

      case ConversationState.listening:
        return _isUploadingChunk
            ? 'Обробляю фрагмент...'
            : (_demoFinished ? 'Натисни , щоб почати знову' : 'Слухаю тебе...');
    }
  }

  Widget _buildMicrophone({
    required bool compact,
  }) {
    final isSpeaking = _currentState == ConversationState.speaking && !_demoFinished;
    final size = compact ? 76.0 : 140.0;
    final showLoader = _isStarting || (compact && _isFinishing);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (compact && _isFinishing)
          Container(
            width: size,
            height: size,
            decoration: const BoxDecoration(
              color: Colors.black,
              shape: BoxShape.circle,
            ),
            child: const Center(
              child: SizedBox(
                width: 28,
                height: 28,
                child: CircularProgressIndicator(
                  color: Colors.white,
                  strokeWidth: 3,
                ),
              ),
            ),
          )
        else
          ValueListenableBuilder<double>(
            valueListenable: _voiceLevelNotifier,
            builder: (context, voiceLevel, _) {
              final targetLevel =
                  (compact && isSpeaking && !_isPaused && !_isFinishing)
                      ? voiceLevel
                      : 0.0;

              return TweenAnimationBuilder<double>(
                tween: Tween<double>(begin: 0.0, end: targetLevel),
                duration: const Duration(milliseconds: 120),
                curve: Curves.easeOut,
                builder: (context, level, child) {
                  final glowColor = compact && isSpeaking
                      ? Colors.redAccent
                      : const Color(0xFF466B88);

                  return Transform.scale(
                    scale: compact && isSpeaking ? 1.0 + 0.14 * level : 1.0,
                    child: Container(
                      width: size,
                      height: size,
                      decoration: BoxDecoration(
                        color: compact && isSpeaking
                            ? Colors.redAccent
                            : Colors.black,
                        shape: BoxShape.circle,
                        boxShadow: compact &&
                                !_isFinishing &&
                                !_isPaused &&
                                !_demoFinished
                            ? [
                                BoxShadow(
                                  color: glowColor.withValues(
                                    alpha: isSpeaking ? 0.35 + 0.45 * level : 0.25,
                                  ),
                                  blurRadius: isSpeaking ? 18 + 34 * level : 16,
                                  spreadRadius: isSpeaking ? 4 + 20 * level : 2,
                                ),
                              ]
                            : null,
                      ),
                      child: child,
                    ),
                  );
                },
                child: showLoader
                    ? Center(
                        child: SizedBox(
                          width: compact ? 28 : 42,
                          height: compact ? 28 : 42,
                          child: const CircularProgressIndicator(
                            color: Colors.white,
                            strokeWidth: 3,
                          ),
                        ),
                      )
                    : Icon(
                        Icons.mic_none_rounded,
                        color: Colors.white,
                        size: compact ? 38 : 70,
                      ),
              );
            },
          ),
        if (!compact) ...[
          const SizedBox(height: 34),
          Text(
            _isStarting ? 'Запускаю сесію...' : 'Натисніть, щоб говорити',
            style: const TextStyle(
              color: fontColor,
              fontSize: 17,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildMessage(_ConversationMessage message) {
    final isUser = message.isUser;

    return Align(
      alignment: isUser
          ? Alignment.centerRight
          : Alignment.centerLeft,

      child: Container(
        constraints: BoxConstraints(
          maxWidth:
              MediaQuery.of(context).size.width * 0.78,
        ),

        margin: const EdgeInsets.only(bottom: 9),

        padding: const EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 9,
        ),

        decoration: BoxDecoration(
          color: isUser
              ? Colors.white
              : const Color.fromARGB(218, 70, 107, 136),

          borderRadius: BorderRadius.circular(15),
        ),

        child: Text(
          message.text,

          style: TextStyle(
            color: isUser
                ? const Color.fromARGB(182, 0, 0, 0)
                : Colors.white,

            fontSize: 13,
            height: 1.3,
          ),
        ),
      ),
    );
  }

  // ======================================================
  // ОБЛАСТЬ РОЗМОВИ
  // ======================================================

  Widget _buildConversationArea() {
    return Column(
      children: [
        const Row(
          children: [
            Text(
              'Розмова',

              style: TextStyle(
                color: fontColor,
                fontSize: 17,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),

        const SizedBox(height: 4),

        Expanded(
          child: _messages.isEmpty
              ? const Center(
                  child: Text(
                    'Розкажи мені щось...',

                    style: TextStyle(
                      color: fontColor,
                      fontSize: 14,
                    ),
                  ),
                )

              : ListView.builder(
                  controller: _scrollController,

                  padding: const EdgeInsets.only(
                    top: 4,
                    bottom: 8,
                  ),

                  itemCount: _messages.length,

                  itemBuilder: (context, index) {
                    return _buildMessage(
                      _messages[index],
                    );
                  },
                ),
        ),

        Padding(
          padding: const EdgeInsets.only(
            top: 5,
            bottom: 8,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: double.infinity,
                height: 76,
                child: Stack(
                  clipBehavior: Clip.none,
                  alignment: Alignment.center,
                  children: [
                    GestureDetector(
                      onTap: _isFinishing
                          ? null
                          : (_demoFinished ? _startConversation : _endConversation),
                      child: _buildMicrophone(compact: true),
                    ),
                    Positioned(
                      left: MediaQuery.of(context).size.width / 2 + 28,
                      child: GestureDetector(
                        onTap: (_isFinishing || _demoFinished) ? null : _togglePause,
                        child: Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.08),
                                blurRadius: 10,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: Icon(
                            _isPaused
                                ? Icons.play_arrow_rounded
                                : Icons.pause_rounded,
                            color: fontColor,
                            size: 28,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (_currentState == ConversationState.thinking) ...[
                    const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: fontColor,
                      ),
                    ),
                    const SizedBox(width: 8),
                  ],
                  Text(
                    _statusText,
                    style: const TextStyle(
                      color: fontColor,
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ======================================================
  // ПОБУДОВА ГОЛОВНОГО ЕКРАНА
  // ======================================================

  @override
  Widget build(BuildContext context) {
    return Container(
      color: bgColor,

      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: 26,
            vertical: 18,
          ),

          child: Column(
            children: [
              HeaderLeft(
                userName: widget.userName,
                avatarUrl: widget.avatarUrl,
              ),

              const SizedBox(height: 30),

              const WeekStrikeWidget(),

              const SizedBox(height: 22),

              Expanded(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 400),

                  switchInCurve: Curves.easeOutCubic,
                  switchOutCurve: Curves.easeInCubic,

                  transitionBuilder: (child, animation) {
                    return FadeTransition(
                      opacity: animation,

                      child: SlideTransition(
                        position: Tween<Offset>(
                          begin: const Offset(0, 0.06),
                          end: Offset.zero,
                        ).animate(animation),

                        child: child,
                      ),
                    );
                  },

                  child: _isConversationActive
                      ? _buildConversationArea()
                      : _buildWelcomeArea(),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ======================================================
  // ПОЧАТКОВИЙ ВИГЛЯД ЕКРАНА
  // ======================================================

  Widget _buildWelcomeArea() {
    return Center(
      key: const ValueKey('welcome'),

      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,

        children: [
          const Text(
            '🥲 Сьогодні трошки сумно,\nрозкажи щось!',

            textAlign: TextAlign.center,

            style: TextStyle(
              fontSize: 18,
              height: 1.45,
              color: fontColor,
              fontWeight: FontWeight.w600,
            ),
          ),

          const SizedBox(height: 45),

          GestureDetector(
            onTap: _startConversation,

            child: _buildMicrophone(
              compact: false,
            ),
          ),
        ],
      ),
    );
  }

  // ======================================================
  // ЗАКРИТТЯ
  // ======================================================

  @override
  void dispose() {
    _stopSilenceMonitor();
    _voiceLevelNotifier.dispose();
    _recorderService.dispose();
    _pulseController.dispose();
    _scrollController.dispose();

    super.dispose();
  }
}