import 'dart:async';
import 'dart:collection';
import 'package:flutter/services.dart';
import 'package:flutter_tts/flutter_tts.dart';
import '../models/models.dart';
import 'device_bridge.dart';
import 'kokoro_tts_service.dart';

class SpeechRequest {
  final String text;
  final KoshiraVoiceSettings settings;
  final String sourceTag;

  const SpeechRequest({
    required this.text,
    required this.settings,
    this.sourceTag = 'general',
  });
}

/// Centralized single-speaker Speech Manager for Koshira v5.0:
/// - **Option 1 (Default):** OS / NPU Device Voice (`flutter_tts`) selecting the
///   highest-quality installed natural/enhanced voice on Android & Windows SAPI.
/// - **Option 2 (On-Demand Studio Voice — Kokoro):** Preloaded 2-voice Kokoro
///   ONNX engine (`af_heart` Female / `am_michael` Male) kept warm in a dedicated
///   worker isolate for instant zero-delay playback.
/// - **STRICT ZERO FALLBACK:** When Kokoro is selected, ONLY Kokoro speaks —
///   never silently falls back to `flutter_tts` or another voice engine.
class SpeechManager {
  final FlutterTts _deviceTts = FlutterTts();
  final KokoroTtsService kokoro;
  final Future<void> Function(String wavPath)? audioPlayerOverride;
  final VoidCallback? audioStopOverride;

  SpeechManager({
    KokoroTtsService? kokoro,
    this.audioPlayerOverride,
    this.audioStopOverride,
  }) : kokoro = kokoro ?? KokoroTtsService() {
    this.kokoro.onStateChanged = () => onStateChanged?.call();
  }

  final Queue<SpeechRequest> _queue = Queue<SpeechRequest>();
  bool _deviceTtsInitialized = false;
  bool _isProcessing = false;
  bool _isSpeaking = false;
  bool _isPaused = false;
  bool _isLifecycleMuted = false;

  /// Monotonic cancellation token incremented synchronously on every [stop],
  /// [cancelAll], or new [play] invocation. Any in-flight isolate synthesis
  /// or audio playback whose epoch differs from [_speechEpoch] is discarded.
  int _speechEpoch = 0;

  String _activeVoiceLabel = 'OS / Device Voice';
  String _lastUsedEngine = 'OS / Device Voice';
  String _lastDiagnostic = 'Ready · OS / Device Voice';
  String _lastSpokenText = '';
  bool _deviceTtsInvokedOnLastSpeech = false;
  List<Map<String, String>> _cachedDeviceVoices = [];
  SpeechErrorState? _lastError;
  SpeechRequest? _lastRequest;
  Completer<void>? _deviceSpeechCompleter;

  VoidCallback? onStateChanged;

