import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import '../models/models.dart';
import 'device_bridge.dart';
import 'mic_capture.dart';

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

/// Gemini Multimodal Live API WebSocket client (strictly BYOK, push-to-talk /
/// active session only — NEVER runs always-on wake-word mic listening).
///
/// Connects directly to Google's `GenerativeService.BidiGenerateContent`
/// WebSocket endpoint using `models/gemini-live-1`, waits strictly for
/// `setupComplete` before sending prompt text or audio, collects returned
/// 24 kHz PCM audio until `turnComplete` (or an actual error/close frame),
/// wraps audio in WAV for native playback, and logs + surfaces exact WebSocket
/// `closeCode`, `closeReason`, and raw JSON error frames on failure so
/// [SpeechManager] falls back cleanly to Device Voice.
class GeminiLiveService {
  static const String defaultLiveModel = 'gemini-live-1';
  static const String _wsHost = 'generativelanguage.googleapis.com';
  static const String _wsPath =
      '/ws/google.ai.generativelanguage.v1beta.GenerativeService.BidiGenerateContent';

  /// Optional test hook to override WebSocket creation (defaults to
  /// `WebSocket.connect(uri.toString())`).
  final Future<WebSocket> Function(Uri uri) _socketConnector;

  GeminiLiveService({
    Future<WebSocket> Function(Uri uri)? socketConnector,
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
  WebSocket? _activeSocket;
  StreamSubscription<MicAudioFrame>? _micSub;
  bool _isSessionActive = false;

  bool get isSessionActive => _isSessionActive;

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

  /// Sends a single text-to-speech / spoken productivity response turn over the
  /// Gemini Multimodal Live WebSocket API and writes the returned 24 kHz audio
  /// to a temporary WAV file.
  ///
  /// Strictly waits for `setupComplete` before sending prompt text, and only
  /// falls back to Device Voice after receiving `turnComplete` or an actual
  /// error/close frame (surfacing `closeCode`, `closeReason`, and raw JSON
  /// error frames).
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

    await closeSession();
    _isSessionActive = true;
    final audioBytes = BytesBuilder(copy: false);
    final textBuf = StringBuffer();

    bool receivedSetupComplete = false;
    bool receivedTurnComplete = false;
    int? closeCode;
    String? closeReason;
    String? rawErrorFrame;

    try {
      final wsUri = buildWebSocketUri(cleanKey);
      final ws = await _socketConnector(wsUri).timeout(
        const Duration(seconds: 12),
      );
      _activeSocket = ws;

      final setupGate = Completer<void>();
      final turnGate = Completer<void>();

      ws.listen(
        (dynamic raw) {
          if (isCancelled?.call() == true) {
            if (!setupGate.isCompleted) setupGate.complete();
            if (!turnGate.isCompleted) turnGate.complete();
            return;
          }
          final rawStr = _decodeRawFrame(raw);
          try {
            final decoded = jsonDecode(rawStr);
            if (decoded is! Map<String, dynamic>) {
              rawErrorFrame ??= rawStr;
              return;
            }

            // Capture explicit JSON error / goAway frames from BidiGenerateContent
            if (decoded.containsKey('error') || decoded.containsKey('goAway')) {
              rawErrorFrame = sanitizeErrorMessage(rawStr, apiKey: cleanKey);
              debugPrint('[GeminiLive] Received error frame: $rawErrorFrame');
              if (!setupGate.isCompleted) setupGate.complete();
              if (!turnGate.isCompleted) turnGate.complete();
              return;
            }

            if (decoded.containsKey('setupComplete') ||
                decoded.containsKey('setup_complete')) {
              receivedSetupComplete = true;
              if (!setupGate.isCompleted) setupGate.complete();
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
                if (t != null && t.isNotEmpty) textBuf.write(t);
                final inline = (p['inlineData'] ?? p['inline_data'])
                    as Map<String, dynamic>?;
                final b64 = inline?['data'] as String?;
                if (b64 != null && b64.isNotEmpty) {
                  audioBytes.add(base64Decode(b64));
                }
              }
              if (serverContent['turnComplete'] == true ||
                  serverContent['turn_complete'] == true) {
                receivedTurnComplete = true;
                if (!turnGate.isCompleted) turnGate.complete();
              }
            } else if (!decoded.containsKey('usageMetadata') &&
                !decoded.containsKey('usage_metadata')) {
              // Record unexpected diagnostic frame in case no audio arrives
              rawErrorFrame ??= sanitizeErrorMessage(rawStr, apiKey: cleanKey);
            }
          } catch (_) {
            rawErrorFrame ??= sanitizeErrorMessage(rawStr, apiKey: cleanKey);
          }
        },
        onError: (Object err) {
          final safe = sanitizeErrorMessage('$err', apiKey: cleanKey);
          rawErrorFrame ??= safe;
          debugPrint('[GeminiLive] WebSocket stream error: $safe');
          if (!setupGate.isCompleted) setupGate.completeError(err);
          if (!turnGate.isCompleted) turnGate.completeError(err);
        },
        onDone: () {
          closeCode = ws.closeCode;
          closeReason = ws.closeReason;
          debugPrint(
            '[GeminiLive] WebSocket closed: closeCode=$closeCode, '
            'closeReason="${sanitizeErrorMessage(closeReason ?? '', apiKey: cleanKey)}", '
            'setupComplete=$receivedSetupComplete, turnComplete=$receivedTurnComplete, '
            'audioBytes=${audioBytes.length}',
          );
          if (!setupGate.isCompleted) setupGate.complete();
          if (!turnGate.isCompleted) turnGate.complete();
        },
      );

      // 1. Send Live API setup message (models/gemini-live-1 + AUDIO modality)
      final setupPayload = buildSetupPayload(
        model: model,
        voiceChoice: voiceChoice,
        systemInstruction:
            'You are Koshira\'s productivity voice. Read the provided message naturally, clearly, and concisely without adding extra commentary.',
      );
      ws.add(jsonEncode(setupPayload));

      // 2. Strictly wait for setupComplete before sending prompt text
      await setupGate.future.timeout(const Duration(seconds: 10));
      if (isCancelled?.call() == true) {
        return const GeminiLiveResponse(success: false, error: 'Cancelled');
      }

      if (!receivedSetupComplete || rawErrorFrame != null) {
        if (closeCode == null) {
          try {
            await ws.done.timeout(const Duration(milliseconds: 120));
          } catch (_) {}
        }
        final finalCode = closeCode ?? ws.closeCode;
        final finalReason = closeReason ?? ws.closeReason;
        final detail = formatDiagnosticDetail(
          stage: 'setup failed',
          closeCode: finalCode,
          closeReason: finalReason,
          rawErrorFrame: rawErrorFrame,
          receivedSetupComplete: receivedSetupComplete,
          receivedTurnComplete: receivedTurnComplete,
          apiKey: cleanKey,
        );
        final is429 = detail.contains('429') ||
            detail.toLowerCase().contains('quota') ||
            detail.toLowerCase().contains('resource_exhausted');
        debugPrint('[GeminiLive] Aborting before clientContent: $detail');
        return GeminiLiveResponse(
          success: false,
          isQuotaExceeded: is429,
          closeCode: finalCode,
          closeReason: finalReason,
          rawErrorFrame: rawErrorFrame,
          error: detail,
        );
      }

      // 3. Send client content turn ONLY after setupComplete was received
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

      // 4. Wait until turnComplete or actual error/close frame
      await turnGate.future.timeout(const Duration(seconds: 25));

      final pcm = audioBytes.toBytes();
      if (pcm.isEmpty) {
        if (closeCode == null && rawErrorFrame != null) {
          try {
            await ws.done.timeout(const Duration(milliseconds: 120));
          } catch (_) {}
        }
        final finalCode = closeCode ?? ws.closeCode;
        final finalReason = closeReason ?? ws.closeReason;
        final detail = formatDiagnosticDetail(
          stage: 'returned no audio',
          closeCode: finalCode,
          closeReason: finalReason,
          rawErrorFrame: rawErrorFrame,
          receivedSetupComplete: receivedSetupComplete,
          receivedTurnComplete: receivedTurnComplete,
          apiKey: cleanKey,
        );
        final is429 = detail.contains('429') ||
            detail.toLowerCase().contains('quota') ||
            detail.toLowerCase().contains('resource_exhausted');
        debugPrint('[GeminiLive] $detail');
        return GeminiLiveResponse(
          success: false,
          isQuotaExceeded: is429,
          closeCode: finalCode,
          closeReason: finalReason,
          rawErrorFrame: rawErrorFrame,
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

      return GeminiLiveResponse(
        success: true,
        transcript: textBuf.toString().trim(),
        audioWavPath: wavFile.path,
      );
    } on WebSocketException catch (e) {
      final safeMsg = sanitizeErrorMessage(e.message, apiKey: cleanKey);
      final is429 =
          safeMsg.contains('429') || safeMsg.toLowerCase().contains('quota');
      debugPrint('[GeminiLive] WebSocketException: $safeMsg');
      return GeminiLiveResponse(
        success: false,
        isQuotaExceeded: is429,
        closeCode: closeCode,
        closeReason: closeReason,
        rawErrorFrame: rawErrorFrame,
        error: is429
            ? 'Gemini Free Tier rate limit reached (HTTP 429). Automatically using Device Voice.'
            : 'Gemini Live connection failed ($safeMsg). Automatically using Device Voice.',
      );
    } on TimeoutException {
      final detail = formatDiagnosticDetail(
        stage: receivedSetupComplete
            ? 'timed out waiting for turnComplete'
            : 'timed out waiting for setupComplete',
        closeCode: closeCode,
        closeReason: closeReason,
        rawErrorFrame: rawErrorFrame,
        receivedSetupComplete: receivedSetupComplete,
        receivedTurnComplete: receivedTurnComplete,
        apiKey: cleanKey,
      );
      debugPrint('[GeminiLive] $detail');
      return GeminiLiveResponse(
        success: false,
        closeCode: closeCode,
        closeReason: closeReason,
        rawErrorFrame: rawErrorFrame,
        error: detail,
      );
    } catch (e) {
      final safeErr = sanitizeErrorMessage('$e', apiKey: cleanKey);
      final is429 =
          safeErr.contains('429') || safeErr.toLowerCase().contains('quota');
      debugPrint('[GeminiLive] Unexpected error: $safeErr');
      return GeminiLiveResponse(
        success: false,
        isQuotaExceeded: is429,
        closeCode: closeCode,
        closeReason: closeReason,
        rawErrorFrame: rawErrorFrame,
        error: is429
            ? 'Gemini Free Tier rate limit reached (HTTP 429). Automatically using Device Voice.'
            : 'Gemini Live unavailable ($safeErr). Automatically using Device Voice.',
      );
    } finally {
      await closeSession();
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

    await closeSession();
    _isSessionActive = true;
    final audioBytes = BytesBuilder(copy: false);
    final textBuf = StringBuffer();

    bool receivedSetupComplete = false;
    bool receivedTurnComplete = false;
    int? closeCode;
    String? closeReason;
    String? rawErrorFrame;

    try {
      final wsUri = buildWebSocketUri(cleanKey);
      final ws = await _socketConnector(wsUri).timeout(
        const Duration(seconds: 12),
      );
      _activeSocket = ws;

      final setupGate = Completer<void>();
      final turnGate = Completer<void>();

      ws.listen(
        (dynamic raw) {
          final rawStr = _decodeRawFrame(raw);
          try {
            final decoded = jsonDecode(rawStr);
            if (decoded is! Map<String, dynamic>) return;

            if (decoded.containsKey('error') || decoded.containsKey('goAway')) {
              rawErrorFrame = sanitizeErrorMessage(rawStr, apiKey: cleanKey);
              debugPrint('[GeminiLive PTT] Received error frame: $rawErrorFrame');
              if (!setupGate.isCompleted) setupGate.complete();
              if (!turnGate.isCompleted) turnGate.complete();
              return;
            }

            if (decoded.containsKey('setupComplete') ||
                decoded.containsKey('setup_complete')) {
              receivedSetupComplete = true;
              if (!setupGate.isCompleted) setupGate.complete();
              return;
            }

            final sc = (decoded['serverContent'] ?? decoded['server_content'])
                as Map<String, dynamic>?;
            if (sc != null) {
              final mt =
                  (sc['modelTurn'] ?? sc['model_turn']) as Map<String, dynamic>?;
              final parts = mt?['parts'] as List<dynamic>? ?? const [];
              for (final p in parts.whereType<Map<String, dynamic>>()) {
                final t = p['text'] as String?;
                if (t != null && t.isNotEmpty) textBuf.write(t);
                final inline = (p['inlineData'] ?? p['inline_data'])
                    as Map<String, dynamic>?;
                final b64 = inline?['data'] as String?;
                if (b64 != null && b64.isNotEmpty) {
                  audioBytes.add(base64Decode(b64));
                }
              }
              if ((sc['turnComplete'] == true || sc['turn_complete'] == true) &&
                  !turnGate.isCompleted) {
                receivedTurnComplete = true;
                turnGate.complete();
              }
            }
          } catch (_) {
            rawErrorFrame ??= sanitizeErrorMessage(rawStr, apiKey: cleanKey);
          }
        },
        onError: (Object err) {
          rawErrorFrame ??= sanitizeErrorMessage('$err', apiKey: cleanKey);
          if (!setupGate.isCompleted) setupGate.completeError(err);
          if (!turnGate.isCompleted) turnGate.completeError(err);
        },
        onDone: () {
          closeCode = ws.closeCode;
          closeReason = ws.closeReason;
          debugPrint(
            '[GeminiLive PTT] WebSocket closed: closeCode=$closeCode, '
            'closeReason="${sanitizeErrorMessage(closeReason ?? '', apiKey: cleanKey)}"',
          );
          if (!setupGate.isCompleted) setupGate.complete();
          if (!turnGate.isCompleted) turnGate.complete();
        },
      );

      final setupPayload = buildSetupPayload(
        model: model,
        voiceChoice: voiceChoice,
        systemInstruction:
            'You are Koshira, a focused productivity assistant strictly for tasks, calendar, reminders, Research Mode, and Detox Mode. '
            'Politely decline unrelated general trivia or non-productivity topics. Keep spoken replies concise.\n\n$workspaceContext',
      );
      ws.add(jsonEncode(setupPayload));
      await setupGate.future.timeout(const Duration(seconds: 10));

      if (!receivedSetupComplete || rawErrorFrame != null) {
        final detail = formatDiagnosticDetail(
          stage: 'PTT setup failed',
          closeCode: closeCode ?? ws.closeCode,
          closeReason: closeReason ?? ws.closeReason,
          rawErrorFrame: rawErrorFrame,
          receivedSetupComplete: receivedSetupComplete,
          receivedTurnComplete: receivedTurnComplete,
          apiKey: cleanKey,
        );
        return GeminiLiveResponse(
          success: false,
          isQuotaExceeded: detail.contains('429'),
          closeCode: closeCode ?? ws.closeCode,
          closeReason: closeReason ?? ws.closeReason,
          rawErrorFrame: rawErrorFrame,
          error: detail,
        );
      }

      // Stream mic PCM16 audio for push-to-talk window
      final micStream = await _mic.start(sampleRate: 16000);
      if (micStream == null) {
        return const GeminiLiveResponse(
          success: false,
          error: 'Could not access microphone for Gemini Live.',
        );
      }

      _micSub = micStream.listen((frame) {
        onMicLevel?.call(frame.rmsLevel);
        if (_activeSocket != null) {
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

      // Signal end of user audio turn
      ws.add(
        jsonEncode({
          'clientContent': {'turnComplete': true},
        }),
      );

      await turnGate.future.timeout(const Duration(seconds: 20));
      final pcm = audioBytes.toBytes();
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

      if (wavPath == null && textBuf.isEmpty) {
        final detail = formatDiagnosticDetail(
          stage: 'PTT returned no audio',
          closeCode: closeCode ?? ws.closeCode,
          closeReason: closeReason ?? ws.closeReason,
          rawErrorFrame: rawErrorFrame,
          receivedSetupComplete: receivedSetupComplete,
          receivedTurnComplete: receivedTurnComplete,
          apiKey: cleanKey,
        );
        return GeminiLiveResponse(
          success: false,
          closeCode: closeCode ?? ws.closeCode,
          closeReason: closeReason ?? ws.closeReason,
          rawErrorFrame: rawErrorFrame,
          error: detail,
        );
      }

      return GeminiLiveResponse(
        success: true,
        transcript: textBuf.toString().trim(),
        audioWavPath: wavPath,
      );
    } catch (e) {
      final safeErr = sanitizeErrorMessage('$e', apiKey: cleanKey);
      final is429 =
          safeErr.contains('429') || safeErr.toLowerCase().contains('quota');
      return GeminiLiveResponse(
        success: false,
        isQuotaExceeded: is429,
        closeCode: closeCode,
        closeReason: closeReason,
        rawErrorFrame: rawErrorFrame,
        error: is429
            ? 'Gemini Free Tier limit reached (HTTP 429). Switched to Device Voice.'
            : 'Gemini Live session error ($safeErr). Switched to Device Voice.',
      );
    } finally {
      await closeSession();
    }
  }

  Future<void> closeSession() async {
    _isSessionActive = false;
    await _micSub?.cancel();
    _micSub = null;
    await _mic.stop();
    try {
      await _activeSocket?.close();
    } catch (_) {}
    _activeSocket = null;
  }
}
