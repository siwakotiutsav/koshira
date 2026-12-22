import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import '../models/models.dart';
import 'device_bridge.dart';
import 'mic_capture.dart';

enum GeminiLiveSessionState {
  disconnected,
  connecting,
  ready,
}

class GeminiLiveResponse {
  final bool success;
  final String transcript;
  final String? audioWavPath;
  final bool isQuotaExceeded;
  final int? closeCode;
  final String? closeReason;
  final String? rawErrorFrame;
  final String? error;

  const GeminiLiveResponse({
    required this.success,
    this.transcript = '',
    this.audioWavPath,
    this.isQuotaExceeded = false,
    this.closeCode,
    this.closeReason,
    this.rawErrorFrame,
    this.error,
  });
}

class _ActiveLiveTurn {
  final BytesBuilder audioBytes = BytesBuilder(copy: false);
  final StringBuffer textBuf = StringBuffer();
  final Completer<void> firstAudioGate = Completer<void>();
  final Completer<void> turnCompleteGate = Completer<void>();
  final bool Function()? isCancelled;

  bool receivedFirstAudio = false;
  bool receivedTurnComplete = false;
  String? rawErrorFrame;

  _ActiveLiveTurn({this.isCancelled});

  void completeFirstAudio() {
    receivedFirstAudio = true;
    if (!firstAudioGate.isCompleted) firstAudioGate.complete();
  }

  void completeTurn() {
    if (!firstAudioGate.isCompleted) firstAudioGate.complete();
    if (!turnCompleteGate.isCompleted) turnCompleteGate.complete();
  }

  void fail(Object err) {
    if (!firstAudioGate.isCompleted) firstAudioGate.completeError(err);
    if (!turnCompleteGate.isCompleted) turnCompleteGate.completeError(err);
  }
}

/// Managed / Singleton Gemini Multimodal Live API WebSocket session (BYOK).
///
/// - Pre-warms `wss://` and completes the `setup` (`models/gemini-live-1`,
///   `responseModalities: ["AUDIO"]`) / `setupComplete` handshake ONCE while
///   Koshira is active in the foreground (only when a valid API key is saved
///   and at least one speech toggle is enabled).
/// - Reuses the open WebSocket across utterances (Preview Voice, Morning
///   Briefing, Focus/Research prompts) for near-instant speech start.
/// - Automatically resets to [GeminiLiveSessionState.disconnected] on socket
///   close/error and reconnects transparently on the next resume or speech call.
/// - Enforces a short first-audio timeout (~2s) so cold sockets or HTTP 429
///   fall back cleanly to Device Voice without hanging the UI.
/// - Closes immediately when the app is paused, inactive, hidden, or detached.
class GeminiLiveService {
  static const String defaultLiveModel = 'gemini-live-1';
  static const Duration defaultFirstAudioTimeout = Duration(milliseconds: 2000);
  static const String _wsHost = 'generativelanguage.googleapis.com';
  static const String _wsPath =
      '/ws/google.ai.generativelanguage.v1beta.GenerativeService.BidiGenerateContent';

  static const String _defaultVoiceSystemInstruction =
      'You are Koshira\'s productivity voice. Read the provided message naturally, clearly, and concisely without adding extra commentary.';

  /// Shared application-wide managed session singleton.
  static final GeminiLiveService shared = GeminiLiveService();

  /// Optional test hook to override WebSocket creation.
  final Future<WebSocket> Function(Uri uri) _socketConnector;
  final Duration firstAudioTimeout;

  GeminiLiveService({
    Future<WebSocket> Function(Uri uri)? socketConnector,
    this.firstAudioTimeout = defaultFirstAudioTimeout,
  }) : _socketConnector =
            socketConnector ?? ((uri) => WebSocket.connect(uri.toString()));

  /// Sanitizes a user-supplied Gemini API key on save and before connecting:
  /// trims whitespace/quotes/newlines and strips any trailing `#` or accidental
  /// URL fragments.
  static String sanitizeApiKey(String raw) {
    var cleaned = raw.trim();
    if (cleaned.isEmpty) return '';
    final hashIdx = cleaned.indexOf('#');
    if (hashIdx >= 0) {
      cleaned = cleaned.substring(0, hashIdx);
    }
    cleaned = cleaned
        .replaceAll('"', '')
        .replaceAll("'", '')
        .replaceAll(RegExp(r'\s+'), '')
        .trim();
    return cleaned;
  }

  /// Masks an API key as `...XXXX` so raw credentials are never shown in UI
  /// banners, SnackBars, or error logs.
  static String maskApiKey(String raw) {
    final clean = sanitizeApiKey(raw);
    if (clean.isEmpty) return '';
    if (clean.length <= 4) return '****';
    return '...${clean.substring(clean.length - 4)}';
  }

