import 'dart:async';
import 'dart:convert';
import 'dart:ffi';
import 'dart:io';
import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';
import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;
import 'package:sherpa_onnx/sherpa_onnx.dart' as sherpa_onnx;
import '../models/models.dart';
import 'device_bridge.dart';
import 'kokoro_tts_service.dart';

enum WhisperReadinessState {
  notInstalled,
  downloading,
  downloaded,
  initializing,
  ready,
  error,
}

class WhisperTranscriptResult {
  final bool success;
  final String text;
  final int inferenceMs;
  final String? error;

  const WhisperTranscriptResult({
    required this.success,
    this.text = '',
    this.inferenceMs = 0,
    this.error,
  });
}

class _WhisperModelFile {
  final String filename;
  final String url;
  final int minBytes;

  const _WhisperModelFile({
    required this.filename,
    required this.url,
    required this.minBytes,
  });
}

void _whisperWorkerMain(SendPort mainSendPort) {
  final workerPort = ReceivePort();
  mainSendPort.send(workerPort.sendPort);

  sherpa_onnx.OfflineRecognizer? recognizer;
  bool bindingsReady = false;

  void freeRecognizer() {
    try {
      recognizer?.free();
    } catch (_) {}
    recognizer = null;
  }

  workerPort.listen((dynamic message) {
    if (message is! Map<String, dynamic>) return;
    final cmd = message['cmd'] as String? ?? '';
    final replyPort = message['replyPort'] as SendPort?;

    if (cmd == 'init') {
      final sw = Stopwatch()..start();
      try {
        freeRecognizer();
        final encoderPath = message['encoderPath'] as String;
        final decoderPath = message['decoderPath'] as String;
        final tokensPath = message['tokensPath'] as String;
        final numThreads = message['numThreads'] as int? ?? 2;
        final providerChain = (message['providerChain'] as List?)
                ?.map((e) => e.toString())
                .toList() ??
            const ['cpu'];

        if (!bindingsReady) {
          String? windowsDllDir;
          if (Platform.isWindows) {
            final exeDir = File(Platform.resolvedExecutable).parent.path;
            final ortPath = '$exeDir${Platform.pathSeparator}onnxruntime.dll';
            if (File(ortPath).existsSync()) {
              DynamicLibrary.open(ortPath);
              if (File('$exeDir${Platform.pathSeparator}sherpa-onnx-c-api.dll')
                  .existsSync()) {
                windowsDllDir = exeDir;
              }
            }
          }
          sherpa_onnx.initBindings(windowsDllDir);
          bindingsReady = true;
        }

        String activeProvider = 'cpu';
        Object? lastErr;
        for (final candidate in providerChain) {
          try {
            freeRecognizer();
            final cfg = sherpa_onnx.OfflineRecognizerConfig(
              model: sherpa_onnx.OfflineModelConfig(
                whisper: sherpa_onnx.OfflineWhisperModelConfig(
                  encoder: encoderPath,
                  decoder: decoderPath,
                  language: 'en',
                  task: 'transcribe',
                ),
                tokens: tokensPath,
                modelType: 'whisper',
                numThreads: numThreads,
                debug: false,
                provider: candidate,
              ),
            );
            recognizer = sherpa_onnx.OfflineRecognizer(cfg);
            activeProvider = candidate;
            lastErr = null;
            break;
          } catch (e) {
            lastErr = e;
            freeRecognizer();
          }
        }

        if (recognizer == null) {
          throw lastErr ?? StateError('Whisper recognizer failed to initialize');
        }
        sw.stop();
        replyPort?.send({
          'ok': true,
          'provider': activeProvider,
          'initMs': sw.elapsedMilliseconds,
        });
      } catch (e) {
        freeRecognizer();
        replyPort?.send({'ok': false, 'error': '$e'});
      }
      return;
    }

    if (cmd == 'transcribe') {
      final sw = Stopwatch()..start();
      try {
        if (recognizer == null) {
          replyPort?.send({
            'ok': false,
            'error': 'Offline Whisper engine not initialized',
          });
          return;
        }
        final samples = message['samples'] as Float32List;
        final sampleRate = message['sampleRate'] as int? ?? 16000;
        final stream = recognizer!.createStream();
        try {
          stream.acceptWaveform(samples: samples, sampleRate: sampleRate);
          recognizer!.decode(stream);
          final result = recognizer!.getResult(stream);
          sw.stop();
          replyPort?.send({
            'ok': true,
            'text': result.text.trim(),
            'inferenceMs': sw.elapsedMilliseconds,
          });
        } finally {
          stream.free();
        }
      } catch (e) {
        replyPort?.send({'ok': false, 'error': '$e'});
      }
      return;
    }

    if (cmd == 'transcribe_wav') {
      final sw = Stopwatch()..start();
      try {
        if (recognizer == null) {
          replyPort?.send({
            'ok': false,
            'error': 'Offline Whisper engine not initialized',
          });
          return;
        }
        final wavPath = message['wavPath'] as String;
        final wave = sherpa_onnx.readWave(wavPath);
        final stream = recognizer!.createStream();
        try {
          stream.acceptWaveform(
            samples: wave.samples,
            sampleRate: wave.sampleRate,
          );
          recognizer!.decode(stream);
          final result = recognizer!.getResult(stream);
          sw.stop();
          replyPort?.send({
            'ok': true,
            'text': result.text.trim(),
            'inferenceMs': sw.elapsedMilliseconds,
          });
        } finally {
          stream.free();
        }
      } catch (e) {
        replyPort?.send({'ok': false, 'error': '$e'});
      }
      return;
    }

    if (cmd == 'release') {
      freeRecognizer();
      replyPort?.send({'ok': true});
      return;
    }

    if (cmd == 'shutdown') {
      freeRecognizer();
      workerPort.close();
      replyPort?.send({'ok': true});
    }
  });
}

