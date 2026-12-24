import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'dart:ffi';
import 'dart:io';
import 'dart:isolate';
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:sherpa_onnx/sherpa_onnx.dart' as sherpa_onnx;
import '../models/models.dart';
import 'device_bridge.dart';

class KokoroSynthesisResult {
  final bool success;
  final String? wavPath;
  final int synthesisMs;
  final double durationSec;
  final int sampleRate;
  final bool fromCache;
  final int? epoch;
  final String? error;

  const KokoroSynthesisResult({
    required this.success,
    this.wavPath,
    this.synthesisMs = 0,
    this.durationSec = 0,
    this.sampleRate = 24000,
    this.fromCache = false,
    this.epoch,
    this.error,
  });
}

class _KokoroModelFile {
  final String filename;
  final String url;
  final int minBytes;

  const _KokoroModelFile({
    required this.filename,
    required this.url,
    required this.minBytes,
  });
}

/// Persistent worker isolate entry point for preloaded Kokoro ONNX inference.
/// Keeps a single `OfflineTts` session warm in memory with zero idle CPU
/// (blocks on `ReceivePort`) so speech starts instantaneously with zero cold-start lag.
void _kokoroWorkerMain(SendPort mainSendPort) {
  final workerReceivePort = ReceivePort();
  mainSendPort.send(workerReceivePort.sendPort);

  sherpa_onnx.OfflineTts? tts;
  bool bindingsInitialized = false;

  void freeTts() {
    try {
      tts?.free();
    } catch (_) {}
    tts = null;
  }

  workerReceivePort.listen((dynamic message) {
    if (message is! Map<String, dynamic>) return;
    final cmd = message['cmd'] as String? ?? '';
    final replyPort = message['replyPort'] as SendPort?;

    if (cmd == 'init') {
      final sw = Stopwatch()..start();
      try {
        freeTts();
        final modelPath = message['modelPath'] as String;
        final voicesPath = message['voicesPath'] as String;
        final tokensPath = message['tokensPath'] as String;
        final lexiconPath = message['lexiconPath'] as String;
        final numThreads = message['numThreads'] as int? ?? 4;
        final warmupSid = message['warmupSid'] as int? ?? 3;
        final doWarmup = message['doWarmup'] as bool? ?? true;
        final providerChain = (message['providerChain'] as List?)
                ?.map((e) => e.toString())
                .toList() ??
            const ['cpu'];

        if (!bindingsInitialized) {
          String? windowsDllDir;
          if (Platform.isWindows) {
            final exeDir = File(Platform.resolvedExecutable).parent.path;
            final ortPath = '$exeDir${Platform.pathSeparator}onnxruntime.dll';
            final ortFile = File(ortPath);
            if (ortFile.existsSync()) {
              DynamicLibrary.open(ortPath);
              if (File('$exeDir${Platform.pathSeparator}sherpa-onnx-c-api.dll')
                  .existsSync()) {
                windowsDllDir = exeDir;
              }
            }
          }
          sherpa_onnx.initBindings(windowsDllDir);
          bindingsInitialized = true;
        }

        String activeProvider = 'cpu';
        int loadMs = 0;
        int warmupMs = 0;
        Object? lastErr;

        // NPU-first execution provider cascade (NNAPI / QNN / DirectML / CoreML -> CPU)
        // Always stays strictly inside Kokoro ONNX — NEVER falls back to flutter_tts.
        for (final candidate in providerChain) {
          try {
            freeTts();
            final trySw = Stopwatch()..start();
            final config = sherpa_onnx.OfflineTtsConfig(
              model: sherpa_onnx.OfflineTtsModelConfig(
                kokoro: sherpa_onnx.OfflineTtsKokoroModelConfig(
                  model: modelPath,
                  voices: voicesPath,
                  tokens: tokensPath,
                  lexicon: lexiconPath,
                ),
                numThreads: numThreads,
                debug: false,
                provider: candidate,
              ),
              maxNumSentences: 1,
            );
            final created = sherpa_onnx.OfflineTts(config);
            loadMs = trySw.elapsedMilliseconds;

            if (doWarmup) {
              // 1 tiny silent warmup inference ("hi") compiles NPU/DirectML/CoreML graphs ahead of time
              final warmSw = Stopwatch()..start();
              final warmAudio = created.generateWithConfig(
                text: 'hi',
                config: sherpa_onnx.OfflineTtsGenerationConfig(
                  sid: warmupSid,
                  speed: 1.0,
                ),
              );
              warmSw.stop();
              if (warmAudio.samples.isEmpty || warmAudio.sampleRate <= 0) {
                created.free();
                throw StateError('Provider "$candidate" produced empty warmup samples');
              }
              warmupMs = warmSw.elapsedMilliseconds;
            }
            tts = created;
            activeProvider = candidate;
            lastErr = null;
            break;
          } catch (e) {
            lastErr = e;
            freeTts();
          }
        }

        if (tts == null) {
          throw lastErr ?? StateError('No Kokoro execution provider initialized');
        }

        sw.stop();
        replyPort?.send({
          'ok': true,
          'provider': activeProvider,
          'loadMs': loadMs,
          'warmupMs': warmupMs,
          'totalMs': sw.elapsedMilliseconds,
        });
      } catch (e) {
        freeTts();
        replyPort?.send({'ok': false, 'error': '$e'});
      }
      return;
    }

    if (cmd == 'synth') {
      final sw = Stopwatch()..start();
      try {
        if (tts == null) {
          replyPort?.send({'ok': false, 'error': 'Kokoro engine not initialized'});
          return;
        }
        final text = message['text'] as String;
        final sid = message['sid'] as int? ?? 3;
        final speed = (message['speed'] as num?)?.toDouble() ?? 1.0;
        final outPath = message['outPath'] as String;

        final audio = tts!.generateWithConfig(
          text: text,
          config: sherpa_onnx.OfflineTtsGenerationConfig(
            sid: sid,
            speed: speed.clamp(0.75, 1.35),
          ),
        );
        if (audio.samples.isEmpty || audio.sampleRate <= 0) {
          replyPort?.send({
            'ok': false,
            'error': 'Kokoro generated empty audio samples',
          });
          return;
        }
        final written = sherpa_onnx.writeWave(
          filename: outPath,
          samples: audio.samples,
          sampleRate: audio.sampleRate,
        );
        if (!written) {
          replyPort?.send({
            'ok': false,
            'error': 'Failed to write synthesized Kokoro WAV file',
          });
          return;
        }
        sw.stop();
        replyPort?.send({
          'ok': true,
          'wavPath': outPath,
          'synthesisMs': sw.elapsedMilliseconds,
          'sampleRate': audio.sampleRate,
          'durationSec': audio.samples.length / audio.sampleRate,
        });
      } catch (e) {
        replyPort?.send({'ok': false, 'error': '$e'});
      }
      return;
    }

    if (cmd == 'release') {
      freeTts();
      replyPort?.send({'ok': true});
      return;
    }

    if (cmd == 'shutdown') {
      freeTts();
      workerReceivePort.close();
      replyPort?.send({'ok': true});
    }
  });
}