  /// Replaces any raw API key or `key=...` query param inside error messages
  /// with its masked suffix (`...XXXX`).
  static String sanitizeErrorMessage(String message, {String apiKey = ''}) {
    var out = message;
    final clean = sanitizeApiKey(apiKey);
    if (clean.isNotEmpty) {
      final masked = maskApiKey(clean);
      out = out.replaceAll(clean, masked);
      out = out.replaceAll(Uri.encodeQueryComponent(clean), masked);
    }
    out = out.replaceAllMapped(
      RegExp(r'([?&]key=)([^&\s\x27"#)]+)'),
      (m) => '${m.group(1)}${maskApiKey(m.group(2) ?? '')}',
    );
    out = out.replaceAllMapped(
      RegExp(r'AIza[0-9A-Za-z_\-]{12,}'),
      (m) => maskApiKey(m.group(0) ?? ''),
    );
    return out;
  }

  /// Builds the exact official Gemini Live WebSocket URI:
  /// `wss://generativelanguage.googleapis.com/ws/google.ai.generativelanguage.v1beta.GenerativeService.BidiGenerateContent?key=<CLEAN_KEY>`
  /// Never emits `https://`, never emits `:0`, and strips any `#` fragment.
  static Uri buildWebSocketUri(String rawApiKey) {
    final cleanKey = sanitizeApiKey(rawApiKey);
    return Uri(
      scheme: 'wss',
      host: _wsHost,
      path: _wsPath,
      queryParameters: {'key': cleanKey},
    );
  }

  /// Builds the initial `BidiGenerateContent` setup frame with:
  /// - `"model": "models/gemini-live-1"` (by default)
  /// - `"generationConfig": { "responseModalities": ["AUDIO"], ... }`
  static Map<String, dynamic> buildSetupPayload({
    String model = defaultLiveModel,
    required KoshiraVoiceChoice voiceChoice,
    required String systemInstruction,
  }) {
    final normalizedModel =
        model.startsWith('models/') ? model : 'models/$model';
    final voiceName =
        voiceChoice == KoshiraVoiceChoice.bestMale ? 'Charon' : 'Aoede';
    return {
      'setup': {
        'model': normalizedModel,
        'generationConfig': {
          'responseModalities': ['AUDIO'],
          'speechConfig': {
            'voiceConfig': {
              'prebuiltVoiceConfig': {'voiceName': voiceName},
            },
          },
        },
        'systemInstruction': {
          'parts': [
            {'text': systemInstruction},
          ],
        },
      },
    };
  }

  static String formatDiagnosticDetail({
    required String stage,
    int? closeCode,
    String? closeReason,
    String? rawErrorFrame,
    bool receivedSetupComplete = false,
    bool receivedTurnComplete = false,
    String apiKey = '',
  }) {
    final parts = <String>[];
    if (closeCode != null) {
      parts.add('closeCode=$closeCode');
    }
    if (closeReason != null && closeReason.trim().isNotEmpty) {
      parts.add(
        'closeReason="${sanitizeErrorMessage(closeReason.trim(), apiKey: apiKey)}"',
      );
    }
    if (rawErrorFrame != null && rawErrorFrame.trim().isNotEmpty) {
      final cleanedFrame = sanitizeErrorMessage(
        rawErrorFrame.trim(),
        apiKey: apiKey,
      );
      final compact = cleanedFrame.length > 320
          ? '${cleanedFrame.substring(0, 320)}...'
          : cleanedFrame;
      parts.add('errorFrame=$compact');
    }
    if (parts.isEmpty) {
      parts.add(
        'setupComplete=$receivedSetupComplete, turnComplete=$receivedTurnComplete',
      );
    }
    return 'Gemini Live $stage (${parts.join(' · ')}). Automatically using Device Voice.';
  }

  final MicCaptureService _mic = MicCaptureService();

  GeminiLiveSessionState _sessionState = GeminiLiveSessionState.disconnected;
  WebSocket? _activeSocket;
  StreamSubscription<dynamic>? _socketSub;
  StreamSubscription<MicAudioFrame>? _micSub;
  Completer<bool>? _connectInFlight;
  Completer<void>? _setupGate;
  _ActiveLiveTurn? _activeTurn;
  int _sessionGeneration = 0;

  String _connectedKey = '';
  KoshiraVoiceChoice? _connectedVoiceChoice;
  String _connectedModel = '';
  bool _receivedSetupComplete = false;
  int? _lastCloseCode;
  String? _lastCloseReason;
  String? _lastRawErrorFrame;
  String? _lastConnectError;

