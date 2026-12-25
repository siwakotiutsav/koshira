import 'dart:typed_data';
import '../models/models.dart';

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

class WhisperSttService {
  final Future<String> Function()? baseDirProvider;
  final Future<WhisperTranscriptResult> Function(Float32List samples)?
      testTranscribeOverride;

  void Function()? onStateChanged;

  WhisperSttService({
    this.baseDirProvider,
    this.testTranscribeOverride,
  });

  WhisperReadinessState get readiness => WhisperReadinessState.notInstalled;
  double get downloadProgress => 0.0;
  String get statusDetail => 'Offline Whisper is not supported on Web.';
  String get activeBackendLabel => 'Backend: CPU';
  bool get isDownloaded => false;
  bool get isLoaded => false;

  static double computeRmsEnergy(Int16List pcm16) => 0.0;

  static bool matchesCalibratedWakeUtterance({
    required String transcript,
    required VoiceCalibrationProfile profile,
    double? measuredRms,
  }) =>
      transcript.toLowerCase().contains(profile.wakePhrase.toLowerCase());

  Future<bool> checkInstalled() async => false;
  Future<bool> downloadModel({
    void Function(double progress, String status)? onProgress,
  }) async =>
      false;
  Future<void> deleteModel() async {}
  Future<bool> preload() async => false;
  Future<WhisperTranscriptResult> transcribeFloat32(
    Float32List samples, {
    int sampleRate = 16000,
    double micGain = 1.0,
  }) async =>
      const WhisperTranscriptResult(
        success: false,
        error: 'Offline Whisper requires a native platform.',
      );
  Future<WhisperTranscriptResult> transcribePcm16(
    Int16List pcm16, {
    int sampleRate = 16000,
    double micGain = 1.0,
  }) async =>
      const WhisperTranscriptResult(
        success: false,
        error: 'Offline Whisper requires a native platform.',
      );
  Future<WhisperTranscriptResult> transcribeWavFile(String wavPath) async =>
      const WhisperTranscriptResult(
        success: false,
        error: 'Offline Whisper requires a native platform.',
      );
  Future<void> release() async {}
  Future<void> dispose() async {}
}