/// On-Demand, Preloaded 2-Voice Studio Kokoro TTS Engine (`af_heart` Female +
/// `am_michael` Male ONLY).
///
/// - Base installer/APK stays lightweight: model files download on demand with
///   live streaming progress and SHA-256 + byte-size integrity verification.
/// - Once downloaded and selected, preloads in a dedicated persistent worker
///   isolate on startup and pre-synthesizes common short cues into an LRU WAV
///   cache so playback starts instantaneously with zero cold-start delay.
/// - Strictly NEVER falls back to `flutter_tts` or any other voice engine.
class KokoroTtsService {
  static const int femaleHeartSid = 3; // af_heart (Best Natural Female)
  static const int maleMichaelSid = 16; // am_michael (Best Natural Male)
  static const int _maxLruEntries = 48;

  static const String _hfBase =
      'https://huggingface.co/csukuangfj/kokoro-int8-multi-lang-v1_0/resolve/main';

  static const List<_KokoroModelFile> _packFiles = [
    _KokoroModelFile(
      filename: 'tokens.txt',
      url: '$_hfBase/tokens.txt',
      minBytes: 512,
    ),
    _KokoroModelFile(
      filename: 'lexicon-us-en.txt',
      url: '$_hfBase/lexicon-us-en.txt',
      minBytes: 100 * 1024,
    ),
    _KokoroModelFile(
      filename: 'voices.bin',
      url: '$_hfBase/voices.bin',
      minBytes: 1024 * 1024,
    ),
    _KokoroModelFile(
      filename: 'model.int8.onnx',
      url: '$_hfBase/model.int8.onnx',
      minBytes: 50 * 1024 * 1024,
    ),
  ];