  GeminiLiveSessionState get sessionState => _sessionState;
  bool get isReady =>
      _sessionState == GeminiLiveSessionState.ready &&
      _activeSocket != null &&
      _activeSocket!.readyState == WebSocket.open;
  bool get isSessionActive => _sessionState != GeminiLiveSessionState.disconnected;
  int? get lastCloseCode => _lastCloseCode;
  String? get lastCloseReason => _lastCloseReason;
  String? get lastRawErrorFrame => _lastRawErrorFrame;

  /// Wraps raw 24 kHz 16-bit mono little-endian PCM bytes from Gemini Live into
  /// a valid RIFF WAVE buffer for native playback via [DeviceBridge.playWavFile].
  static Uint8List wrapPcm16AsWav(
    Uint8List pcmBytes, {
    int sampleRate = 24000,
    int channels = 1,
    int bitsPerSample = 16,
  }) {
    final byteRate = sampleRate * channels * (bitsPerSample ~/ 8);
    final blockAlign = channels * (bitsPerSample ~/ 8);
    final dataSize = pcmBytes.length;
    final header = ByteData(44);
    header.setUint32(0, 0x52494646, Endian.big); // "RIFF"
    header.setUint32(4, 36 + dataSize, Endian.little);
    header.setUint32(8, 0x57415645, Endian.big); // "WAVE"
    header.setUint32(12, 0x666D7420, Endian.big); // "fmt "
    header.setUint32(16, 16, Endian.little);
    header.setUint16(20, 1, Endian.little);
    header.setUint16(22, channels, Endian.little);
    header.setUint32(24, sampleRate, Endian.little);
    header.setUint32(28, byteRate, Endian.little);
    header.setUint16(32, blockAlign, Endian.little);
    header.setUint16(34, bitsPerSample, Endian.little);
    header.setUint32(36, 0x64617461, Endian.big); // "data"
    header.setUint32(40, dataSize, Endian.little);

    final out = Uint8List(44 + dataSize);
    out.setRange(0, 44, header.buffer.asUint8List());
    out.setRange(44, 44 + dataSize, pcmBytes);
    return out;
  }

  static Uint8List float32ToPcm16Bytes(Float32List samples) {
    final out = Uint8List(samples.length * 2);
    final bd = ByteData.sublistView(out);
    for (int i = 0; i < samples.length; i++) {
      final v = (samples[i].clamp(-1.0, 1.0) * 32767.0).round();
      bd.setInt16(i * 2, v, Endian.little);
    }
    return out;
  }

  static String _decodeRawFrame(dynamic raw) {
    if (raw is String) return raw;
    if (raw is List<int>) return utf8.decode(raw, allowMalformed: true);
    return '$raw';
  }

