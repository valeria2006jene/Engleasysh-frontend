import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';
import '../models/audio_chunk.dart';

class AudioRecorderService {
  AudioRecorder? _recorder;

  // Параметри згідно з Notion + таймаути тиші
  static const double _speechStartThreshold = -37.0; // Середина між -39.0 і -35.0
  static const double _speechKeepThreshold = -41.0;  // Утримання тихішої мови
  static const Duration _silenceCutoff = Duration(seconds: 8); // Пауза 8 с для відправки чанка (сесія триває)
  static const Duration _maxChunkDuration = Duration(seconds: 10); // Відправка чанка кожні 10 с
  static const Duration _minSpeechDuration = Duration(milliseconds: 1200); // Ігнор короткого шуму
  static const Duration _minSessionDuration = Duration(seconds: 31); // Мін. тривалість для збереження сесії
  static const Duration _noSpeechWarningTimeout = Duration(seconds: 15); // Попередження після 15 с тиші
  static const Duration _noSpeechPauseTimeout = Duration(seconds: 30); // Автопауза після 30 с тиші
  static const int _maxUploadRetries = 3; // До 3 спроб відправки чанка
  static const Duration _retryDelay = Duration(seconds: 2);

  // Конфігурація запису: WAV, 16kHz, Mono
  static const RecordConfig _wavConfig = RecordConfig(
    encoder: AudioEncoder.wav,
    sampleRate: 16000,
    numChannels: 1,
  );

  StreamSubscription<Amplitude>? _amplitudeSub;
  Timer? _chunkMonitorTimer;

  String? _currentSessionId;
  int _chunkCounter = 0;
  bool _isSessionActive = false;
  bool _isPaused = false;
  bool _isChunkRecording = false;
  bool _isRotatingChunk = false;
  Completer<void>? _rotationCompleter;

  DateTime? _sessionStartTime;
  DateTime? _chunkStartTime;
  DateTime? _lastSpeechTime;
  DateTime? _lastAnySpeechTime; // Коли востаннє було будь-яке мовлення за всю сесію
  bool _hasSentSilenceWarning = false; // Щоб не дублювати "Не чую тебе..."
  bool _hasDetectedSpeechInChunk = false;
  bool _isCurrentlySpeaking = false;
  int _silentSamples = 0;

  // Незавершені фонові відправки, щоб stopSession міг їх дочекатися
  final List<Future<void>> _pendingUploads = [];

  // Колбеки для UI та мережевого шару
  final void Function(bool isSpeaking)? onSpeechStateChanged;
  final void Function(double level)? onAmplitudeChanged;
  final Future<void> Function(AudioChunk chunk)? onChunkReady;
  final void Function(String error)? onError;
  final void Function(String error)? onCriticalError;
  final void Function(bool shouldSaveSession, Duration totalDuration)? onSessionStopped;
  final void Function()? onAutoStopped;
  final void Function()? onSilenceWarning;
  final void Function()? onAutoPaused;

  AudioRecorderService({
    this.onSpeechStateChanged,
    this.onAmplitudeChanged,
    this.onChunkReady,
    this.onError,
    this.onCriticalError,
    this.onSessionStopped,
    this.onAutoStopped,
    this.onSilenceWarning,
    this.onAutoPaused,
  });

  bool get isSessionActive => _isSessionActive;
  bool get isPaused => _isPaused;
  Duration get sessionElapsed => _sessionStartTime == null
      ? Duration.zero
      : DateTime.now().difference(_sessionStartTime!);

  /// Перевірка дозволу та старт голосової сесії
  Future<bool> startSession({required String sessionId}) async {
    try {
      await _cleanupRecorder();
      _pendingUploads.clear();

      final recorder = AudioRecorder();
      _recorder = recorder;

      final hasPermission = await recorder.hasPermission();
      if (!hasPermission) {
        await _cleanupRecorder();
        onError?.call('Немає доступу до мікрофона. Надайте дозвіл у налаштуваннях.');
        return false;
      }

      _currentSessionId = sessionId;
      _chunkCounter = 0;
      _sessionStartTime = DateTime.now();
      _lastAnySpeechTime = DateTime.now();
      _hasSentSilenceWarning = false;
      _isSessionActive = true;
      _isPaused = false;

      await _startNewChunk();
      _startMonitoring();
      return true;
    } catch (e) {
      _isSessionActive = false;
      _isPaused = false;
      await _cleanupRecorder();
      onError?.call('Помилка ініціалізації запису: $e');
      return false;
    }
  }