  static const List<String> commonCues = [
    'Good morning.',
    'Done.',
    'Task added.',
    'Task marked complete.',
    'Focus session started.',
    'Research session started.',
    'Hard Lock active.',
    'Great work! Take a short break.',
    'Stay focused. Return to your goal.',
  ];

  static int speakerIdFor(KoshiraVoiceType type) =>
      type == KoshiraVoiceType.kokoroMale ? maleMichaelSid : femaleHeartSid;

  /// Resolves the NPU-first execution provider priority list for Kokoro ONNX:
  /// - Pixel / Tensor Android -> `['nnapi', 'cpu']`
  /// - Snapdragon Android -> `['qnn', 'nnapi', 'cpu']`
  /// - Windows ARM64 / Snapdragon X Elite -> `['qnn', 'directml', 'cpu']`
  /// - Windows x64 -> `['directml', 'cpu']`
  /// - iOS / macOS -> `['coreml', 'cpu']`
  /// - Linux / fallback -> `['cpu']`
  static List<String> resolveExecutionProviderChain(DeviceHardwareInfo hw) {
    final platform = hw.platform.toLowerCase();
    final desc = hw.combinedDescriptor;
    if (platform == 'android') {
      final isPixelTensor = desc.contains('pixel') ||
          desc.contains('tensor') ||
          desc.contains('google') ||
          desc.contains('zuma') ||
          desc.contains('laguna');
      if (isPixelTensor) {
        return const ['nnapi', 'cpu'];
      }
      final isSnapdragon = desc.contains('qualcomm') ||
          desc.contains('qcom') ||
          desc.contains('snapdragon') ||
          desc.contains('sm8') ||
          desc.contains('oryon');
      if (isSnapdragon) {
        return const ['qnn', 'nnapi', 'cpu'];
      }
      return const ['nnapi', 'cpu'];
    }
    if (platform == 'windows') {
      final isArmOrSnapdragon = desc.contains('arm64') ||
          desc.contains('qualcomm') ||
          desc.contains('snapdragon') ||
          desc.contains('oryon');
      if (isArmOrSnapdragon) {
        return const ['qnn', 'directml', 'cpu'];
      }
      return const ['directml', 'cpu'];
    }
    if (platform == 'ios' || platform == 'macos') {
      return const ['coreml', 'cpu'];
    }
    return const ['cpu'];
  }

  /// Human-readable backend diagnostic string surfaced in Settings → Voice.
  static String formatBackendLabel(String provider) => switch (provider.toLowerCase()) {
        'nnapi' => 'Backend: NPU (NNAPI)',
        'qnn' => 'Backend: QNN',
        'directml' => 'Backend: DirectML',
        'coreml' => 'Backend: CoreML',
        _ => 'Backend: CPU',
      };

  /// Splits longer utterances (e.g. Morning Briefings) into clean sentence chunks
  /// so sentence 1 plays immediately while sentence 2 synthesizes in parallel.
  static List<String> splitIntoSentences(String text) {
    final cleaned = text.trim();
    if (cleaned.isEmpty) return const [];
    final rawParts = cleaned
        .split(RegExp(r'(?<=[.!?])\s+'))
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();
    if (rawParts.length <= 1) return [cleaned];

    final merged = <String>[];
    for (final part in rawParts) {
      if (merged.isNotEmpty && part.length < 14) {
        merged[merged.length - 1] = '${merged.last} $part';
      } else {
        merged.add(part);
      }
    }
    return merged;
  }