  /// Pre-warms and maintains a single persistent `wss://` session (completing
  /// `setup` -> `setupComplete`) so speech calls start almost instantaneously.
  /// Deduplicates concurrent calls and transparently reconnects if disconnected
  /// or if the API key / voice / model changed.
  Future<bool> prewarm({
    required String apiKey,
    required KoshiraVoiceChoice voiceChoice,
    String model = defaultLiveModel,
    String systemInstruction = _defaultVoiceSystemInstruction,
  }) async {
    final cleanKey = sanitizeApiKey(apiKey);
    if (cleanKey.isEmpty) {
      await closeSession();
      return false;
    }

    final normalizedModel =
        model.startsWith('models/') ? model : 'models/$model';

    // Already warm and matching current configuration -> instant reuse!
    if (isReady &&
        _connectedKey == cleanKey &&
        _connectedVoiceChoice == voiceChoice &&
        _connectedModel == normalizedModel) {
      return true;
    }

    // If a connect for the same config is already in flight, share it.
    if (_connectInFlight != null &&
        !_connectInFlight!.isCompleted &&
        _connectedKey == cleanKey &&
        _connectedVoiceChoice == voiceChoice &&
        _connectedModel == normalizedModel) {
      return _connectInFlight!.future;
    }

    // Configuration changed or stale socket -> reset cleanly before connecting.
    await closeSession();

    final myGen = ++_sessionGeneration;
    final inFlight = Completer<bool>();
    _connectInFlight = inFlight;
    _sessionState = GeminiLiveSessionState.connecting;
    _connectedKey = cleanKey;
    _connectedVoiceChoice = voiceChoice;
    _connectedModel = normalizedModel;
    _receivedSetupComplete = false;
    _lastCloseCode = null;
    _lastCloseReason = null;
    _lastRawErrorFrame = null;
    _lastConnectError = null;

    try {
      final wsUri = buildWebSocketUri(cleanKey);
      final ws = await _socketConnector(wsUri).timeout(
        const Duration(seconds: 8),
      );
      if (myGen != _sessionGeneration) {
        try {
          await ws.close();
        } catch (_) {}
        if (!inFlight.isCompleted) inFlight.complete(false);
        return false;
      }

      _activeSocket = ws;
      final setupGate = Completer<void>();
      _setupGate = setupGate;

      _socketSub = ws.listen(
        (dynamic raw) => _handleIncomingFrame(raw, cleanKey, myGen),
        onError: (Object err) => _handleSocketError(err, cleanKey, myGen),
        onDone: () => _handleSocketClosed(ws, cleanKey, myGen),
      );

      // Send initial setup payload (`models/gemini-live-1` + AUDIO modality)
      final setupPayload = buildSetupPayload(
        model: normalizedModel,
        voiceChoice: voiceChoice,
        systemInstruction: systemInstruction,
      );
      ws.add(jsonEncode(setupPayload));

      // Strictly wait for setupComplete before marking session ready
      await setupGate.future.timeout(const Duration(seconds: 8));
      if (myGen != _sessionGeneration) {
        if (!inFlight.isCompleted) inFlight.complete(false);
        return false;
      }

      if (!_receivedSetupComplete || _lastRawErrorFrame != null) {
        if (_lastCloseCode == null) {
          try {
            await ws.done.timeout(const Duration(milliseconds: 120));
          } catch (_) {}
        }
        _lastCloseCode ??= ws.closeCode;
        _lastCloseReason ??= ws.closeReason;
        _lastConnectError = formatDiagnosticDetail(
          stage: 'setup failed',
          closeCode: _lastCloseCode,
          closeReason: _lastCloseReason,
          rawErrorFrame: _lastRawErrorFrame,
          receivedSetupComplete: _receivedSetupComplete,
          receivedTurnComplete: false,
          apiKey: cleanKey,
        );
        debugPrint('[GeminiLive] Prewarm/setup failed: $_lastConnectError');
        await _teardownSocketOnly();
        if (!inFlight.isCompleted) inFlight.complete(false);
        return false;
      }

      _sessionState = GeminiLiveSessionState.ready;
      debugPrint(
        '[GeminiLive] Persistent session ready ($normalizedModel, ${voiceChoice.label})',
      );
      if (!inFlight.isCompleted) inFlight.complete(true);
      return true;
    } on WebSocketException catch (e) {
      final safeMsg = sanitizeErrorMessage(e.message, apiKey: cleanKey);
      final is429 =
          safeMsg.contains('429') || safeMsg.toLowerCase().contains('quota');
      _lastConnectError = is429
          ? 'Gemini Free Tier rate limit reached (HTTP 429). Automatically using Device Voice.'
          : 'Gemini Live connection failed ($safeMsg). Automatically using Device Voice.';
      debugPrint('[GeminiLive] WebSocketException: $safeMsg');
      await _teardownSocketOnly();
      if (!inFlight.isCompleted) inFlight.complete(false);
      return false;
    } on TimeoutException {
      _lastConnectError = formatDiagnosticDetail(
        stage: 'timed out waiting for setupComplete',
        closeCode: _lastCloseCode,
        closeReason: _lastCloseReason,
        rawErrorFrame: _lastRawErrorFrame,
        receivedSetupComplete: _receivedSetupComplete,
        receivedTurnComplete: false,
        apiKey: cleanKey,
      );
      debugPrint('[GeminiLive] $_lastConnectError');
      await _teardownSocketOnly();
      if (!inFlight.isCompleted) inFlight.complete(false);
      return false;
    } catch (e) {
      final safeErr = sanitizeErrorMessage('$e', apiKey: cleanKey);
      final is429 =
          safeErr.contains('429') || safeErr.toLowerCase().contains('quota');
      _lastConnectError = is429
          ? 'Gemini Free Tier rate limit reached (HTTP 429). Automatically using Device Voice.'
          : 'Gemini Live unavailable ($safeErr). Automatically using Device Voice.';
      debugPrint('[GeminiLive] Connect error: $safeErr');
      await _teardownSocketOnly();
      if (!inFlight.isCompleted) inFlight.complete(false);
      return false;
    } finally {
      if (identical(_connectInFlight, inFlight)) {
        _connectInFlight = null;
      }
    }
  }