  /// Поставити активну сесію на паузу (без відправки "порожнього" чанка)
  Future<void> pauseSession() async {
    if (!_isSessionActive || _isPaused) return;
    _isPaused = true;
    _isCurrentlySpeaking = false;
    _silentSamples = 0;

    _chunkMonitorTimer?.cancel();
    onAmplitudeChanged?.call(0.0);
    onSpeechStateChanged?.call(false);

    if (_isRotatingChunk) {
      await _rotationCompleter?.future;
    }

    final recorder = _recorder;
    if (recorder != null && _isChunkRecording) {
      try {
        final path = await recorder.stop();
        _isChunkRecording = false;
        if (path != null && path.isNotEmpty) {
          await _deleteLocalFile(path);
        }
      } catch (e) {
        onError?.call('Помилка під час паузи запису: $e');
      }
    }
  }

  /// Продовжити запис у тій самій сесії після паузи
  Future<void> resumeSession() async {
    if (!_isSessionActive || !_isPaused) return;
    try {
      _recorder ??= AudioRecorder();
      _isPaused = false;
      _lastAnySpeechTime = DateTime.now();
      _hasSentSilenceWarning = false;

      await _startNewChunk();
      _startMonitoring();
    } catch (e) {
      _isPaused = true;
      onError?.call('Не вдалося відновити запис: $e');
    }
  }

  /// Запуск запису окремого .wav-чанка
  Future<void> _startNewChunk() async {
    final recorder = _recorder;
    if (!_isSessionActive || _isPaused || recorder == null) return;

    _chunkCounter++;
    _chunkStartTime = DateTime.now();
    _lastSpeechTime = null;
    _hasDetectedSpeechInChunk = false;
    _isCurrentlySpeaking = false;
    _silentSamples = 0;

    final filePath = await _buildChunkPath(_currentSessionId!, _chunkCounter);
    await recorder.start(_wavConfig, path: filePath);
    _isChunkRecording = true;
  }

  /// Відстеження рівня гучності (підписуємось на стрім лише 1 раз за сесію)
  void _startMonitoring() {
    final recorder = _recorder;
    if (recorder == null) return;

    _amplitudeSub ??= recorder
        .onAmplitudeChanged(const Duration(milliseconds: 150))
        .listen((amp) {
      if (!_isSessionActive || _isPaused || !_isChunkRecording || _isRotatingChunk) return;

      final now = DateTime.now();
      final isSpeakingNow = _isCurrentlySpeaking
          ? amp.current > _speechKeepThreshold
          : amp.current > _speechStartThreshold;

      final normalized = ((amp.current + 55.0) / 35.0).clamp(0.0, 1.0);
      onAmplitudeChanged?.call(
        isSpeakingNow ? normalized : (_isCurrentlySpeaking ? 0.12 : 0.0),
      );

      if (isSpeakingNow) {
        _silentSamples = 0;
        _hasDetectedSpeechInChunk = true;
        _lastSpeechTime = now;
        _lastAnySpeechTime = now;
        _hasSentSilenceWarning = false;
        if (!_isCurrentlySpeaking) {
          _isCurrentlySpeaking = true;
          onSpeechStateChanged?.call(true);
        }
      } else if (_isCurrentlySpeaking) {
        _silentSamples++;
        if (_silentSamples >= 3) {
          _silentSamples = 0;
          _isCurrentlySpeaking = false;
          onAmplitudeChanged?.call(0.0);
          onSpeechStateChanged?.call(false);
        }
      }
    });

    _chunkMonitorTimer?.cancel();
    _chunkMonitorTimer = Timer.periodic(
      const Duration(milliseconds: 250),
      (_) => _checkChunkBoundaries(),
    );
  }