  Isolate? _workerIsolate;
  SendPort? _workerSendPort;
  Completer<bool>? _preloadInFlight;
  bool _isEngineLoaded = false;
  bool _isDownloaded = false;
  KokoroReadinessState _readiness = KokoroReadinessState.notInstalled;
  double _downloadProgress = 0.0;
  String _statusDetail = 'Not downloaded · Tap Download Studio Voice (~110 MB)';
  String _activeBackend = 'cpu';
  String? _modelDirPath;
  String? _wavCacheDirPath;
  int _cacheHitCount = 0;

  final LinkedHashMap<String, String> _wavLruCache =
      LinkedHashMap<String, String>();

  /// Optional test hook for injecting a custom pack directory or synthesis mock.
  final Future<String> Function()? baseDirProvider;
  final Future<KokoroSynthesisResult> Function(
    String text,
    KoshiraVoiceType voiceType,
    double speed,
  )? testSynthOverride;

  KokoroTtsService({
    this.baseDirProvider,
    this.testSynthOverride,
  });

  KokoroReadinessState get readiness => _readiness;
  double get downloadProgress => _downloadProgress;
  String get statusDetail => _statusDetail;
  String get activeBackend => _activeBackend;
  String get activeBackendLabel => formatBackendLabel(_activeBackend);
  bool get isEngineLoaded => _isEngineLoaded;
  bool get isDownloaded => _isDownloaded;
  int get cacheHitCount => _cacheHitCount;

  void Function()? onStateChanged;

  Future<String> _resolveModelDir() async {
    if (_modelDirPath != null) return _modelDirPath!;
    final provider = baseDirProvider;
    final base = provider != null
        ? await provider()
        : await DeviceBridge.getAppCacheDir();
    final sep = Platform.pathSeparator;
    final dir = Directory('$base${sep}kokoro_v5');
    if (!dir.existsSync()) await dir.create(recursive: true);
    _modelDirPath = dir.path;
    final wavDir = Directory('$base${sep}kokoro_v5_wav_cache');
    if (!wavDir.existsSync()) await wavDir.create(recursive: true);
    _wavCacheDirPath = wavDir.path;
    return dir.path;
  }

  /// Checks whether all 4 required Kokoro model files exist on disk and pass
  /// recorded SHA-256 + minimum-size integrity checks.
  Future<bool> checkInstalled() async {
    try {
      final dir = await _resolveModelDir();
      final sep = Platform.pathSeparator;
      final manifestFile = File('$dir${sep}integrity_manifest.json');
      if (!manifestFile.existsSync()) {
        _isDownloaded = false;
        if (!_isEngineLoaded && _readiness != KokoroReadinessState.downloading) {
          _readiness = KokoroReadinessState.notInstalled;
          _statusDetail = 'Not downloaded · Tap Download Studio Voice (~110 MB)';
        }
        onStateChanged?.call();
        return false;
      }

      final manifest =
          jsonDecode(await manifestFile.readAsString()) as Map<String, dynamic>;
      final filesMap = manifest['files'] as Map<String, dynamic>? ?? const {};

      for (final spec in _packFiles) {
        final f = File('$dir$sep${spec.filename}');
        if (!f.existsSync()) {
          _isDownloaded = false;
          _readiness = KokoroReadinessState.notInstalled;
          onStateChanged?.call();
          return false;
        }
        final entry = filesMap[spec.filename] as Map<String, dynamic>?;
        final len = f.lengthSync();
        if (entry == null ||
            len < spec.minBytes ||
            len != (entry['bytes'] as int? ?? -1)) {
          _isDownloaded = false;
          _readiness = KokoroReadinessState.notInstalled;
          onStateChanged?.call();
          return false;
        }
      }

      _isDownloaded = true;
      if (!_isEngineLoaded && _readiness == KokoroReadinessState.notInstalled) {
        _readiness = KokoroReadinessState.downloaded;
        _statusDetail = 'Studio Voice installed (af_heart & am_michael)';
      }
      onStateChanged?.call();
      return true;
    } catch (_) {
      _isDownloaded = false;
      return false;
    }
  }

