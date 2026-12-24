import 'package:flutter/foundation.dart';
import '../models/models.dart';
import 'kokoro_tts_service.dart';
import 'speech_manager.dart';

/// Clean facade over Koshira's centralized single-speaker [SpeechManager]:
/// - Option 1 (Default): OS / NPU Device Voice (`flutter_tts`)
/// - Option 2 (On-Demand Studio Voice): Preloaded 2-voice Kokoro (`af_heart`
///   Female / `am_michael` Male) with strict zero-fallback enforcement.
class KoshiraVoiceService {
  final SpeechManager manager;

  KoshiraVoiceService({SpeechManager? manager})
      : manager = manager ?? SpeechManager();

  KokoroTtsService get kokoro => manager.kokoro;
  bool get isSpeaking => manager.isSpeaking;
  bool get isPaused => manager.isPaused;
  int get speechEpoch => manager.speechEpoch;
  int get queuedCount => manager.queuedCount;
  String get activeVoiceLabel => manager.activeVoiceLabel;
  String get lastUsedEngine => manager.lastUsedEngine;
  String get lastDiagnostic => manager.lastDiagnostic;
  String get lastSpokenText => manager.lastSpokenText;
  bool get deviceTtsInvokedOnLastSpeech =>
      manager.deviceTtsInvokedOnLastSpeech;
  SpeechErrorState? get lastSpeechError => manager.lastError;
  KokoroReadinessState get kokoroReadiness => manager.kokoroReadiness;
  double get kokoroDownloadProgress => manager.kokoroDownloadProgress;
  String get kokoroStatusDetail => manager.kokoroStatusDetail;
  String get kokoroBackendLabel => manager.kokoroBackendLabel;
  bool get isKokoroDownloaded => manager.kokoro.isDownloaded;

  set onStateChanged(VoidCallback? cb) => manager.onStateChanged = cb;

  static int scoreVoice({
    required String name,
    required String locale,
    required KoshiraVoiceChoice choice,
  }) =>
      SpeechManager.scoreVoice(name: name, locale: locale, choice: choice);

  static Map<String, String>? pickBestVoice(
    List<Map<String, String>> voices,
    KoshiraVoiceChoice choice,
  ) =>
      SpeechManager.pickBestVoice(voices, choice);

  static String cleanForSpeech(String raw) => SpeechManager.cleanForSpeech(raw);

  Future<bool> syncKokoroPreload(KoshiraVoiceSettings settings) =>
      manager.syncKokoroPreload(settings);

  Future<bool> downloadKokoroPack({
    void Function(double progress, String status)? onProgress,
  }) =>
      manager.kokoro.downloadPack(onProgress: onProgress);

  Future<void> deleteKokoroPack() => manager.kokoro.deletePack();

  Future<void> speak(
    String text,
    KoshiraVoiceSettings settings, {
    bool enqueue = false,
    String sourceTag = 'general',
  }) {
    if (enqueue) {
      return manager.enqueue(text, settings, sourceTag: sourceTag);
    }
    return manager.play(text, settings, sourceTag: sourceTag);
  }

  Future<void> preview(KoshiraVoiceSettings settings) {
    final assistant = settings.assistantName.trim().isEmpty
        ? 'Koshira'
        : settings.assistantName.trim();
    return manager.play(
      'Hello, I am $assistant. Ready to help with your tasks, focus, and daily briefing.',
      settings,
      sourceTag: 'preview',
    );
  }

  Future<void> pause() => manager.pause();
  Future<void> resume() => manager.resume();
  Future<void> stop() => manager.stop(clearQueue: true);
  Future<void> cancelAll() => manager.cancelAll();
  Future<void> setLifecycleMuted(bool muted) => manager.setLifecycleMuted(muted);
  bool get isLifecycleMuted => manager.isLifecycleMuted;
  Future<void> retryLast({KoshiraVoiceSettings? overrideSettings}) =>
      manager.retryLast(overrideSettings: overrideSettings);
  void clearError() => manager.clearError();
  Future<void> dispose() => manager.dispose();
}
