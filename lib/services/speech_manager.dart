import 'dart:async';
import 'dart:collection';
import 'dart:io';
import 'package:flutter/services.dart';
import 'package:flutter_tts/flutter_tts.dart';
import '../models/models.dart';
import 'device_bridge.dart';
import 'gemini_live_service.dart';

class SpeechRequest {
  final String text;
  final KoshiraVoiceSettings settings;
  final String geminiApiKey;
  final String sourceTag;

  const SpeechRequest({
    required this.text,
    required this.settings,
    this.geminiApiKey = '',
    this.sourceTag = 'general',
  });
}

/// Lean, zero-bloat centralized single-speaker Speech Manager for Koshira v4.5:
/// - **Option 1 — Gemini Multimodal Live API (BYOK):** Push-to-talk / active
///   session audio over WebSockets using the user's own API key from secure
///   storage, with graceful HTTP 429 / connection error notice and automatic
///   fallback to Device Voice.
/// - **Option 2 — Device Voice (Default / Fallback):** `flutter_tts` choosing
///   the highest-quality installed natural/enhanced OS voice on Android & Windows SAPI.
/// - Strictly event-driven — never runs background preloading, LRU WAV caches,
///   or startup auto-speech.
class SpeechManager {
  final FlutterTts _deviceTts = FlutterTts();
  final GeminiLiveService geminiLive;

  SpeechManager({GeminiLiveService? geminiLive})
      : geminiLive = geminiLive ?? GeminiLiveService.shared;

  final Queue<SpeechRequest> _queue = Queue<SpeechRequest>();
  bool _deviceTtsInitialized = false;
  bool _isProcessing = false;
  bool _isSpeaking = false;
  bool _isPaused = false;
  bool _isLifecycleMuted = false;
  int _generation = 0;

  String _activeVoiceLabel = 'Device Voice';
  String _lastUsedEngine = 'Device Voice (OS Natural)';
  String _lastDiagnostic = 'Ready · Device Voice (zero background overhead)';
  String _lastSpokenText = '';
  bool _usedFallbackOnLastSpeech = false;
  List<Map<String, String>> _cachedDeviceVoices = [];
  SpeechErrorState? _lastError;
  SpeechRequest? _lastRequest;
  Completer<void>? _deviceSpeechCompleter;

  VoidCallback? onStateChanged;

  bool get isSpeaking => _isSpeaking;
  bool get isPaused => _isPaused;
  bool get isLifecycleMuted => _isLifecycleMuted;
  int get queuedCount => _queue.length;
  String get activeVoiceLabel => _activeVoiceLabel;
  String get lastUsedEngine => _lastUsedEngine;
  String get lastDiagnostic => _lastDiagnostic;
  String get lastSpokenText => _lastSpokenText;
  bool get usedFallbackOnLastSpeech => _usedFallbackOnLastSpeech;
  SpeechErrorState? get lastError => _lastError;

  static const _femaleNames = [
    'aria',
    'jenny',
    'ava',
    'emma',
    'sara',
    'samantha',
    'zoe',
    'allison',
    'victoria',
    'karen',
    'moira',
    'tessa',
    'siri',
    'zira',
    'hazel',
    'susan',
    'tpf',
    'sfg',
    'female',
  ];

  static const _maleNames = [
    'guy',
    'andrew',
    'brian',
    'davis',
    'steffan',
    'christopher',
    'daniel',
    'aaron',
    'evan',
    'alex',
    'nathan',
    'arthur',
    'oliver',
    'david',
    'george',
    'mark',
    'tpd',
    'iol',
    'male',
  ];