  bool get isSpeaking => _isSpeaking;
  bool get isPaused => _isPaused;
  bool get isLifecycleMuted => _isLifecycleMuted;
  int get speechEpoch => _speechEpoch;
  int get queuedCount => _queue.length;
  String get activeVoiceLabel => _activeVoiceLabel;
  String get lastUsedEngine => _lastUsedEngine;
  String get lastDiagnostic => _lastDiagnostic;
  String get lastSpokenText => _lastSpokenText;
  bool get deviceTtsInvokedOnLastSpeech => _deviceTtsInvokedOnLastSpeech;
  SpeechErrorState? get lastError => _lastError;
  KokoroReadinessState get kokoroReadiness => kokoro.readiness;
  double get kokoroDownloadProgress => kokoro.downloadProgress;
  String get kokoroStatusDetail => kokoro.statusDetail;
  String get kokoroBackendLabel => kokoro.activeBackendLabel;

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
    'female',
    'zira',
    'hazel',
    'susan',
    'libby',
    'sonia',
    'michelle',
    'en-us-x-sfg',
    'en-us-x-tpf',
    'en-us-x-iob',
    'en-us-x-iog',
  ];

  static const _maleNames = [
    'andrew',
    'guy',
    'brian',
    'christopher',
    'eric',
    'roger',
    'ryan',
    'daniel',
    'alex',
    'aaron',
    'arthur',
    'oliver',
    'male',
    'david',
    'mark',
    'george',
    'en-us-x-iom',
    'en-us-x-iol',
    'en-us-x-tpd',
  ];

  static int scoreVoice({
    required String name,
    required String locale,
    required KoshiraVoiceChoice choice,
  }) {
    final lowerName = name.toLowerCase();
    final lowerLoc = locale.toLowerCase();
    int score = 0;

    if (lowerLoc.startsWith('en-us') || lowerLoc.startsWith('en_us')) {
      score += 40;
    } else if (lowerLoc.startsWith('en')) {
      score += 25;
    } else {
      return -100;
    }

    if (lowerName.contains('neural') ||
        lowerName.contains('natural') ||
        lowerName.contains('online') ||
        lowerName.contains('premium') ||
        lowerName.contains('enhanced') ||
        lowerName.contains('studio') ||
        lowerName.contains('wavenet') ||
        lowerName.contains('siri')) {
      score += 55;
    }
    if (lowerName.contains('compact') || lowerName.contains('espeak')) {
      score -= 30;
    }

    final targets =
        choice == KoshiraVoiceChoice.bestFemale ? _femaleNames : _maleNames;
    final opposites =
        choice == KoshiraVoiceChoice.bestFemale ? _maleNames : _femaleNames;
    if (targets.any((k) => lowerName.contains(k))) score += 45;
    if (opposites.any((k) => lowerName.contains(k))) score -= 35;

    return score;
  }

  static Map<String, String>? pickBestVoice(
    List<Map<String, String>> voices,
    KoshiraVoiceChoice choice,
  ) {
    Map<String, String>? best;
    int bestScore = -999;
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

  /// Preloads & warms up the Kokoro isolate on startup when the user selected
  /// Kokoro Studio Voice and has it downloaded. Releases Kokoro memory cleanly
  /// if Device Voice is selected instead.
  Future<bool> syncKokoroPreload(KoshiraVoiceSettings settings) async {
    await kokoro.checkInstalled();
    if (!settings.voiceType.isKokoro) {
      if (kokoro.isEngineLoaded) {
        await kokoro.releaseEngine(keepDiskCache: true);
      }
      return false;
    }
    if (!kokoro.isDownloaded) return false;
    final ok = await kokoro.preload(
      voiceType: settings.voiceType,
      warmCommonCues: true,
    );
    if (ok) {
      _lastUsedEngine = 'Kokoro Studio (${settings.voiceType.label})';
      _lastDiagnostic = kokoro.statusDetail;
      onStateChanged?.call();
    }
    return ok;
  }

  /// Immediately stops all speech (FlutterTts + WAV audio player) whenever
  /// Koshira is minimized, paused, inactive, hidden, or detached.
  Future<void> setLifecycleMuted(bool muted) async {
    _isLifecycleMuted = muted;
    if (muted) {
      await stop(clearQueue: true);
    }
  }

  Future<void> play(
    String text,
    KoshiraVoiceSettings settings, {
    String sourceTag = 'direct',
  }) async {
    if (_isLifecycleMuted) return;
    final cleaned = cleanForSpeech(text);
    if (cleaned.isEmpty) return;

    await stop(clearQueue: true);
    _queue.add(
      SpeechRequest(
        text: cleaned,
        settings: settings,
        sourceTag: sourceTag,
      ),
    );
    await _drainQueue();
  }

  Future<void> enqueue(
    String text,
    KoshiraVoiceSettings settings, {
    String sourceTag = 'queued',
  }) async {
    if (_isLifecycleMuted) return;
    final cleaned = cleanForSpeech(text);
    if (cleaned.isEmpty) return;

    _queue.add(
      SpeechRequest(
        text: cleaned,
        settings: settings,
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

  Future<void> stop({bool clearQueue = true}) async {
    // Synchronously invalidate all in-flight synthesis & playback before awaiting IO.
    _speechEpoch++;
    _isPaused = false;
    _isSpeaking = false;
    if (clearQueue) _queue.clear();
    if (_deviceSpeechCompleter != null && !_deviceSpeechCompleter!.isCompleted) {
      _deviceSpeechCompleter!.complete();
    }
    audioStopOverride?.call();
    onStateChanged?.call();

    await DeviceBridge.stopWavFile();
    try {
      await _deviceTts.stop();
    } catch (_) {}
    onStateChanged?.call();
  }

  Future<void> cancelAll() => stop(clearQueue: true);

  Future<void> retryLast({KoshiraVoiceSettings? overrideSettings}) async {
    final prev = _lastRequest;
    if (prev == null) return;
    clearError();
    await play(
      prev.text,
      overrideSettings ?? prev.settings,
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
        _deviceTtsInvokedOnLastSpeech = false;
        final myEpoch = ++_speechEpoch;
        _lastError = null;
        _isPaused = false;
        _isSpeaking = true;
        onStateChanged?.call();

        if (req.settings.voiceType.isKokoro) {
          // STRICT ZERO FALLBACK: Kokoro ONLY — never calls _speakWithDeviceVoice!
          await _speakWithKokoroOnly(req, myEpoch);
        } else {
          await _speakWithDeviceVoice(req, myEpoch);
        }

        if (_speechEpoch == myEpoch) {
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

  /// Speaks strictly with Kokoro Studio Voice (`af_heart` or `am_michael`)
  /// using parallel sentence-level streaming for multi-sentence text (e.g.,
  /// Morning Briefings): plays sentence `i` immediately while sentence `i+1`
  /// synthesizes in parallel. NEVER falls back to `flutter_tts` or OS voice.
  /// Strictly enforces [myEpoch] against [_speechEpoch] before every playback
  /// and prefetch so cancelled in-flight synthesis never leaks audio.
  Future<void> _speakWithKokoroOnly(SpeechRequest req, int myEpoch) async {
    final voiceType = req.settings.voiceType;
    _activeVoiceLabel = voiceType.label;
    _lastUsedEngine = 'Kokoro Studio (${voiceType.label})';
    _lastDiagnostic = 'Synthesizing with Kokoro (${kokoro.activeBackendLabel})...';
    onStateChanged?.call();

    // Map flutter_tts speechRate (0.35..0.65, default 0.48) -> Kokoro speed (~0.8..1.3, default 1.0)
    final kokoroSpeed = (req.settings.speechRate / 0.48).clamp(0.75, 1.35);
    final sentences = KokoroTtsService.splitIntoSentences(req.text);
    if (sentences.isEmpty || _speechEpoch != myEpoch) return;

    Future<KokoroSynthesisResult> nextFuture = kokoro.synthesizeToWav(
      text: sentences.first,
      voiceType: voiceType,
      speed: kokoroSpeed,
      epoch: myEpoch,
      isCancelled: () => _speechEpoch != myEpoch,
    );

    for (int i = 0; i < sentences.length; i++) {
      final res = await nextFuture;
      if (_speechEpoch != myEpoch ||
          (res.epoch != null && res.epoch != _speechEpoch)) {
        return;
      }

      if (!res.success || res.wavPath == null) {
        // NO SILENT FALLBACK: surface clear error so user can download or retry Kokoro
        _lastError = SpeechErrorState(
          message: res.error ??
              'Kokoro Studio Voice could not speak. Tap Retry or download the Studio Voice pack in Settings → Voice.',
          failedText: req.text,
          voiceType: voiceType,
          occurredAt: DateTime.now(),
        );
        _lastDiagnostic = _lastError!.message;
        onStateChanged?.call();
        return;
      }

      // Kick off synthesis of sentence i+1 in parallel while sentence i plays!
      if (i + 1 < sentences.length && _speechEpoch == myEpoch) {
        nextFuture = kokoro.synthesizeToWav(
          text: sentences[i + 1],
          voiceType: voiceType,
          speed: kokoroSpeed,
          epoch: myEpoch,
          isCancelled: () => _speechEpoch != myEpoch,
        );
      }

      if (_speechEpoch != myEpoch) return;

      final streamNote = sentences.length > 1
          ? ' · Stream ${i + 1}/${sentences.length}'
          : '';
      _lastDiagnostic = res.fromCache
          ? 'Kokoro (${kokoro.activeBackendLabel}) · Instant cache (${res.synthesisMs}ms)$streamNote'
          : 'Kokoro (${kokoro.activeBackendLabel}) · ${res.synthesisMs}ms$streamNote';
      onStateChanged?.call();

      if (audioPlayerOverride != null) {
        await audioPlayerOverride!(res.wavPath!);
      } else {
        await DeviceBridge.playWavFile(res.wavPath!);
      }
      if (_speechEpoch != myEpoch) return;
    }
  }

  Future<void> _speakWithDeviceVoice(SpeechRequest req, int myEpoch) async {
    _deviceTtsInvokedOnLastSpeech = true;
    _lastUsedEngine = 'OS / Device Voice';
    await _ensureDeviceTtsInitialized();
    if (_speechEpoch != myEpoch) return;

    try {
      await _deviceTts.stop();
      if (_speechEpoch != myEpoch) return;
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

      _lastDiagnostic = 'OS / Device Voice: $_activeVoiceLabel';
      if (_speechEpoch != myEpoch) return;

      _deviceSpeechCompleter = Completer<void>();
      final speakResult = await _deviceTts.speak(req.text);
      if (_speechEpoch != myEpoch) {
        try {
          await _deviceTts.stop();
        } catch (_) {}
        return;
      }
      if (speakResult != null && _deviceSpeechCompleter != null) {
        await _deviceSpeechCompleter!.future.timeout(
          Duration(seconds: (req.text.length ~/ 10).clamp(4, 90)),
          onTimeout: () {},
        );
      }
    } on MissingPluginException {
      // Safe no-op in headless unit tests
    } catch (e) {
      if (_speechEpoch == myEpoch) {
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
    await kokoro.dispose();
  }
}