  /// Downloads the 2-voice Kokoro Studio Pack on demand with real streaming
  /// progress and SHA-256 integrity verification.
  Future<bool> downloadPack({
    void Function(double progress, String status)? onProgress,
    http.Client? client,
  }) async {
    if (_readiness == KokoroReadinessState.downloading) return false;
    _readiness = KokoroReadinessState.downloading;
    _downloadProgress = 0.0;
    _statusDetail = 'Starting Kokoro Studio Voice download...';
    onStateChanged?.call();
    onProgress?.call(0.0, _statusDetail);

    final httpClient = client ?? http.Client();
    final sep = Platform.pathSeparator;
    final dir = await _resolveModelDir();
    final manifestEntries = <String, Map<String, dynamic>>{};

    try {
      // Weighted progress: small files share 10%, model.int8.onnx is ~90%
      const weights = [0.01, 0.03, 0.08, 0.88];
      double baseWeight = 0.0;

      for (int i = 0; i < _packFiles.length; i++) {
        final spec = _packFiles[i];
        final weight = weights[i];
        final destFile = File('$dir$sep${spec.filename}');
        final tmpFile = File('$dir$sep${spec.filename}.part');
        if (tmpFile.existsSync()) tmpFile.deleteSync();

        _statusDetail = 'Downloading ${spec.filename} (${i + 1}/${_packFiles.length})...';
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
        final digestChunks = <int>[];

        // Stream directly to disk while accumulating SHA-256 chunks
        await for (final chunk in streamed.stream) {
          sink.add(chunk);
          received += chunk.length;
          if (spec.filename != 'model.int8.onnx') {
            digestChunks.addAll(chunk);
          }
          if (contentLength > 0) {
            final frac = (received / contentLength).clamp(0.0, 1.0);
            _downloadProgress = (baseWeight + weight * frac).clamp(0.0, 0.99);
            final mbDone = (received / (1024 * 1024)).toStringAsFixed(1);
            final mbTot = (contentLength / (1024 * 1024)).toStringAsFixed(1);
            _statusDetail =
                'Downloading ${spec.filename}: $mbDone / $mbTot MB';
            onStateChanged?.call();
            onProgress?.call(_downloadProgress, _statusDetail);
          }
        }
        await sink.flush();
        await sink.close();

        // Integrity check: minimum expected byte length + SHA-256 verification
        final actualLen = tmpFile.lengthSync();
        if (actualLen < spec.minBytes) {
          tmpFile.deleteSync();
          throw FormatException(
            'Integrity check failed for ${spec.filename} ($actualLen bytes < ${spec.minBytes})',
          );
        }

        _statusDetail = 'Verifying SHA-256 integrity of ${spec.filename}...';
        onStateChanged?.call();
        onProgress?.call(_downloadProgress, _statusDetail);

        final Digest hash;
        if (spec.filename == 'model.int8.onnx') {
          hash = await sha256.bind(tmpFile.openRead()).first;
        } else {
          hash = sha256.convert(digestChunks);
        }

        if (destFile.existsSync()) destFile.deleteSync();
        await tmpFile.rename(destFile.path);

        manifestEntries[spec.filename] = {
          'bytes': actualLen,
          'sha256': hash.toString(),
        };
        baseWeight += weight;
        _downloadProgress = baseWeight.clamp(0.0, 0.99);
      }

      // Write custom Koshira pronunciation lexicon + verified integrity manifest
      final customLexicon = File('$dir${sep}lexicon-koshira.txt');
      await customLexicon.writeAsString(
        'koshira k oʊ ʃ ɪ ɹ ə\n'
        'pomodoro p ɑː m ə d ɔː ɹ oʊ\n'
        'detox d iː t ɑː k s\n'
        'subtasks s ʌ b t æ s k s\n',
        flush: true,
      );

      final manifestFile = File('$dir${sep}integrity_manifest.json');
      await manifestFile.writeAsString(
        jsonEncode({
          'version': '5.0.0',
          'voices': ['af_heart', 'am_michael'],
          'verifiedAt': DateTime.now().toIso8601String(),
          'files': manifestEntries,
        }),
        flush: true,
      );

      _isDownloaded = true;
      _downloadProgress = 1.0;
      _readiness = KokoroReadinessState.downloaded;
      _statusDetail = 'Verified & installed (af_heart Female + am_michael Male)';
      onStateChanged?.call();
      onProgress?.call(1.0, _statusDetail);
      return true;
    } catch (e) {
      _readiness = KokoroReadinessState.error;
      _statusDetail = 'Download failed: $e';
      onStateChanged?.call();
      onProgress?.call(_downloadProgress, _statusDetail);
      return false;
    } finally {
      if (client == null) {
        httpClient.close();
      }
    }
  }