  static int scoreVoice({
    required String name,
    required String locale,
    required KoshiraVoiceChoice choice,
  }) {
    final n = name.toLowerCase();
    final l = locale.toLowerCase();
    int score = 0;

    if (l.startsWith('en-us') || l.startsWith('en_us')) {
      score += 30;
    } else if (l.startsWith('en')) {
      score += 20;
    } else {
      score -= 40;
    }

    if (n.contains('neural') || n.contains('natural') || n.contains('online')) {
      score += 80;
    }
    if (n.contains('premium') || n.contains('enhanced') || n.contains('siri')) {
      score += 75;
    }
    if (n.contains('gemini') || n.contains('wavenet') || n.contains('network')) {
      score += 70;
    }
    if (n.contains('compact') || n.contains('espeak') || n.contains('eloquence')) {
      score -= 25;
    }

    final targetList =
        choice == KoshiraVoiceChoice.bestFemale ? _femaleNames : _maleNames;
    final otherList =
        choice == KoshiraVoiceChoice.bestFemale ? _maleNames : _femaleNames;

    if (targetList.any((kw) => n.contains(kw))) {
      score += 60;
    } else if (otherList.any((kw) => n.contains(kw))) {
      score -= 50;
    }
    return score;
  }

  static Map<String, String>? pickBestVoice(
    List<Map<String, String>> voices,
    KoshiraVoiceChoice choice,
  ) {
    if (voices.isEmpty) return null;
    Map<String, String>? best;
    int bestScore = -9999;
    for (final v in voices) {
      final s = scoreVoice(
        name: v['name'] ?? '',
        locale: v['locale'] ?? '',
        choice: choice,
      );
      if (s > bestScore) {
        bestScore = s;
        best = v;
      }
    }
    return best;
  }

  static String cleanForSpeech(String raw) {
    return raw
        .replaceAll(RegExp(r'#{1,6}\s*'), '')
        .replaceAll(RegExp(r'\*\*|__|`'), '')
        .replaceAll(RegExp(r'[•▸→]'), ', ')
        .replaceAll(RegExp(r'\n+'), '. ')
        .replaceAll(RegExp(r'\s{2,}'), ' ')
        .trim();
  }

  void clearError() {
    if (_lastError != null) {
      _lastError = null;
      onStateChanged?.call();
    }
  }

  Future<void> _ensureDeviceTtsInitialized() async {
    if (_deviceTtsInitialized) return;
    _deviceTtsInitialized = true;
    try {
      _deviceTts.setStartHandler(() {
        _isSpeaking = true;
        onStateChanged?.call();
      });
      _deviceTts.setCompletionHandler(() {
        if (_deviceSpeechCompleter != null &&
            !_deviceSpeechCompleter!.isCompleted) {
          _deviceSpeechCompleter!.complete();
        }
      });
      _deviceTts.setCancelHandler(() {
        if (_deviceSpeechCompleter != null &&
            !_deviceSpeechCompleter!.isCompleted) {
          _deviceSpeechCompleter!.complete();
        }
      });
      _deviceTts.setErrorHandler((_) {
        if (_deviceSpeechCompleter != null &&
            !_deviceSpeechCompleter!.isCompleted) {
          _deviceSpeechCompleter!.complete();
        }
      });
      await _deviceTts.setLanguage('en-US');
      final raw = await _deviceTts.getVoices;
      if (raw is List) {
        _cachedDeviceVoices = raw
            .whereType<Map>()
            .map((m) => {
                  'name': (m['name'] ?? '').toString(),
                  'locale': (m['locale'] ?? '').toString(),
                })
            .where((m) => m['name']!.isNotEmpty)
            .toList();
      }
    } catch (_) {}
  }

  /// Immediately mutes/stops all speech (FlutterTts + audio player + Gemini Live WebSocket)
  /// whenever Koshira is minimized, paused, inactive, hidden, or detached.
  Future<void> setLifecycleMuted(bool muted) async {
    _isLifecycleMuted = muted;
    if (muted) {
      await stop(clearQueue: true, closePersistentSession: true);
    }
  }

  /// Silently pre-warms the managed Gemini Live WebSocket in the foreground
  /// ONLY when Gemini Live is selected, a valid key is saved, and at least one
  /// speech toggle is enabled. Closes any open socket if no longer eligible.
  Future<bool> prewarmGeminiLiveIfEligible(
    KoshiraVoiceSettings settings, {
    required String geminiApiKey,
  }) async {
    final cleanKey = GeminiLiveService.sanitizeApiKey(geminiApiKey);
    final eligible = !_isLifecycleMuted &&
        settings.voiceType.isGeminiLive &&
        cleanKey.isNotEmpty &&
        settings.hasAnySpeechToggleEnabled;
    if (!eligible) {
      if (geminiLive.isSessionActive) {
        await geminiLive.closeSession();
      }
      return false;
    }
    final ok = await geminiLive.prewarm(
      apiKey: cleanKey,
      voiceChoice: settings.voiceChoice,
    );
    if (ok) {
      _lastDiagnostic = 'Gemini Live pre-warmed & ready (instant speech)';
      onStateChanged?.call();
    }
    return ok;
  }