  /// Перевірка умов:
  /// - 15 с тиші → попередження "Не чую тебе..."
  /// - 30 с тиші → автопауза сесії
  /// - 8 с паузи після мовлення або 10 с довжини чанка (якщо не говориш) → відправка чанка (сесія триває)
  Future<void> _checkChunkBoundaries() async {
    if (!_isSessionActive || _isPaused || !_isChunkRecording || _isRotatingChunk) return;
    if (_chunkStartTime == null) return;

    final now = DateTime.now();

    // 1) Відстеження загальної тиші в сесії (15 с попередження / 30 с пауза)
    final lastSpeech = _lastAnySpeechTime ?? _sessionStartTime ?? now;
    final totalSilence = now.difference(lastSpeech);

    if (!_isCurrentlySpeaking && totalSilence >= _noSpeechPauseTimeout) {
      _hasSentSilenceWarning = false;
      onAutoPaused?.call();
      await pauseSession();
      return;
    } else if (!_isCurrentlySpeaking &&
        totalSilence >= _noSpeechWarningTimeout &&
        !_hasSentSilenceWarning) {
      _hasSentSilenceWarning = true;
      onSilenceWarning?.call();
    }

    // 2) Якщо користувач говорив і замовк на 8 с — відправляємо чанк, але сесію НЕ зупиняємо
    if (_hasDetectedSpeechInChunk && _lastSpeechTime != null) {
      final silenceDuration = now.difference(_lastSpeechTime!);
      if (silenceDuration >= _silenceCutoff) {
        _isCurrentlySpeaking = false;
        _silentSamples = 0;
        onAmplitudeChanged?.call(0.0);
        onSpeechStateChanged?.call(false);
        await _rotateChunk(discardIfSilent: true);
        return;
      }
    }

    // 3) Не ріжемо чанк посеред репліки: чекаємо, поки користувач зробить паузу
    final chunkElapsed = now.difference(_chunkStartTime!);
    if (!_isCurrentlySpeaking && chunkElapsed >= _maxChunkDuration) {
      await _rotateChunk(discardIfSilent: true);
    }
  }

  /// Відправка чанка з до 3 автоматичними спробами при збої
  Future<void> _uploadChunkWithRetry(AudioChunk chunk) async {
    if (onChunkReady == null) return;

    for (int attempt = 1; attempt <= _maxUploadRetries; attempt++) {
      try {
        await onChunkReady!(chunk);
        await _deleteLocalFile(chunk.filePath);
        return;
      } catch (e) {
        if (attempt < _maxUploadRetries) {
          onError?.call(
            'Нестабільний зв’язок. Повторна спроба $attempt/$_maxUploadRetries...',
          );
          await Future.delayed(_retryDelay);
        } else {
          const msg = 'Не вдалося відправити аудіо після 3 спроб. Сесію зупинено.';
          onCriticalError?.call(msg);
          if (_isSessionActive) {
            await stopSession();
          }
          return;
        }
      }
    }
  }

  /// Зупинка поточного чанка, НЕБЛОКУЮЧА відправка і миттєвий запуск наступного
  Future<void> _rotateChunk({required bool discardIfSilent}) async {
    final recorder = _recorder;
    if (_isRotatingChunk || !_isChunkRecording || recorder == null) return;
    _isRotatingChunk = true;
    _rotationCompleter = Completer<void>();

    try {
      _chunkMonitorTimer?.cancel();

      final path = await recorder.stop();
      _isChunkRecording = false;
      _isCurrentlySpeaking = false;
      _silentSamples = 0;

      final duration = _chunkStartTime != null
          ? DateTime.now().difference(_chunkStartTime!)
          : Duration.zero;
      final hadSpeech = _hasDetectedSpeechInChunk;
      final finishedChunkId = _chunkCounter;

      // 1) СПОЧАТКУ миттєво перезапускаємо запис на тому ж екземплярі AudioRecorder
      if (_isSessionActive && !_isPaused) {
        await _amplitudeSub?.cancel();
        _amplitudeSub = null;
        await _startNewChunk();
        _startMonitoring();
      }

      // 2) ПОТІМ у фоні відправляємо готовий чанк на сервер (не блокуючи мікрофон)
      if (path != null && path.isNotEmpty) {
        final isTooShort = duration < _minSpeechDuration;
        if (discardIfSilent && (!hadSpeech || isTooShort)) {
          await _deleteLocalFile(path);
        } else if (onChunkReady != null) {
          final chunk = AudioChunk(
            sessionId: _currentSessionId!,
            chunkId: finishedChunkId,
            filePath: path,
            duration: duration,
          );
          final uploadFuture = _uploadChunkWithRetry(chunk);
          _pendingUploads.add(uploadFuture);
          uploadFuture.whenComplete(() => _pendingUploads.remove(uploadFuture));
        }
      }
    } catch (e) {
      onError?.call('Помилка нарізки/надсилання аудіофрагмента: $e');
      if (_isSessionActive && !_isPaused && !_isChunkRecording) {
        try {
          _recorder ??= AudioRecorder();
          await _startNewChunk();
          _startMonitoring();
        } catch (restartError) {
          onError?.call('Не вдалося відновити запис: $restartError');
        }
      }
    } finally {
      _isRotatingChunk = false;
      if (!(_rotationCompleter?.isCompleted ?? true)) {
        _rotationCompleter!.complete();
      }
      _rotationCompleter = null;
    }
  }