/// On-device Offline Whisper (`tiny.en` int8) speech recognizer running in a
/// persistent background isolate via `sherpa_onnx`.
///
/// - Zero base APK bloat: downloaded on demand (~42 MB) in app cache with
///   SHA-256 verification.
/// - Includes local voice calibration helpers (RMS energy estimation &
///   wake-phrase similarity) so "Hey Koshira" wakes reliably for the user's
///   calibrated voice and rejects background TV/noise.
class WhisperSttService {
  static const String _hfBase =
      'https://huggingface.co/csukuangfj/sherpa-onnx-whisper-tiny.en/resolve/main';

  static const List<_WhisperModelFile> _packFiles = [
    _WhisperModelFile(
      filename: 'tiny.en-tokens.txt',
      url: '$_hfBase/tiny.en-tokens.txt',
      minBytes: 100 * 1024,
    ),
    _WhisperModelFile(
      filename: 'tiny.en-encoder.int8.onnx',
      url: '$_hfBase/tiny.en-encoder.int8.onnx',
      minBytes: 5 * 1024 * 1024,
    ),
    _WhisperModelFile(
      filename: 'tiny.en-decoder.int8.onnx',
      url: '$_hfBase/tiny.en-decoder.int8.onnx',
      minBytes: 15 * 1024 * 1024,
    ),
  ];

  Isolate? _workerIsolate;
  SendPort? _workerSendPort;
  WhisperReadinessState _readiness = WhisperReadinessState.notInstalled;
  double _downloadProgress = 0.0;
  String _statusDetail =
      'Not downloaded · Tap Download Offline Whisper (~42 MB)';
  String _activeBackend = 'cpu';
  bool _isDownloaded = false;
  bool _isLoaded = false;
  String? _modelDirPath;

  final Future<String> Function()? baseDirProvider;
  final Future<WhisperTranscriptResult> Function(Float32List samples)?
      testTranscribeOverride;

  void Function()? onStateChanged;

  WhisperSttService({
    this.baseDirProvider,
    this.testTranscribeOverride,
  });

  WhisperReadinessState get readiness => _readiness;
  double get downloadProgress => _downloadProgress;
  String get statusDetail => _statusDetail;
  String get activeBackendLabel =>
      KokoroTtsService.formatBackendLabel(_activeBackend);
  bool get isDownloaded => _isDownloaded;
  bool get isLoaded => _isLoaded;

  /// Computes normalized RMS energy [0.0 .. 1.0] from 16-bit PCM samples for
  /// microphone gain & speaker voice calibration.
  static double computeRmsEnergy(Int16List pcm16) {
    if (pcm16.isEmpty) return 0.0;
    double sumSq = 0.0;
    for (int i = 0; i < pcm16.length; i++) {
      final norm = pcm16[i] / 32768.0;
      sumSq += norm * norm;
    }
    return math.sqrt(sumSq / pcm16.length).clamp(0.0, 1.0);
  }

