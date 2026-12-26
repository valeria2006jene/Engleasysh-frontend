import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';
import '../models/audio_chunk.dart';

class AudioRecorderService {
  AudioRecorder? _recorder;

  // Параметри нарізки
  static const double _speechDbThreshold = -32.0; // Поріг гучності мовлення (dBFS)
  static const Duration _silenceCutoff = Duration(seconds: 4); // Пауза для закриття чанка
  static const Duration _maxChunkDuration = Duration(seconds: 30); // Макс. довжина чанка
  static const Duration _minSpeechDuration = Duration(milliseconds: 1200); // Ігнор короткого шуму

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

  DateTime? _chunkStartTime;
  DateTime? _lastSpeechTime;
  bool _hasDetectedSpeechInChunk = false;
  bool _isCurrentlySpeaking = false;

  // Колбеки для UI та мережевого шару
  final void Function(bool isSpeaking)? onSpeechStateChanged;
  final void Function(double level)? onAmplitudeChanged;
  final Future<void> Function(AudioChunk chunk)? onChunkReady;
  final void Function(String error)? onError;

  AudioRecorderService({
    this.onSpeechStateChanged,
    this.onAmplitudeChanged,
    this.onChunkReady,
    this.onError,
  });

  bool get isSessionActive => _isSessionActive;
  bool get isPaused => _isPaused;

  /// Перевірка дозволу та старт голосової сесії
  Future<bool> startSession({required String sessionId}) async {
    try {
      await _cleanupRecorder();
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

    _chunkMonitorTimer?.cancel();
    await _amplitudeSub?.cancel();
    _amplitudeSub = null;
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
      final oldRecorder = _recorder;
      _recorder = null;
      if (oldRecorder != null) {
        try {
          await oldRecorder.dispose();
        } catch (_) {}
      }

      _recorder = AudioRecorder();
      _isPaused = false;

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

    final filePath = await _buildChunkPath(_currentSessionId!, _chunkCounter);
    await recorder.start(_wavConfig, path: filePath);
    _isChunkRecording = true;
  }

  /// Відстеження рівня гучності (пауз) і тривалості чанка
  void _startMonitoring() {
    final recorder = _recorder;
    if (recorder == null) return;

    _amplitudeSub?.cancel();
    _amplitudeSub = recorder
        .onAmplitudeChanged(const Duration(milliseconds: 150))
        .listen((amp) {
      if (!_isSessionActive || _isPaused || !_isChunkRecording || _isRotatingChunk) return;

      final now = DateTime.now();
      final isSpeakingNow = amp.current > _speechDbThreshold;

      final normalized = ((amp.current + 55.0) / 40.0).clamp(0.0, 1.0);
      onAmplitudeChanged?.call(isSpeakingNow ? normalized : 0.0);

      if (isSpeakingNow) {
        _hasDetectedSpeechInChunk = true;
        _lastSpeechTime = now;
        if (!_isCurrentlySpeaking) {
          _isCurrentlySpeaking = true;
          onSpeechStateChanged?.call(true);
        }
      }
    });

    _chunkMonitorTimer?.cancel();
    _chunkMonitorTimer = Timer.periodic(
      const Duration(milliseconds: 250),
      (_) => _checkChunkBoundaries(),
    );
  }

  /// Перевірка умов нарізки (пауза 4с або ліміт 30с)
  Future<void> _checkChunkBoundaries() async {
    if (!_isSessionActive || _isPaused || !_isChunkRecording || _isRotatingChunk) return;
    if (_chunkStartTime == null) return;

    final now = DateTime.now();
    final chunkElapsed = now.difference(_chunkStartTime!);

    if (chunkElapsed >= _maxChunkDuration) {
      await _rotateChunk(discardIfSilent: false);
      return;
    }

    if (_hasDetectedSpeechInChunk && _lastSpeechTime != null) {
      final silenceDuration = now.difference(_lastSpeechTime!);
      if (silenceDuration >= _silenceCutoff) {
        _isCurrentlySpeaking = false;
        onAmplitudeChanged?.call(0.0);
        onSpeechStateChanged?.call(false);
        await _rotateChunk(discardIfSilent: true);
      }
    }
  }

  /// Зупинка поточного чанка, валідація і запуск наступного
  Future<void> _rotateChunk({required bool discardIfSilent}) async {
    final recorder = _recorder;
    if (_isRotatingChunk || !_isChunkRecording || recorder == null) return;
    _isRotatingChunk = true;
    _rotationCompleter = Completer<void>();

    try {
      final path = await recorder.stop();
      _isChunkRecording = false;
      _isCurrentlySpeaking = false;

      final duration = _chunkStartTime != null
          ? DateTime.now().difference(_chunkStartTime!)
          : Duration.zero;

      if (path != null && path.isNotEmpty) {
        final isTooShort = duration < _minSpeechDuration;
        if (discardIfSilent && (!_hasDetectedSpeechInChunk || isTooShort)) {
          await _deleteLocalFile(path);
          _chunkCounter--;
        } else {
          final chunk = AudioChunk(
            sessionId: _currentSessionId!,
            chunkId: _chunkCounter,
            filePath: path,
            duration: duration,
          );
          await onChunkReady?.call(chunk);
        }
      }

      if (_isSessionActive && !_isPaused) {
        await _startNewChunk();
      }
    } catch (e) {
      onError?.call('Помилка нарізки/надсилання аудіофрагмента: $e');
      if (_isSessionActive && !_isPaused && !_isChunkRecording) {
        try {
          await _startNewChunk();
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

  /// Завершення сесії (збереження фінального чанка та зупинка запису)
  Future<void> stopSession() async {
    if (!_isSessionActive) return;
    _isSessionActive = false;
    _isPaused = false;
    _isCurrentlySpeaking = false;

    _chunkMonitorTimer?.cancel();
    await _amplitudeSub?.cancel();
    _amplitudeSub = null;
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
            duration >= _minSpeechDuration) {
          final finalChunk = AudioChunk(
            sessionId: _currentSessionId!,
            chunkId: _chunkCounter,
            filePath: path,
            duration: duration,
          );
          await onChunkReady?.call(finalChunk);
        } else if (path != null) {
          await _deleteLocalFile(path);
        }
      }
    } finally {
      await _cleanupRecorder();
    }
  }

  Future<void> _cleanupRecorder() async {
    _chunkMonitorTimer?.cancel();
    await _amplitudeSub?.cancel();
    _amplitudeSub = null;
    _isChunkRecording = false;
    _isPaused = false;
    _isCurrentlySpeaking = false;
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
    await _cleanupRecorder();
  }
}