  void _handleIncomingFrame(dynamic raw, String cleanKey, int gen) {
    if (gen != _sessionGeneration) return;
    final rawStr = _decodeRawFrame(raw);
    try {
      final decoded = jsonDecode(rawStr);
      if (decoded is! Map<String, dynamic>) {
        _lastRawErrorFrame ??= sanitizeErrorMessage(rawStr, apiKey: cleanKey);
        _activeTurn?.rawErrorFrame ??= _lastRawErrorFrame;
        return;
      }

      if (decoded.containsKey('error') || decoded.containsKey('goAway')) {
        final safe = sanitizeErrorMessage(rawStr, apiKey: cleanKey);
        _lastRawErrorFrame = safe;
        debugPrint('[GeminiLive] Received error frame: $safe');
        if (_setupGate != null && !_setupGate!.isCompleted) {
          _setupGate!.complete();
        }
        if (_activeTurn != null) {
          _activeTurn!.rawErrorFrame = safe;
          _activeTurn!.completeTurn();
        }
        return;
      }

      if (decoded.containsKey('setupComplete') ||
          decoded.containsKey('setup_complete')) {
        _receivedSetupComplete = true;
        if (_setupGate != null && !_setupGate!.isCompleted) {
          _setupGate!.complete();
        }
        return;
      }

      final turn = _activeTurn;
      if (turn == null) return;
      if (turn.isCancelled?.call() == true) {
        turn.completeTurn();
        return;
      }

      final serverContent =
          (decoded['serverContent'] ?? decoded['server_content'])
              as Map<String, dynamic>?;
      if (serverContent != null) {
        final modelTurn =
            (serverContent['modelTurn'] ?? serverContent['model_turn'])
                as Map<String, dynamic>?;
        final parts = modelTurn?['parts'] as List<dynamic>? ?? const [];
        for (final p in parts.whereType<Map<String, dynamic>>()) {
          final t = p['text'] as String?;
          if (t != null && t.isNotEmpty) turn.textBuf.write(t);
          final inline =
              (p['inlineData'] ?? p['inline_data']) as Map<String, dynamic>?;
          final b64 = inline?['data'] as String?;
          if (b64 != null && b64.isNotEmpty) {
            final bytes = base64Decode(b64);
            if (bytes.isNotEmpty) {
              turn.audioBytes.add(bytes);
              if (!turn.receivedFirstAudio) {
                turn.completeFirstAudio();
              }
            }
          }
        }
        if (serverContent['turnComplete'] == true ||
            serverContent['turn_complete'] == true) {
          turn.receivedTurnComplete = true;
          turn.completeTurn();
        }
      } else if (!decoded.containsKey('usageMetadata') &&
          !decoded.containsKey('usage_metadata')) {
        final safe = sanitizeErrorMessage(rawStr, apiKey: cleanKey);
        _lastRawErrorFrame ??= safe;
        turn.rawErrorFrame ??= safe;
      }
    } catch (_) {
      final safe = sanitizeErrorMessage(rawStr, apiKey: cleanKey);
      _lastRawErrorFrame ??= safe;
      _activeTurn?.rawErrorFrame ??= safe;
    }
  }

  void _handleSocketError(Object err, String cleanKey, int gen) {
    if (gen != _sessionGeneration) return;
    final safe = sanitizeErrorMessage('$err', apiKey: cleanKey);
    _lastRawErrorFrame ??= safe;
    _sessionState = GeminiLiveSessionState.disconnected;
    _activeSocket = null;
    debugPrint('[GeminiLive] WebSocket stream error: $safe');
    if (_setupGate != null && !_setupGate!.isCompleted) {
      _setupGate!.completeError(err);
    }
    _activeTurn?.fail(err);
  }

  void _handleSocketClosed(WebSocket ws, String cleanKey, int gen) {
    if (gen != _sessionGeneration) return;
    _lastCloseCode = ws.closeCode;
    _lastCloseReason = ws.closeReason;
    _sessionState = GeminiLiveSessionState.disconnected;
    if (identical(_activeSocket, ws)) {
      _activeSocket = null;
    }
    debugPrint(
      '[GeminiLive] WebSocket closed: closeCode=$_lastCloseCode, '
      'closeReason="${sanitizeErrorMessage(_lastCloseReason ?? '', apiKey: cleanKey)}", '
      'setupComplete=$_receivedSetupComplete',
    );
    if (_setupGate != null && !_setupGate!.isCompleted) {
      _setupGate!.complete();
    }
    _activeTurn?.completeTurn();
  }

  Future<void> _teardownSocketOnly() async {
    _sessionState = GeminiLiveSessionState.disconnected;
    final sub = _socketSub;
    _socketSub = null;
    await sub?.cancel();
    final sock = _activeSocket;
    _activeSocket = null;
    if (sock != null) {
      try {
        await sock.close();
      } catch (_) {}
    }
    _setupGate = null;
  }

