import 'package:flutter/foundation.dart';
import '../models/models.dart';
import 'gemini_live_service.dart';
import 'speech_manager.dart';

/// Lean facade over Koshira's centralized [SpeechManager]:
/// - Option 1: Gemini Multimodal Live API (BYOK, push-to-talk / active session only)
/// - Option 2 (Default / Fallback): Highest-quality installed OS natural voice (`flutter_tts`)
class KoshiraVoiceService {
  final SpeechManager manager = SpeechManager();

  GeminiLiveService get geminiLive => manager.geminiLive;
  bool get isSpeaking => manager.isSpeaking;
  bool get isPaused => manager.isPaused;
  int get queuedCount => manager.queuedCount;
  String get activeVoiceLabel => manager.activeVoiceLabel;
  String get lastUsedEngine => manager.lastUsedEngine;
  String get lastDiagnostic => manager.lastDiagnostic;
  String get lastSpokenText => manager.lastSpokenText;
  bool get usedFallbackOnLastSpeech => manager.usedFallbackOnLastSpeech;
  SpeechErrorState? get lastSpeechError => manager.lastError;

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

  Future<void> speak(
    String text,
    KoshiraVoiceSettings settings, {
    String geminiApiKey = '',
    bool enqueue = false,
    String sourceTag = 'general',
  }) {
    if (enqueue) {
      return manager.enqueue(
        text,
        settings,
        geminiApiKey: geminiApiKey,
        sourceTag: sourceTag,
      );
    }
    return manager.play(
      text,
      settings,
      geminiApiKey: geminiApiKey,
      sourceTag: sourceTag,
    );
  }

  Future<void> preview(
    KoshiraVoiceSettings settings, {
    String geminiApiKey = '',
  }) {
    final assistant = settings.assistantName.trim().isEmpty
        ? 'Koshira'
        : settings.assistantName.trim();
    return manager.play(
      'Hello, I am $assistant. Ready to help with your tasks, calendar, and research.',
      settings,
      geminiApiKey: geminiApiKey,
      sourceTag: 'preview',
    );
  }

  Future<void> pause() => manager.pause();
  Future<void> resume() => manager.resume();
  Future<void> stop() => manager.stop(clearQueue: true);
  Future<void> cancelAll() => manager.cancelAll();
  Future<void> setLifecycleMuted(bool muted) => manager.setLifecycleMuted(muted);
  bool get isLifecycleMuted => manager.isLifecycleMuted;
  Future<bool> prewarmGeminiLiveIfEligible(
    KoshiraVoiceSettings settings, {
    required String geminiApiKey,
  }) =>
      manager.prewarmGeminiLiveIfEligible(
        settings,
        geminiApiKey: geminiApiKey,
      );
  Future<void> retryLast({
    KoshiraVoiceSettings? overrideSettings,
    String? overrideGeminiKey,
  }) =>
      manager.retryLast(
        overrideSettings: overrideSettings,
        overrideGeminiKey: overrideGeminiKey,
      );
  void clearError() => manager.clearError();
  Future<void> dispose() => manager.dispose();
}