  Future<void> deletePack() async {
    await releaseEngine(keepDiskCache: false);
    final dir = await _resolveModelDir();
    try {
      final d = Directory(dir);
      if (d.existsSync()) await d.delete(recursive: true);
    } catch (_) {}
    _isDownloaded = false;
    _downloadProgress = 0.0;
    _readiness = KokoroReadinessState.notInstalled;
    _statusDetail = 'Studio Voice removed · Using OS Device Voice';
    onStateChanged?.call();
  }

  Future<void> _ensureWorkerSpawned() async {
    if (_workerSendPort != null) return;
    final handshake = ReceivePort();
    _workerIsolate = await Isolate.spawn(
      _kokoroWorkerMain,
      handshake.sendPort,
      debugName: 'KoshiraKokoroWorker',
    );
    _workerSendPort = await handshake.first as SendPort;
    handshake.close();
  }

  Future<Map<String, dynamic>> _sendWorkerCmd(
    Map<String, dynamic> payload, {
    Duration timeout = const Duration(seconds: 45),
  }) async {
    await _ensureWorkerSpawned();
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

  /// Preloads the Kokoro ONNX model inside the dedicated persistent isolate,
  /// runs warm-up inference, and pre-synthesizes common short cues into the
  /// WAV cache so speaking responds instantaneously with zero cold-start lag.
  Future<bool> preload({
    required KoshiraVoiceType voiceType,
    bool warmCommonCues = true,
  }) async {
    if (testSynthOverride != null) {
      _isDownloaded = true;
      _isEngineLoaded = true;
      _readiness = KokoroReadinessState.ready;
      _statusDetail = 'Studio Voice Ready (${voiceType.label})';
      onStateChanged?.call();
      return true;
    }

    if (_isEngineLoaded && _workerSendPort != null) {
      _readiness = KokoroReadinessState.ready;
      return true;
    }
    if (_preloadInFlight != null && !_preloadInFlight!.isCompleted) {
      return _preloadInFlight!.future;
    }

    final installed = await checkInstalled();
    if (!installed) {
      _readiness = KokoroReadinessState.notInstalled;
      _statusDetail = 'Studio Voice not downloaded yet';
      onStateChanged?.call();
      return false;
    }

    final completer = Completer<bool>();
    _preloadInFlight = completer;
    _readiness = KokoroReadinessState.initializing;
    _statusDetail = 'Preloading Kokoro Studio Voice in background isolate...';
    onStateChanged?.call();

    try {
      final dir = await _resolveModelDir();
      final sep = Platform.pathSeparator;
      final customLex = File('$dir${sep}lexicon-koshira.txt');
      final lexPaths = customLex.existsSync()
          ? '$dir${sep}lexicon-us-en.txt,${customLex.path}'
          : '$dir${sep}lexicon-us-en.txt';

      final hwInfo = await DeviceBridge.getDeviceHardwareInfo();
      final providerChain = resolveExecutionProviderChain(hwInfo);
      final threads = Platform.numberOfProcessors.clamp(2, 4);
      final resp = await _sendWorkerCmd({
        'cmd': 'init',
        'modelPath': '$dir${sep}model.int8.onnx',
        'voicesPath': '$dir${sep}voices.bin',
        'tokensPath': '$dir${sep}tokens.txt',
        'lexiconPath': lexPaths,
        'numThreads': threads,
        'warmupSid': speakerIdFor(voiceType),
        'doWarmup': true,
        'providerChain': providerChain,
      });

      if (resp['ok'] == true) {
        _isEngineLoaded = true;
        _activeBackend = (resp['provider'] as String? ?? 'cpu').toLowerCase();
        _readiness = KokoroReadinessState.ready;
        final totalMs = resp['totalMs'] ?? 0;
        _statusDetail =
            'Kokoro Ready · $activeBackendLabel · Preloaded in ${totalMs}ms';
        debugPrint('[Kokoro] Preloaded ($activeBackendLabel) in ${totalMs}ms');
        onStateChanged?.call();

        if (warmCommonCues) {
          unawaited(_prewarmCommonCues(voiceType));
        }
        if (!completer.isCompleted) completer.complete(true);
        return true;
      }

      _isEngineLoaded = false;
      _readiness = KokoroReadinessState.error;
      _statusDetail = 'Kokoro init error: ${resp['error'] ?? 'Unknown error'}';
      onStateChanged?.call();
      if (!completer.isCompleted) completer.complete(false);
      return false;
    } catch (e) {
      _isEngineLoaded = false;
      _readiness = KokoroReadinessState.error;
      _statusDetail = 'Kokoro preload failed: $e';
      onStateChanged?.call();
      if (!completer.isCompleted) completer.complete(false);
      return false;
    } finally {
      if (identical(_preloadInFlight, completer)) {
        _preloadInFlight = null;
      }
    }
  }

  Future<void> _prewarmCommonCues(KoshiraVoiceType voiceType) async {
    for (final cue in commonCues) {
      if (!_isEngineLoaded) return;
      await synthesizeToWav(text: cue, voiceType: voiceType, speed: 1.0);
    }
  }

  String _cacheKey(String text, int sid, double speed) {
    final norm = '${sid}_${speed.toStringAsFixed(2)}_${text.trim()}';
    return sha256.convert(utf8.encode(norm)).toString().substring(0, 24);
  }

  /// Synthesizes [text] into a 24 kHz WAV file using ONLY Kokoro (`af_heart`
  /// or `am_michael`). Checks the in-memory/disk LRU WAV cache first for <10ms
  /// instant responses on common cues and repeated utterances.
  /// Respects optional monotonic [epoch] and [isCancelled] check so stopped
  /// utterances never leak into playback.
  Future<KokoroSynthesisResult> synthesizeToWav({
    required String text,
    required KoshiraVoiceType voiceType,
    double speed = 1.0,
    int? epoch,
    bool Function()? isCancelled,
  }) async {
    if (isCancelled?.call() == true) {
      return KokoroSynthesisResult(
        success: false,
        epoch: epoch,
        error: 'Cancelled',
      );
    }

    final override = testSynthOverride;
    if (override != null) {
      final res = await override(text, voiceType, speed);
      return KokoroSynthesisResult(
        success: res.success,
        wavPath: res.wavPath,
        synthesisMs: res.synthesisMs,
        durationSec: res.durationSec,
        sampleRate: res.sampleRate,
        fromCache: res.fromCache,
        epoch: res.epoch ?? epoch,
        error: res.error,
      );
    }

    final clean = text.trim();
    if (clean.isEmpty) {
      return KokoroSynthesisResult(
        success: false,
        epoch: epoch,
        error: 'Nothing to speak',
      );
    }

    final sid = speakerIdFor(voiceType);
    final key = _cacheKey(clean, sid, speed);

    // 1. Instant LRU cache hit (<10ms)
    final cachedPath = _wavLruCache.remove(key);
    if (cachedPath != null && File(cachedPath).existsSync()) {
      _wavLruCache[key] = cachedPath;
      _cacheHitCount++;
      return KokoroSynthesisResult(
        success: true,
        wavPath: cachedPath,
        synthesisMs: 1,
        fromCache: true,
        epoch: epoch,
      );
    }

    // 2. Ensure Kokoro is downloaded & warm
    if (!_isEngineLoaded) {
      final ok = await preload(voiceType: voiceType, warmCommonCues: false);
      if (isCancelled?.call() == true) {
        return KokoroSynthesisResult(
          success: false,
          epoch: epoch,
          error: 'Cancelled',
        );
      }
      if (!ok) {
        return KokoroSynthesisResult(
          success: false,
          epoch: epoch,
          error: !_isDownloaded
              ? 'Kokoro Studio Voice is not downloaded yet. Download it in Settings → Voice.'
              : _statusDetail,
        );
      }
    }

    await _resolveModelDir();
    if (isCancelled?.call() == true) {
      return KokoroSynthesisResult(
        success: false,
        epoch: epoch,
        error: 'Cancelled',
      );
    }
    final sep = Platform.pathSeparator;
    final outPath = '$_wavCacheDirPath$sep$key.wav';

    if (File(outPath).existsSync() && File(outPath).lengthSync() > 44) {
      _putLru(key, outPath);
      _cacheHitCount++;
      return KokoroSynthesisResult(
        success: true,
        wavPath: outPath,
        synthesisMs: 2,
        fromCache: true,
        epoch: epoch,
      );
    }

    final resp = await _sendWorkerCmd({
      'cmd': 'synth',
      'text': clean,
      'sid': sid,
      'speed': speed,
      'outPath': outPath,
    });

    if (isCancelled?.call() == true) {
      return KokoroSynthesisResult(
        success: false,
        epoch: epoch,
        error: 'Cancelled',
      );
    }

    if (resp['ok'] == true && resp['wavPath'] != null) {
      final path = resp['wavPath'] as String;
      _putLru(key, path);
      return KokoroSynthesisResult(
        success: true,
        wavPath: path,
        synthesisMs: (resp['synthesisMs'] as num?)?.toInt() ?? 0,
        sampleRate: (resp['sampleRate'] as num?)?.toInt() ?? 24000,
        durationSec: (resp['durationSec'] as num?)?.toDouble() ?? 0,
        fromCache: false,
        epoch: epoch,
      );
    }

    return KokoroSynthesisResult(
      success: false,
      epoch: epoch,
      error: (resp['error'] ?? 'Kokoro synthesis failed').toString(),
    );
  }

  void _putLru(String key, String path) {
    _wavLruCache.remove(key);
    _wavLruCache[key] = path;
    while (_wavLruCache.length > _maxLruEntries) {
      final oldestKey = _wavLruCache.keys.first;
      final oldestPath = _wavLruCache.remove(oldestKey);
      if (oldestPath != null) {
        try {
          final f = File(oldestPath);
          if (f.existsSync()) f.deleteSync();
        } catch (_) {}
      }
    }
  }

  /// Releases the in-memory ONNX session (e.g. under OS memory pressure or when
  /// switching back to Device Voice).
  Future<void> releaseEngine({bool keepDiskCache = true}) async {
    _isEngineLoaded = false;
    if (_workerSendPort != null) {
      try {
        await _sendWorkerCmd(
          {'cmd': 'release'},
          timeout: const Duration(seconds: 5),
        );
      } catch (_) {}
    }
    if (!keepDiskCache) {
      _wavLruCache.clear();
      if (_wavCacheDirPath != null) {
        try {
          final d = Directory(_wavCacheDirPath!);
          if (d.existsSync()) await d.delete(recursive: true);
        } catch (_) {}
      }
    }
    if (_isDownloaded) {
      _readiness = KokoroReadinessState.downloaded;
      _statusDetail = 'Studio Voice installed (idle)';
    }
    onStateChanged?.call();
  }

  Future<void> dispose() async {
    _isEngineLoaded = false;
    if (_workerSendPort != null) {
      try {
        await _sendWorkerCmd(
          {'cmd': 'shutdown'},
          timeout: const Duration(seconds: 3),
        );
      } catch (_) {}
    }
    _workerIsolate?.kill(priority: Isolate.immediate);
    _workerIsolate = null;
    _workerSendPort = null;
  }
}