  /// Sends a speech utterance on the already-open pre-warmed WebSocket session
  /// (or transparently reconnects if disconnected), enforcing a short
  /// [firstAudioTimeout] (~2s) before falling back cleanly to Device Voice.
  /// Keeps the WebSocket open and warm after a successful turn!
  Future<GeminiLiveResponse> synthesizeSpeechTurn({
    required String apiKey,
    required String textToSpeak,
    required KoshiraVoiceChoice voiceChoice,
    String model = defaultLiveModel,
    bool Function()? isCancelled,
  }) async {
    final cleanKey = sanitizeApiKey(apiKey);
    if (cleanKey.isEmpty) {
      return const GeminiLiveResponse(
        success: false,
        error:
            'No Gemini API key configured. Add your free Google AI Studio key in Settings or use Device Voice.',
      );
    }

    // Ensure persistent session is warm (no-op if already open & ready!)
    final ready = await prewarm(
      apiKey: cleanKey,
      voiceChoice: voiceChoice,
      model: model,
    );
    if (isCancelled?.call() == true) {
      return const GeminiLiveResponse(success: false, error: 'Cancelled');
    }
    if (!ready || !isReady) {
      final err = _lastConnectError ??
          formatDiagnosticDetail(
            stage: 'setup failed',
            closeCode: _lastCloseCode,
            closeReason: _lastCloseReason,
            rawErrorFrame: _lastRawErrorFrame,
            receivedSetupComplete: _receivedSetupComplete,
            receivedTurnComplete: false,
            apiKey: cleanKey,
          );
      final is429 = err.contains('429') ||
          err.toLowerCase().contains('quota') ||
          err.toLowerCase().contains('resource_exhausted');
      return GeminiLiveResponse(
        success: false,
        isQuotaExceeded: is429,
        closeCode: _lastCloseCode,
        closeReason: _lastCloseReason,
        rawErrorFrame: _lastRawErrorFrame,
        error: err,
      );
    }

    // Clear per-turn error tracking while keeping session open
    _lastRawErrorFrame = null;
    _lastCloseCode = null;
    _lastCloseReason = null;

    final turn = _ActiveLiveTurn(isCancelled: isCancelled);
    _activeTurn = turn;
    final ws = _activeSocket!;

    try {
      ws.add(
        jsonEncode({
          'clientContent': {
            'turns': [
              {
                'role': 'user',
                'parts': [
                  {'text': 'Read this aloud naturally: $textToSpeak'}
                ],
              }
            ],
            'turnComplete': true,
          },
        }),
      );

      // Fast first-audio gate (~2s) so cold/stalled sockets or 429 fall back quickly
      await turn.firstAudioGate.future.timeout(firstAudioTimeout);
      if (isCancelled?.call() == true) {
        await closeSession();
        return const GeminiLiveResponse(success: false, error: 'Cancelled');
      }

      if (turn.receivedFirstAudio && !turn.turnCompleteGate.isCompleted) {
        await turn.turnCompleteGate.future.timeout(const Duration(seconds: 20));
      }

      if (isCancelled?.call() == true) {
        await closeSession();
        return const GeminiLiveResponse(success: false, error: 'Cancelled');
      }

      final pcm = turn.audioBytes.toBytes();
      if (pcm.isEmpty) {
        if (_lastCloseCode == null && turn.rawErrorFrame != null) {
          try {
            await ws.done.timeout(const Duration(milliseconds: 120));
          } catch (_) {}
        }
        final finalCode = _lastCloseCode ?? ws.closeCode;
        final finalReason = _lastCloseReason ?? ws.closeReason;
        final errFrame = turn.rawErrorFrame ?? _lastRawErrorFrame;
        final detail = formatDiagnosticDetail(
          stage: 'returned no audio',
          closeCode: finalCode,
          closeReason: finalReason,
          rawErrorFrame: errFrame,
          receivedSetupComplete: _receivedSetupComplete,
          receivedTurnComplete: turn.receivedTurnComplete,
          apiKey: cleanKey,
        );
        final is429 = detail.contains('429') ||
            detail.toLowerCase().contains('quota') ||
            detail.toLowerCase().contains('resource_exhausted');
        debugPrint('[GeminiLive] $detail');
        if (errFrame != null || finalCode != null) {
          await closeSession();
        }
        return GeminiLiveResponse(
          success: false,
          isQuotaExceeded: is429,
          closeCode: finalCode,
          closeReason: finalReason,
          rawErrorFrame: errFrame,
          error: detail,
        );
      }

      final cacheDir = await DeviceBridge.getAppCacheDir();
      final sep = Platform.pathSeparator;
      final outDir = Directory('$cacheDir${sep}gemini_live');
      if (!outDir.existsSync()) await outDir.create(recursive: true);
      final wavFile = File(
        '${outDir.path}${sep}live_${DateTime.now().microsecondsSinceEpoch}.wav',
      );
      await wavFile.writeAsBytes(wrapPcm16AsWav(pcm), flush: true);

      // Success! Keep the WebSocket session open and warm for instant reuse.
      return GeminiLiveResponse(
        success: true,
        transcript: turn.textBuf.toString().trim(),
        audioWavPath: wavFile.path,
      );
    } on TimeoutException {
      final detail = formatDiagnosticDetail(
        stage: turn.receivedFirstAudio
            ? 'timed out waiting for turnComplete'
            : 'timed out waiting for first audio (${firstAudioTimeout.inMilliseconds}ms)',
        closeCode: _lastCloseCode,
        closeReason: _lastCloseReason,
        rawErrorFrame: turn.rawErrorFrame ?? _lastRawErrorFrame,
        receivedSetupComplete: _receivedSetupComplete,
        receivedTurnComplete: turn.receivedTurnComplete,
        apiKey: cleanKey,
      );
      debugPrint('[GeminiLive] $detail');
      await closeSession();
      return GeminiLiveResponse(
        success: false,
        closeCode: _lastCloseCode,
        closeReason: _lastCloseReason,
        rawErrorFrame: turn.rawErrorFrame ?? _lastRawErrorFrame,
        error: detail,
      );
    } catch (e) {
      final safeErr = sanitizeErrorMessage('$e', apiKey: cleanKey);
      final is429 =
          safeErr.contains('429') || safeErr.toLowerCase().contains('quota');
      debugPrint('[GeminiLive] Turn error: $safeErr');
      await closeSession();
      return GeminiLiveResponse(
        success: false,
        isQuotaExceeded: is429,
        closeCode: _lastCloseCode,
        closeReason: _lastCloseReason,
        rawErrorFrame: turn.rawErrorFrame ?? _lastRawErrorFrame,
        error: is429
            ? 'Gemini Free Tier rate limit reached (HTTP 429). Automatically using Device Voice.'
            : 'Gemini Live unavailable ($safeErr). Automatically using Device Voice.',
      );
    } finally {
      if (identical(_activeTurn, turn)) {
        _activeTurn = null;
      }
    }
  }