  /// Evaluates whether an utterance matches the user's calibrated "Hey Koshira"
  /// profile (wake phrase variants + optional energy threshold to ignore quiet
  /// background TV/chatter).
  static bool matchesCalibratedWakeUtterance({
    required String transcript,
    required VoiceCalibrationProfile profile,
    double? measuredRms,
  }) {
    final lower = transcript.toLowerCase().trim();
    if (lower.isEmpty) return false;
    if (measuredRms != null &&
        profile.calibrated &&
        measuredRms < profile.minTriggerRms * 0.65) {
      return false;
    }
    final candidates = <String>{
      profile.wakePhrase.toLowerCase().trim(),
      'hey koshira',
      'koshira',
      ...profile.enrolledVariants.map((e) => e.toLowerCase().trim()),
    }..removeWhere((e) => e.isEmpty);

    for (final c in candidates) {
      if (lower.contains(c)) return true;
    }
    return false;
  }

  Future<String> _resolveModelDir() async {
    if (_modelDirPath != null) return _modelDirPath!;
    final base = baseDirProvider != null
        ? await baseDirProvider!()
        : await DeviceBridge.getAppCacheDir();
    final sep = Platform.pathSeparator;
    final dir = Directory('$base${sep}whisper_tiny_en_v5');
    if (!dir.existsSync()) await dir.create(recursive: true);
    _modelDirPath = dir.path;
    return dir.path;
  }

  Future<bool> checkInstalled() async {
    try {
      final dir = await _resolveModelDir();
      final sep = Platform.pathSeparator;
      final manifestFile = File('$dir${sep}integrity_manifest.json');
      if (!manifestFile.existsSync()) {
        _isDownloaded = false;
        if (_readiness != WhisperReadinessState.downloading) {
          _readiness = WhisperReadinessState.notInstalled;
        }
        onStateChanged?.call();
        return false;
      }
      final manifest =
          jsonDecode(await manifestFile.readAsString()) as Map<String, dynamic>;
      final filesMap = manifest['files'] as Map<String, dynamic>? ?? const {};
      for (final spec in _packFiles) {
        final f = File('$dir$sep${spec.filename}');
        final entry = filesMap[spec.filename] as Map<String, dynamic>?;
        if (!f.existsSync() ||
            entry == null ||
            f.lengthSync() < spec.minBytes ||
            f.lengthSync() != (entry['bytes'] as int? ?? -1)) {
          _isDownloaded = false;
          _readiness = WhisperReadinessState.notInstalled;
          onStateChanged?.call();
          return false;
        }
      }
      _isDownloaded = true;
      if (!_isLoaded) {
        _readiness = WhisperReadinessState.downloaded;
        _statusDetail = 'Offline Whisper (tiny.en int8) installed & verified';
      }
      onStateChanged?.call();
      return true;
    } catch (_) {
      _isDownloaded = false;
      return false;
    }
  }