  Future<void> play(
    String text,
    KoshiraVoiceSettings settings, {
    String geminiApiKey = '',
    String sourceTag = 'direct',
  }) async {
    if (_isLifecycleMuted) return;
    final cleaned = cleanForSpeech(text);
    if (cleaned.isEmpty) return;

    await stop(clearQueue: true, closePersistentSession: false);
    _queue.add(
      SpeechRequest(
        text: cleaned,
        settings: settings,
        geminiApiKey: geminiApiKey,
        sourceTag: sourceTag,
      ),
    );
    await _drainQueue();
  }

  Future<void> enqueue(
    String text,
    KoshiraVoiceSettings settings, {
    String geminiApiKey = '',
    String sourceTag = 'queued',
  }) async {
    if (_isLifecycleMuted) return;
    final cleaned = cleanForSpeech(text);
    if (cleaned.isEmpty) return;
    if (_queue.isNotEmpty && _queue.last.text == cleaned) return;
    _queue.add(
      SpeechRequest(
        text: cleaned,
        settings: settings,
        geminiApiKey: geminiApiKey,
        sourceTag: sourceTag,
      ),
    );
    onStateChanged?.call();
    if (!_isProcessing) {
      await _drainQueue();
    }
  }

  Future<void> pause() async {
    if (!_isSpeaking || _isPaused) return;
    _isPaused = true;
    try {
      await _deviceTts.pause();
    } catch (_) {}
    onStateChanged?.call();
  }

  Future<void> resume() async {
    if (!_isPaused) return;
    _isPaused = false;
    onStateChanged?.call();
  }

  Future<void> stop({
    bool clearQueue = true,
    bool closePersistentSession = false,
  }) async {
    _generation++;
    _isPaused = false;
    if (clearQueue) _queue.clear();
    if (_deviceSpeechCompleter != null && !_deviceSpeechCompleter!.isCompleted) {
      _deviceSpeechCompleter!.complete();
    }
    if (closePersistentSession) {
      await geminiLive.closeSession();
    } else {
      await geminiLive.cancelActiveTurn();
    }
    await DeviceBridge.stopWavFile();
    try {
      await _deviceTts.stop();
    } catch (_) {}
    _isSpeaking = false;
    onStateChanged?.call();
  }

  Future<void> cancelAll() =>
      stop(clearQueue: true, closePersistentSession: true);

  Future<void> retryLast({
    KoshiraVoiceSettings? overrideSettings,
    String? overrideGeminiKey,
  }) async {
    final prev = _lastRequest;
    if (prev == null) return;
    clearError();
    await play(
      prev.text,
      overrideSettings ?? prev.settings,
      geminiApiKey: overrideGeminiKey ?? prev.geminiApiKey,
      sourceTag: prev.sourceTag,
    );
  }

  Future<void> _drainQueue() async {
    if (_isProcessing) return;
    _isProcessing = true;
    try {
      while (_queue.isNotEmpty) {
        final req = _queue.removeFirst();
        _lastRequest = req;
        _lastSpokenText = req.text;
        _usedFallbackOnLastSpeech = false;
        final myGen = ++_generation;
        _lastError = null;
        _isPaused = false;
        _isSpeaking = true;
        onStateChanged?.call();

        if (req.settings.voiceType.isGeminiLive) {
          final liveOk = await _speakWithGeminiLive(req, myGen);
          if (!liveOk && _generation == myGen) {
            // Automatic graceful fallback to Device Voice on HTTP 429 / connection error
            await _speakWithDeviceVoice(req, myGen, isFallback: true);
          }
        } else {
          await _speakWithDeviceVoice(req, myGen, isFallback: false);
        }

        if (_generation == myGen) {
          _isSpeaking = false;
          onStateChanged?.call();
        }
      }
    } finally {
      _isProcessing = false;
      _isSpeaking = false;
      onStateChanged?.call();
    }
  }

