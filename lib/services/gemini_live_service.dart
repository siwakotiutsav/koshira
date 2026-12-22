import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import '../models/models.dart';
import 'device_bridge.dart';
import 'mic_capture.dart';

class GeminiLiveResponse {
  final bool success;
  final String transcript;
  final String? audioWavPath;
  final bool isQuotaExceeded;
  final String? error;

  const GeminiLiveResponse({
    required this.success,
    this.transcript = '',
    this.audioWavPath,
    this.isQuotaExceeded = false,
    this.error,
  });
}

/// Gemini Multimodal Live API WebSocket client (strictly BYOK, push-to-talk /
/// active session only — NEVER runs always-on wake-word mic listening).
///
/// Connects directly to Google's BidiGenerateContent WebSocket endpoint with
/// the user's own API key from [SecureKeyStorage], streams 16 kHz PCM audio
/// during an active push-to-talk turn (or sends a text turn for natural speech
/// readout), collects returned 24 kHz PCM audio + text, wraps it in a WAV file
/// for native playback, and cleanly surfaces HTTP 429 / connection errors so
/// [SpeechManager] can automatically fall back to Device Voice.
class GeminiLiveService {
  static const String defaultLiveModel = 'gemini-2.0-flash-exp';
  static const String _wsHost = 'generativelanguage.googleapis.com';
  static const String _wsPath =
      '/ws/google.ai.generativelanguage.v1beta.GenerativeService.BidiGenerateContent';

  /// Sanitizes a user-supplied Gemini API key on save and before connecting:
  /// trims whitespace/quotes/newlines and strips any trailing `#` or accidental
  /// URL fragments.
  static String sanitizeApiKey(String raw) {
    var cleaned = raw.trim();
    if (cleaned.isEmpty) return '';
    // Strip any URL fragment (e.g. accidental trailing "#" or "#section")
    final hashIdx = cleaned.indexOf('#');
    if (hashIdx >= 0) {
      cleaned = cleaned.substring(0, hashIdx);
    }
    // Strip surrounding quotes and any embedded whitespace/control chars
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
    // "RIFF"
    header.setUint32(0, 0x52494646, Endian.big);
    header.setUint32(4, 36 + dataSize, Endian.little);
    // "WAVE"
    header.setUint32(8, 0x57415645, Endian.big);
    // "fmt "
    header.setUint32(12, 0x666D7420, Endian.big);
    header.setUint32(16, 16, Endian.little); // PCM chunk size
    header.setUint16(20, 1, Endian.little); // PCM format
    header.setUint16(22, channels, Endian.little);
    header.setUint32(24, sampleRate, Endian.little);
    header.setUint32(28, byteRate, Endian.little);
    header.setUint16(32, blockAlign, Endian.little);
    header.setUint16(34, bitsPerSample, Endian.little);
    // "data"
    header.setUint32(36, 0x64617461, Endian.big);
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

  /// Sends a single text-to-speech / spoken productivity response turn over the
  /// Gemini Multimodal Live WebSocket API and writes the returned 24 kHz audio
  /// to a temporary WAV file. Returns clean quota/connection errors on failure.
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

    try {
      final wsUri = buildWebSocketUri(cleanKey);
      final ws = await WebSocket.connect(wsUri.toString()).timeout(
        const Duration(seconds: 12),
      );
      _activeSocket = ws;

      final voiceName =
          voiceChoice == KoshiraVoiceChoice.bestMale ? 'Charon' : 'Aoede';

      final setupComplete = Completer<void>();
      final turnComplete = Completer<void>();

      ws.listen(
        (dynamic raw) {
          if (isCancelled?.call() == true) {
            if (!turnComplete.isCompleted) turnComplete.complete();
            return;
          }
          try {
            final decoded = raw is String
                ? jsonDecode(raw)
                : jsonDecode(utf8.decode(raw as List<int>));
            if (decoded is! Map<String, dynamic>) return;

            if (decoded.containsKey('setupComplete')) {
              if (!setupComplete.isCompleted) setupComplete.complete();
              return;
            }

            final serverContent =
                decoded['serverContent'] as Map<String, dynamic>?;
            if (serverContent != null) {
              final modelTurn =
                  serverContent['modelTurn'] as Map<String, dynamic>?;
              final parts = modelTurn?['parts'] as List<dynamic>? ?? const [];
              for (final p in parts.whereType<Map<String, dynamic>>()) {
                final t = p['text'] as String?;
                if (t != null && t.isNotEmpty) textBuf.write(t);
                final inline = p['inlineData'] as Map<String, dynamic>?;
                final b64 = inline?['data'] as String?;
                if (b64 != null && b64.isNotEmpty) {
                  audioBytes.add(base64Decode(b64));
                }
              }
              if (serverContent['turnComplete'] == true) {
                if (!turnComplete.isCompleted) turnComplete.complete();
              }
            }
          } catch (_) {}
        },
        onError: (Object err) {
          if (!setupComplete.isCompleted) setupComplete.completeError(err);
          if (!turnComplete.isCompleted) turnComplete.completeError(err);
        },
        onDone: () {
          if (!setupComplete.isCompleted) setupComplete.complete();
          if (!turnComplete.isCompleted) turnComplete.complete();
        },
      );

      // 1. Send Live API setup message
      ws.add(
        jsonEncode({
          'setup': {
            'model': model.startsWith('models/') ? model : 'models/$model',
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
                {
                  'text':
                      'You are Koshira\'s productivity voice. Read the provided message naturally, clearly, and concisely without adding extra commentary.',
                }
              ],
            },
          },
        }),
      );