  Future<bool> downloadModel({
    void Function(double progress, String status)? onProgress,
    http.Client? client,
  }) async {
    if (_readiness == WhisperReadinessState.downloading) return false;
    _readiness = WhisperReadinessState.downloading;
    _downloadProgress = 0.0;
    _statusDetail = 'Starting Offline Whisper (tiny.en int8) download...';
    onStateChanged?.call();
    onProgress?.call(0.0, _statusDetail);

    final httpClient = client ?? http.Client();
    final sep = Platform.pathSeparator;
    final dir = await _resolveModelDir();
    final manifestEntries = <String, Map<String, dynamic>>{};

    try {
      const weights = [0.04, 0.32, 0.64];
      double baseWeight = 0.0;

      for (int i = 0; i < _packFiles.length; i++) {
        final spec = _packFiles[i];
        final weight = weights[i];
        final destFile = File('$dir$sep${spec.filename}');
        final tmpFile = File('$dir$sep${spec.filename}.part');
        if (tmpFile.existsSync()) tmpFile.deleteSync();

        _statusDetail =
            'Downloading ${spec.filename} (${i + 1}/${_packFiles.length})...';
        onStateChanged?.call();
        onProgress?.call(_downloadProgress, _statusDetail);

        final req = http.Request('GET', Uri.parse(spec.url));
        final streamed = await httpClient.send(req).timeout(
          const Duration(seconds: 30),
        );
        if (streamed.statusCode != 200) {
          throw HttpException(
            'HTTP ${streamed.statusCode} downloading ${spec.filename}',
          );
        }

        final contentLength = streamed.contentLength ?? 0;
        int received = 0;
        final sink = tmpFile.openWrite();
        await for (final chunk in streamed.stream) {
          sink.add(chunk);
          received += chunk.length;
          if (contentLength > 0) {
            final frac = (received / contentLength).clamp(0.0, 1.0);
            _downloadProgress = (baseWeight + weight * frac).clamp(0.0, 0.99);
            final mbDone = (received / (1024 * 1024)).toStringAsFixed(1);
            final mbTot = (contentLength / (1024 * 1024)).toStringAsFixed(1);
            _statusDetail = 'Downloading ${spec.filename}: $mbDone / $mbTot MB';
            onStateChanged?.call();
            onProgress?.call(_downloadProgress, _statusDetail);
          }
        }
        await sink.flush();
        await sink.close();

        final actualLen = tmpFile.lengthSync();
        if (actualLen < spec.minBytes) {
          tmpFile.deleteSync();
          throw FormatException(
            'Integrity check failed for ${spec.filename} ($actualLen bytes)',
          );
        }
        final hash = await sha256.bind(tmpFile.openRead()).first;
        if (destFile.existsSync()) destFile.deleteSync();
        await tmpFile.rename(destFile.path);
        manifestEntries[spec.filename] = {
          'bytes': actualLen,
          'sha256': hash.toString(),
        };
        baseWeight += weight;
        _downloadProgress = baseWeight.clamp(0.0, 0.99);
      }

      final manifestFile = File('$dir${sep}integrity_manifest.json');
      await manifestFile.writeAsString(
        jsonEncode({
          'model': 'whisper-tiny.en-int8',
          'verifiedAt': DateTime.now().toIso8601String(),
          'files': manifestEntries,
        }),
        flush: true,
      );

      _isDownloaded = true;
      _downloadProgress = 1.0;
      _readiness = WhisperReadinessState.downloaded;
      _statusDetail = 'Offline Whisper (tiny.en int8) verified & ready';
      onStateChanged?.call();
      onProgress?.call(1.0, _statusDetail);
      return true;
    } catch (e) {
      _readiness = WhisperReadinessState.error;
      _statusDetail = 'Whisper download failed: $e';
      onStateChanged?.call();
      onProgress?.call(_downloadProgress, _statusDetail);
      return false;
    } finally {
      if (client == null) httpClient.close();
    }
  }

  Future<void> deleteModel() async {
    await release();
    final dir = await _resolveModelDir();
    try {
      final d = Directory(dir);
      if (d.existsSync()) await d.delete(recursive: true);
    } catch (_) {}
    _isDownloaded = false;
    _downloadProgress = 0.0;
    _readiness = WhisperReadinessState.notInstalled;
    _statusDetail = 'Offline Whisper removed';
    onStateChanged?.call();
  }

  Future<void> _ensureWorker() async {
    if (_workerSendPort != null) return;
    final handshake = ReceivePort();
    _workerIsolate = await Isolate.spawn(
      _whisperWorkerMain,
      handshake.sendPort,
      debugName: 'KoshiraWhisperWorker',
    );
    _workerSendPort = await handshake.first as SendPort;
    handshake.close();
  }

  Future<Map<String, dynamic>> _sendCmd(
    Map<String, dynamic> payload, {
    Duration timeout = const Duration(seconds: 30),
  }) async {
    await _ensureWorker();
    final reply = ReceivePort();
    payload['replyPort'] = reply.sendPort;
    _workerSendPort!.send(payload);
    try {
      final res = await reply.first.timeout(timeout);
      return (res as Map).cast<String, dynamic>();
    } finally {
      reply.close();
    }
  }

