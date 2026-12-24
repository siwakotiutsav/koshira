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

class KokoroTtsService {
  static const int femaleSpeakerId = 3; // af_heart
  static const int maleSpeakerId = 16; // am_michael

  static int speakerIdFor(KoshiraVoiceType voiceType) =>
      voiceType == KoshiraVoiceType.kokoroMale
          ? maleSpeakerId
          : femaleSpeakerId;

  static List<String> resolveExecutionProviderChain(DeviceHardwareInfo hw) =>
      const ['cpu'];

  static String formatBackendLabel(String provider) => switch (provider.toLowerCase()) {
        'nnapi' => 'Backend: NPU (NNAPI)',
        'qnn' => 'Backend: QNN',
        'directml' => 'Backend: DirectML',
        'coreml' => 'Backend: CoreML',
        _ => 'Backend: CPU',
      };

  static List<String> splitIntoSentences(String text) {
    final cleaned = text.trim();
    if (cleaned.isEmpty) return const [];
    return cleaned
        .split(RegExp(r'(?<=[.!?])\s+'))
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();
  }

  static const List<String> commonCues = [
    'Good morning.',
    'Focus session started.',
    'Research session started.',
    'Great work! Take a short break.',
    'Stay focused. Return to your goal.',
  ];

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

  KokoroReadinessState get readiness => KokoroReadinessState.notInstalled;
  double get downloadProgress => 0.0;
  String get statusDetail => 'Studio Voice (Kokoro) is not supported on Web.';
  String get activeBackend => 'cpu';
  String get activeBackendLabel => 'Backend: CPU';
  bool get isEngineLoaded => false;
  bool get isDownloaded => false;
  int get cacheHitCount => 0;

  void Function()? onStateChanged;

  Future<bool> checkInstalled() async => false;

  Future<bool> downloadPack({
    void Function(double progress, String status)? onProgress,
  }) async =>
      false;

  Future<void> deletePack() async {}

  Future<bool> preload({
    required KoshiraVoiceType voiceType,
    bool warmCommonCues = true,
  }) async =>
      false;

  Future<KokoroSynthesisResult> synthesizeToWav({
    required String text,
    required KoshiraVoiceType voiceType,
    double speed = 1.0,
    int? epoch,
    bool Function()? isCancelled,
  }) async =>
      KokoroSynthesisResult(
        success: false,
        epoch: epoch,
        error: 'Kokoro Studio Voice requires native Android, iOS, Windows, macOS, or Linux.',
      );

  Future<void> releaseEngine({bool keepDiskCache = true}) async {}

  Future<void> dispose() async {}
}