      await setupComplete.future.timeout(const Duration(seconds: 10));
      if (isCancelled?.call() == true) {
        return const GeminiLiveResponse(success: false, error: 'Cancelled');
      }

      // 2. Send client content turn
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

      await turnComplete.future.timeout(const Duration(seconds: 25));

      final pcm = audioBytes.toBytes();
      if (pcm.isEmpty) {
        return const GeminiLiveResponse(
          success: false,
          error:
              'Gemini Live returned no audio (check model quota or API key). Falling back to Device Voice.',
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
      return GeminiLiveResponse(
        success: false,
        isQuotaExceeded: is429,
        error: is429
            ? 'Gemini Free Tier rate limit reached (HTTP 429). Automatically using Device Voice.'
            : 'Gemini Live connection failed ($safeMsg). Automatically using Device Voice.',
      );
    } on TimeoutException {
      return const GeminiLiveResponse(
        success: false,
        error: 'Gemini Live timed out. Automatically using Device Voice.',
      );
    } catch (e) {
      final safeErr = sanitizeErrorMessage('$e', apiKey: cleanKey);
      final is429 =
          safeErr.contains('429') || safeErr.toLowerCase().contains('quota');
      return GeminiLiveResponse(
        success: false,
        isQuotaExceeded: is429,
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
        error: 'Add your Gemini API key in Settings to use Gemini Live Push-to-Talk.',
      );
    }

    await closeSession();
    _isSessionActive = true;
    final audioBytes = BytesBuilder(copy: false);
    final textBuf = StringBuffer();

    try {
      final wsUri = buildWebSocketUri(cleanKey);
      final ws = await WebSocket.connect(wsUri.toString()).timeout(
        const Duration(seconds: 12),
      );
      _activeSocket = ws;

      final voiceName =
          voiceChoice == KoshiraVoiceChoice.bestMale ? 'Charon' : 'Aoede';
      final setupComplete = Completer<void>();
      final turnComplete = Completer<void>();

      ws.listen(
        (dynamic raw) {
          try {
            final decoded = raw is String
                ? jsonDecode(raw)
                : jsonDecode(utf8.decode(raw as List<int>));
            if (decoded is! Map<String, dynamic>) return;
            if (decoded.containsKey('setupComplete')) {
              if (!setupComplete.isCompleted) setupComplete.complete();
              return;
            }
            final sc = decoded['serverContent'] as Map<String, dynamic>?;
            if (sc != null) {
              final mt = sc['modelTurn'] as Map<String, dynamic>?;
              final parts = mt?['parts'] as List<dynamic>? ?? const [];
              for (final p in parts.whereType<Map<String, dynamic>>()) {
                final t = p['text'] as String?;
                if (t != null && t.isNotEmpty) textBuf.write(t);
                final inline = p['inlineData'] as Map<String, dynamic>?;
                final b64 = inline?['data'] as String?;
                if (b64 != null && b64.isNotEmpty) {
                  audioBytes.add(base64Decode(b64));
                }
              }
              if (sc['turnComplete'] == true && !turnComplete.isCompleted) {
                turnComplete.complete();
              }
            }
          } catch (_) {}
        },
        onError: (Object err) {
          if (!setupComplete.isCompleted) setupComplete.completeError(err);
          if (!turnComplete.isCompleted) turnComplete.completeError(err);
        },
        onDone: () {
          if (!setupComplete.isCompleted) setupComplete.complete();
          if (!turnComplete.isCompleted) turnComplete.complete();
        },
      );

      ws.add(
        jsonEncode({
          'setup': {
            'model': model.startsWith('models/') ? model : 'models/$model',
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
                {
                  'text':
                      'You are Koshira, a focused productivity assistant strictly for tasks, calendar, reminders, Research Mode, and Detox Mode. '
                      'Politely decline unrelated general trivia or non-productivity topics. Keep spoken replies concise.\n\n$workspaceContext',
                }
              ],
            },
          },
        }),
      );
      await setupComplete.future.timeout(const Duration(seconds: 10));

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

      await turnComplete.future.timeout(const Duration(seconds: 20));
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

      return GeminiLiveResponse(
        success: wavPath != null || textBuf.isNotEmpty,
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