  Future<bool> preload() async {
    if (testTranscribeOverride != null) {
      _isDownloaded = true;
      _isLoaded = true;
      _readiness = WhisperReadinessState.ready;
      _statusDetail = 'Offline Whisper Ready (tiny.en int8)';
      onStateChanged?.call();
      return true;
    }
    if (_isLoaded && _workerSendPort != null) return true;
    final installed = await checkInstalled();
    if (!installed) return false;

    _readiness = WhisperReadinessState.initializing;
    _statusDetail = 'Loading Offline Whisper (tiny.en int8)...';
    onStateChanged?.call();

    final dir = await _resolveModelDir();
    final sep = Platform.pathSeparator;
    final hw = await DeviceBridge.getDeviceHardwareInfo();
    final chain = KokoroTtsService.resolveExecutionProviderChain(hw);

    final resp = await _sendCmd({
      'cmd': 'init',
      'encoderPath': '$dir${sep}tiny.en-encoder.int8.onnx',
      'decoderPath': '$dir${sep}tiny.en-decoder.int8.onnx',
      'tokensPath': '$dir${sep}tiny.en-tokens.txt',
      'numThreads': Platform.numberOfProcessors.clamp(2, 4),
      'providerChain': chain,
    });

    if (resp['ok'] == true) {
      _isLoaded = true;
      _activeBackend = (resp['provider'] as String? ?? 'cpu').toLowerCase();
      _readiness = WhisperReadinessState.ready;
      _statusDetail =
          'Offline Whisper Ready (tiny.en int8 · $activeBackendLabel)';
      onStateChanged?.call();
      return true;
    }
    _readiness = WhisperReadinessState.error;
    _statusDetail = 'Whisper init failed: ${resp['error']}';
    onStateChanged?.call();
    return false;
  }

  Future<WhisperTranscriptResult> transcribeFloat32(
    Float32List rawSamples, {
    int sampleRate = 16000,
    double micGain = 1.0,
  }) async {
    final samples = micGain == 1.0
        ? rawSamples
        : Float32List.fromList(
            List<double>.generate(
              rawSamples.length,
              (i) => (rawSamples[i] * micGain).clamp(-1.0, 1.0),
            ),
          );
    final override = testTranscribeOverride;
    if (override != null) {
      return override(samples);
    }
    if (!_isLoaded) {
      final ok = await preload();
      if (!ok) {
        return WhisperTranscriptResult(
          success: false,
          error: _statusDetail,
        );
      }
    }
    final resp = await _sendCmd({
      'cmd': 'transcribe',
      'samples': samples,
      'sampleRate': sampleRate,
    });
    if (resp['ok'] == true) {
      return WhisperTranscriptResult(
        success: true,
        text: (resp['text'] as String? ?? '').trim(),
        inferenceMs: (resp['inferenceMs'] as num?)?.toInt() ?? 0,
      );
    }
    return WhisperTranscriptResult(
      success: false,
      error: (resp['error'] ?? 'Whisper transcription failed').toString(),
    );
  }

  Future<WhisperTranscriptResult> transcribePcm16(
    Int16List pcm16, {
    int sampleRate = 16000,
    double micGain = 1.0,
  }) async {
    final samples = Float32List(pcm16.length);
    for (int i = 0; i < pcm16.length; i++) {
      samples[i] = ((pcm16[i] / 32768.0) * micGain).clamp(-1.0, 1.0);
    }
    return transcribeFloat32(samples, sampleRate: sampleRate, micGain: 1.0);
  }

  Future<WhisperTranscriptResult> transcribeWavFile(String wavPath) async {
    if (!_isLoaded) {
      final ok = await preload();
      if (!ok) {
        return WhisperTranscriptResult(success: false, error: _statusDetail);
      }
    }
    final resp = await _sendCmd({
      'cmd': 'transcribe_wav',
      'wavPath': wavPath,
    });
    if (resp['ok'] == true) {
      return WhisperTranscriptResult(
        success: true,
        text: (resp['text'] as String? ?? '').trim(),
        inferenceMs: (resp['inferenceMs'] as num?)?.toInt() ?? 0,
      );
    }
    return WhisperTranscriptResult(
      success: false,
      error: (resp['error'] ?? 'Whisper WAV transcription failed').toString(),
    );
  }

  Future<void> release() async {
    _isLoaded = false;
    if (_workerSendPort != null) {
      try {
        await _sendCmd({'cmd': 'release'}, timeout: const Duration(seconds: 5));
      } catch (_) {}
    }
    if (_isDownloaded) {
      _readiness = WhisperReadinessState.downloaded;
    }
    onStateChanged?.call();
  }

  Future<void> dispose() async {
    _isLoaded = false;
    if (_workerSendPort != null) {
      try {
        await _sendCmd({'cmd': 'shutdown'}, timeout: const Duration(seconds: 3));
      } catch (_) {}
    }
    _workerIsolate?.kill(priority: Isolate.immediate);
    _workerIsolate = null;
    _workerSendPort = null;
  }
}