  /// Active Push-to-Talk Gemini Multimodal Live voice session: streams live
  /// 16 kHz PCM audio from the mic while the user holds/activates Push-to-Talk,
  /// then receives Gemini Live's spoken + text productivity reply.
  Future<GeminiLiveResponse> runPushToTalkSession({
    required String apiKey,
    required KoshiraVoiceChoice voiceChoice,
    required String workspaceContext,
    Duration maxListenDuration = const Duration(seconds: 8),
    String model = defaultLiveModel,
    void Function(double level)? onMicLevel,
  }) async {
    final cleanKey = sanitizeApiKey(apiKey);
    if (cleanKey.isEmpty) {
      return const GeminiLiveResponse(
        success: false,
        error:
            'Add your Gemini API key in Settings to use Gemini Live Push-to-Talk.',
      );
    }

    // Use a dedicated fresh context session for PTT so workspaceContext is up to date
    await closeSession();
    final ready = await prewarm(
      apiKey: cleanKey,
      voiceChoice: voiceChoice,
      model: model,
      systemInstruction:
          'You are Koshira, a focused productivity assistant strictly for tasks, calendar, reminders, Research Mode, and Detox Mode. '
          'Politely decline unrelated general trivia or non-productivity topics. Keep spoken replies concise.\n\n$workspaceContext',
    );
    if (!ready || !isReady) {
      return GeminiLiveResponse(
        success: false,
        isQuotaExceeded: (_lastConnectError ?? '').contains('429'),
        closeCode: _lastCloseCode,
        closeReason: _lastCloseReason,
        rawErrorFrame: _lastRawErrorFrame,
        error: _lastConnectError ??
            formatDiagnosticDetail(
              stage: 'PTT setup failed',
              closeCode: _lastCloseCode,
              closeReason: _lastCloseReason,
              rawErrorFrame: _lastRawErrorFrame,
              apiKey: cleanKey,
            ),
      );
    }

    final turn = _ActiveLiveTurn();
    _activeTurn = turn;
    final ws = _activeSocket!;

    try {
      final micStream = await _mic.start(sampleRate: 16000);
      if (micStream == null) {
        return const GeminiLiveResponse(
          success: false,
          error: 'Could not access microphone for Gemini Live.',
        );
      }

      _micSub = micStream.listen((frame) {
        onMicLevel?.call(frame.rmsLevel);
        if (isReady && _activeSocket != null) {
          final pcmBytes = float32ToPcm16Bytes(frame.samples);
          try {
            _activeSocket!.add(
              jsonEncode({
                'realtimeInput': {
                  'mediaChunks': [
                    {
                      'mimeType': 'audio/pcm;rate=16000',
                      'data': base64Encode(pcmBytes),
                    }
                  ],
                },
              }),
            );
          } catch (_) {}
        }
      });

      await Future<void>.delayed(maxListenDuration);
      await _micSub?.cancel();
      _micSub = null;
      await _mic.stop();
      onMicLevel?.call(0.0);

      ws.add(
        jsonEncode({
          'clientContent': {'turnComplete': true},
        }),
      );

      await turn.turnCompleteGate.future.timeout(const Duration(seconds: 20));
      final pcm = turn.audioBytes.toBytes();
      String? wavPath;
      if (pcm.isNotEmpty) {
        final cacheDir = await DeviceBridge.getAppCacheDir();
        final sep = Platform.pathSeparator;
        final outDir = Directory('$cacheDir${sep}gemini_live');
        if (!outDir.existsSync()) await outDir.create(recursive: true);
        final wavFile = File(
          '${outDir.path}${sep}live_ptt_${DateTime.now().microsecondsSinceEpoch}.wav',
        );
        await wavFile.writeAsBytes(wrapPcm16AsWav(pcm), flush: true);
        wavPath = wavFile.path;
      }

      if (wavPath == null && turn.textBuf.isEmpty) {
        final detail = formatDiagnosticDetail(
          stage: 'PTT returned no audio',
          closeCode: _lastCloseCode ?? ws.closeCode,
          closeReason: _lastCloseReason ?? ws.closeReason,
          rawErrorFrame: turn.rawErrorFrame ?? _lastRawErrorFrame,
          receivedSetupComplete: _receivedSetupComplete,
          receivedTurnComplete: turn.receivedTurnComplete,
          apiKey: cleanKey,
        );
        return GeminiLiveResponse(
          success: false,
          closeCode: _lastCloseCode ?? ws.closeCode,
          closeReason: _lastCloseReason ?? ws.closeReason,
          rawErrorFrame: turn.rawErrorFrame ?? _lastRawErrorFrame,
          error: detail,
        );
      }

      return GeminiLiveResponse(
        success: true,
        transcript: turn.textBuf.toString().trim(),
        audioWavPath: wavPath,
      );
    } catch (e) {
      final safeErr = sanitizeErrorMessage('$e', apiKey: cleanKey);
      final is429 =
          safeErr.contains('429') || safeErr.toLowerCase().contains('quota');
      return GeminiLiveResponse(
        success: false,
        isQuotaExceeded: is429,
        closeCode: _lastCloseCode,
        closeReason: _lastCloseReason,
        rawErrorFrame: turn.rawErrorFrame ?? _lastRawErrorFrame,
        error: is429
            ? 'Gemini Free Tier limit reached (HTTP 429). Switched to Device Voice.'
            : 'Gemini Live session error ($safeErr). Switched to Device Voice.',
      );
    } finally {
      if (identical(_activeTurn, turn)) {
        _activeTurn = null;
      }
      await closeSession();
    }
  }

  /// Cancels any active utterance turn without tearing down an idle pre-warmed
  /// socket unless audio was actively streaming.
  Future<void> cancelActiveTurn() async {
    final turn = _activeTurn;
    _activeTurn = null;
    if (turn != null) {
      turn.completeTurn();
      await closeSession();
    }
  }

  /// Immediately closes the WebSocket, stops any microphone capture, cancels
  /// in-flight handshakes/turns, and resets state to [GeminiLiveSessionState.disconnected].
  Future<void> closeSession() async {
    _sessionGeneration++;
    await _micSub?.cancel();
    _micSub = null;
    await _mic.stop();

    final turn = _activeTurn;
    _activeTurn = null;
    turn?.completeTurn();

    final setupGate = _setupGate;
    _setupGate = null;
    if (setupGate != null && !setupGate.isCompleted) {
      setupGate.complete();
    }

    final inFlight = _connectInFlight;
    _connectInFlight = null;
    if (inFlight != null && !inFlight.isCompleted) {
      inFlight.complete(false);
    }

    await _teardownSocketOnly();
  }
}