  /// Завершення сесії (збереження фінального чанка, очікування відправок, перевірка 31 с)
  Future<void> stopSession() async {
    if (!_isSessionActive) return;
    _isSessionActive = false;
    _isPaused = false;
    _isCurrentlySpeaking = false;
    _silentSamples = 0;

    final totalDuration = sessionElapsed;
    final shouldSaveSession = totalDuration >= _minSessionDuration;

    _chunkMonitorTimer?.cancel();
    onAmplitudeChanged?.call(0.0);
    onSpeechStateChanged?.call(false);

    if (_isRotatingChunk) {
      await _rotationCompleter?.future;
    }

    try {
      final recorder = _recorder;
      if (recorder != null && _isChunkRecording) {
        final path = await recorder.stop();
        _isChunkRecording = false;

        final duration = _chunkStartTime != null
            ? DateTime.now().difference(_chunkStartTime!)
            : Duration.zero;

        if (path != null &&
            path.isNotEmpty &&
            _hasDetectedSpeechInChunk &&
            duration >= _minSpeechDuration &&
            onChunkReady != null) {
          final finalChunk = AudioChunk(
            sessionId: _currentSessionId!,
            chunkId: _chunkCounter,
            filePath: path,
            duration: duration,
          );
          final uploadFuture = _uploadChunkWithRetry(finalChunk);
          _pendingUploads.add(uploadFuture);
          uploadFuture.whenComplete(() => _pendingUploads.remove(uploadFuture));
        } else if (path != null) {
          await _deleteLocalFile(path);
        }
      }

      if (_pendingUploads.isNotEmpty) {
        await Future.wait(List<Future<void>>.from(_pendingUploads));
      }
    } finally {
      await _cleanupRecorder();
      onSessionStopped?.call(shouldSaveSession, totalDuration);
    }
  }

  Future<void> _cleanupRecorder() async {
    _chunkMonitorTimer?.cancel();
    await _amplitudeSub?.cancel();
    _amplitudeSub = null;
    _isChunkRecording = false;
    _isPaused = false;
    _isCurrentlySpeaking = false;
    _silentSamples = 0;
    onAmplitudeChanged?.call(0.0);

    final recorder = _recorder;
    _recorder = null;
    if (recorder != null) {
      try {
        await recorder.dispose();
      } catch (_) {}
    }
  }

  Future<String> _buildChunkPath(String sessionId, int chunkId) async {
    if (kIsWeb) {
      return 'chunk_${sessionId}_$chunkId.wav';
    }
    final tempDir = await getTemporaryDirectory();
    final sessionDir = Directory('${tempDir.path}/voice_chunks/$sessionId');
    if (!await sessionDir.exists()) {
      await sessionDir.create(recursive: true);
    }
    return '${sessionDir.path}/chunk_$chunkId.wav';
  }

  Future<void> _deleteLocalFile(String path) async {
    if (kIsWeb) return;
    try {
      final file = File(path);
      if (await file.exists()) {
        await file.delete();
      }
    } catch (_) {}
  }

  Future<void> dispose() async {
    _isSessionActive = false;
    _isPaused = false;
    _isCurrentlySpeaking = false;
    _silentSamples = 0;
    await _cleanupRecorder();
  }
}