  Future<bool> _speakWithGeminiLive(SpeechRequest req, int myGen) async {
    _activeVoiceLabel = 'Gemini Live (${req.settings.voiceChoice.label})';
    _lastDiagnostic = geminiLive.isReady
        ? 'Streaming via warm Gemini Live session...'
        : 'Connecting to Gemini Multimodal Live API...';
    onStateChanged?.call();

    final res = await geminiLive.synthesizeSpeechTurn(
      apiKey: req.geminiApiKey,
      textToSpeak: req.text,
      voiceChoice: req.settings.voiceChoice,
      isCancelled: () => _generation != myGen,
    );

    if (_generation != myGen) {
      _deleteTempWav(res.audioWavPath);
      return true;
    }

    if (res.success && res.audioWavPath != null) {
      _lastUsedEngine = 'Gemini Multimodal Live API (24 kHz)';
      _lastDiagnostic = 'Spoken via Gemini Live WebSocket';
      onStateChanged?.call();
      final played = await DeviceBridge.playWavFile(res.audioWavPath!);
      _deleteTempWav(res.audioWavPath);
      return played || _generation != myGen;
    }

    // Surface a clean, secret-masked notice before automatically falling back to Device Voice
    final safeMsg = GeminiLiveService.sanitizeErrorMessage(
      res.error ??
          'Gemini Live unavailable. Automatically switched to Device Voice.',
      apiKey: req.geminiApiKey,
    );
    _lastError = SpeechErrorState(
      message: safeMsg,
      failedText: req.text,
      voiceType: KoshiraVoiceType.geminiLiveByok,
      occurredAt: DateTime.now(),
    );
    _lastDiagnostic = safeMsg;
    onStateChanged?.call();
    return false;
  }

  void _deleteTempWav(String? path) {
    if (path == null || path.isEmpty) return;
    try {
      final f = File(path);
      if (f.existsSync()) f.deleteSync();
    } catch (_) {}
  }

  Future<void> _speakWithDeviceVoice(
    SpeechRequest req,
    int myGen, {
    required bool isFallback,
  }) async {
    _usedFallbackOnLastSpeech = isFallback;
    _lastUsedEngine = isFallback
        ? 'Device Voice (Auto Fallback from Gemini Live)'
        : 'Device Voice (OS Natural)';
    await _ensureDeviceTtsInitialized();
    if (_generation != myGen) return;

    try {
      await _deviceTts.stop();
      final choice = req.settings.voiceChoice;
      await _deviceTts.setSpeechRate(req.settings.speechRate.clamp(0.35, 0.65));
      await _deviceTts.setPitch(
        choice == KoshiraVoiceChoice.bestFemale ? 1.03 : 0.94,
      );
      await _deviceTts.setVolume(1.0);

      final picked = pickBestVoice(_cachedDeviceVoices, choice);
      if (picked != null) {
        _activeVoiceLabel = picked['name']!;
        await _deviceTts.setVoice(picked);
      } else {
        _activeVoiceLabel = choice.label;
      }

      if (!isFallback) {
        _lastDiagnostic = 'Device OS Natural Voice: $_activeVoiceLabel';
      }
      if (_generation != myGen) return;

      _deviceSpeechCompleter = Completer<void>();
      final speakResult = await _deviceTts.speak(req.text);
      if (speakResult != null && _deviceSpeechCompleter != null) {
        await _deviceSpeechCompleter!.future.timeout(
          Duration(seconds: (req.text.length ~/ 10).clamp(4, 90)),
          onTimeout: () {},
        );
      }
    } on MissingPluginException {
      // Safe no-op in headless unit tests
    } catch (e) {
      if (_generation == myGen) {
        _lastError = SpeechErrorState(
          message: 'Device Voice error: $e',
          failedText: req.text,
          voiceType: KoshiraVoiceType.deviceVoice,
          occurredAt: DateTime.now(),
        );
      }
    } finally {
      _deviceSpeechCompleter = null;
    }
  }

  Future<void> dispose() async {
    await cancelAll();
  }
}
