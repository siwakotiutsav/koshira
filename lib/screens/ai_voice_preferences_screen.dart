import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../models/models.dart';
import '../services/whisper_stt_service.dart';
import '../state/aura_provider.dart';
import '../theme/aura_theme.dart';
import '../utils/vad_state_machine.dart';
import 'ai_assistant_screen.dart';
import 'wake_word_calibration_screen.dart';

/// Clear, concise BYOK setup card for Gemini Productivity AI.
class GeminiByokGuideCard extends StatelessWidget {
  const GeminiByokGuideCard({super.key});

  @override
  Widget build(BuildContext context) {
    final aura = context.aura;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: aura.primaryAccent.withValues(alpha: 0.09),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: aura.glassBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.key_rounded, size: 17, color: aura.primaryAccent),
              const SizedBox(width: 8),
              Text(
                'Gemini Productivity AI (Optional BYOK)',
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          const Text(
            '1. Get a free API key from Google AI Studio (aistudio.google.com).\n'
            '2. Free Tier will NOT auto-charge without billing (returns HTTP 429 on limit).\n'
            '3. Your key is stored strictly on-device in platform secure storage (Android Keystore / Windows DPAPI).',
            style: TextStyle(fontSize: 12, height: 1.45),
          ),
        ],
      ),
    );
  }
}

/// Settings → AI Preferences: Strictly scoped Koshira Productivity AI (Gemini BYOK).
class AiPreferencesScreen extends StatelessWidget {
  const AiPreferencesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AuraProvider>();
    final ai = provider.aiSettings;
    final privacy = provider.privacyMode;
    final aura = context.aura;

    return Scaffold(
      appBar: AppBar(title: const Text('AI Preferences')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Koshira Productivity AI (Google Gemini)',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Scoped strictly to Koshira productivity workflows: Tasks, Calendar, Reminders, Research Mode, and Detox Mode. Built-in offline actions work with zero API key.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 12),
                  const GeminiByokGuideCard(),
                  const SizedBox(height: 12),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: FilledButton.tonalIcon(
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => const AiAssistantScreen(),
                        ),
                      ),
                      icon: const Icon(Icons.auto_awesome_rounded, size: 18),
                      label: const Text('Open Productivity Assistant'),
                    ),
                  ),
                  const SizedBox(height: 14),
                  DropdownButtonFormField<ExecutionPrivacyMode>(
                    initialValue: privacy,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Privacy & Execution Mode',
                    ),
                    items: ExecutionPrivacyMode.values
                        .map(
                          (m) => DropdownMenuItem(
                            value: m,
                            child: Text(m.label, overflow: TextOverflow.ellipsis),
                          ),
                        )
                        .toList(),
                    onChanged: (m) {
                      if (m != null) provider.setPrivacyMode(m);
                    },
                  ),
                  const SizedBox(height: 6),
                  Text(
                    privacy.explanation,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 14),
                  DropdownButtonFormField<String>(
                    initialValue: ai.provider.recommendedModels.contains(ai.model)
                        ? ai.model
                        : ai.provider.defaultModel,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Gemini Model'),
                    items: ai.provider.recommendedModels
                        .map(
                          (m) => DropdownMenuItem(
                            value: m,
                            child: Text(m, overflow: TextOverflow.ellipsis),
                          ),
                        )
                        .toList(),
                    onChanged: (m) {
                      if (m != null) {
                        provider.updateAiSettings(ai.copyWith(model: m));
                      }
                    },
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    key: const ValueKey('pref_gemini_key'),
                    initialValue: ai.geminiApiKey,
                    obscureText: true,
                    decoration: const InputDecoration(
                      labelText: 'Google Gemini API Key (Stored Securely)',
                      hintText: 'AIza...',
                    ),
                    onChanged: (v) => provider
                        .updateAiSettings(ai.copyWith(geminiApiKey: v)),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      OutlinedButton.icon(
                        onPressed: provider.isCheckingGeminiModels
                            ? null
                            : () => provider.checkGeminiModels(),
                        icon: provider.isCheckingGeminiModels
                            ? const SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.verified_outlined, size: 16),
                        label: const Text('Check Model Availability'),
                      ),
                    ],
                  ),
                  if (provider.lastModelCheck != null) ...[
                    const SizedBox(height: 6),
                    Text(
                      provider.lastModelCheck!.message,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: provider.lastModelCheck!.ok
                                ? aura.googleBadge
                                : Colors.orangeAccent,
                            fontWeight: FontWeight.w600,
                          ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: aura.primaryAccent.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.analytics_outlined, color: aura.primaryAccent),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Usage: ${ai.totalRequests} requests · ~${ai.estimatedTokensUsed} tokens',
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Settings → Voice Preferences:
/// Option 1 (Default): OS / NPU Device Voice (`flutter_tts`, lightweight base installer)
/// Option 2 (On-Demand Studio Voice): 2-Voice Kokoro (`af_heart` Female & `am_michael` Male)
///   — Downloaded on demand with live progress & SHA-256 integrity verification,
///   — Preloaded & warmed in a dedicated isolate on startup for instant playback,
///   — ZERO SILENT FALLBACK: when Kokoro is selected, Koshira speaks exclusively with Kokoro.
class VoicePreferencesScreen extends StatelessWidget {
  const VoicePreferencesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AuraProvider>();
    final vp = provider.voicePrefs;
    final aura = context.aura;
    final kokoroState = provider.kokoroReadiness;
    final isDownloading = kokoroState == KokoroReadinessState.downloading;
    final isDownloaded = provider.isKokoroDownloaded;

    return Scaffold(
      appBar: AppBar(title: const Text('Voice & Speech Settings')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Voice Engine',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Option 1: Device OS/NPU Voice (default, lightweight installer). '
                    'Option 2: On-Demand Studio Voice (Kokoro) — strictly 2 natural offline voices '
                    '(af_heart Female & am_michael Male), preloaded on startup for instant zero-delay playback with NO silent fallback.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 12),
                  ...KoshiraVoiceType.values.map((type) {
                    final selected = vp.voiceType == type;
                    return Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      decoration: BoxDecoration(
                        color: selected
                            ? aura.primaryAccent.withValues(alpha: 0.12)
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: selected
                              ? aura.primaryAccent
                              : aura.glassBorder,
                        ),
                      ),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: () => provider.setVoiceType(type),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          child: Row(
                            children: [
                              Icon(
                                selected
                                    ? Icons.radio_button_checked_rounded
                                    : Icons.radio_button_unchecked_rounded,
                                color: selected ? aura.primaryAccent : null,
                                size: 20,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      type.label,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 14.5,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      type.subtitle,
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodySmall,
                                    ),
                                  ],
                                ),
                              ),
                              if (type.isKokoro)
                                Chip(
                                  visualDensity: VisualDensity.compact,
                                  label: Text(
                                    isDownloaded
                                        ? (kokoroState == KokoroReadinessState.ready
                                            ? 'Ready'
                                            : 'Installed')
                                        : 'On-Demand',
                                    style: const TextStyle(fontSize: 11),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    );
                  }),

                  // On-Demand Kokoro Studio Voice Pack Manager
                  const SizedBox(height: 8),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: aura.primaryAccent.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: aura.glassBorder),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              kokoroState == KokoroReadinessState.ready
                                  ? Icons.bolt_rounded
                                  : Icons.graphic_eq_rounded,
                              size: 18,
                              color: aura.primaryAccent,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Studio Voice Pack (Kokoro · af_heart & am_michael)',
                                style: Theme.of(context)
                                    .textTheme
                                    .titleSmall
                                    ?.copyWith(fontWeight: FontWeight.w700),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          provider.kokoroStatusDetail.isNotEmpty
                              ? provider.kokoroStatusDetail
                              : (isDownloaded
                                  ? 'Installed & SHA-256 verified · Preloaded on app startup for instant playback (zero fallback).'
                                  : 'Not downloaded yet (~110 MB one-time download). Keeps base Koshira installer lightweight.'),
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        if (isDownloading) ...[
                          const SizedBox(height: 10),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(999),
                            child: LinearProgressIndicator(
                              value: provider.kokoroDownloadProgress > 0
                                  ? provider.kokoroDownloadProgress
                                  : null,
                              minHeight: 7,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${(provider.kokoroDownloadProgress * 100).round()}% downloaded...',
                            style: Theme.of(context).textTheme.labelSmall,
                          ),
                        ],
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            if (!isDownloaded)
                              FilledButton.icon(
                                onPressed: isDownloading
                                    ? null
                                    : () => provider.downloadKokoroPack(
                                          activateAfterDownload: true,
                                        ),
                                icon: const Icon(Icons.download_rounded,
                                    size: 18),
                                label: Text(
                                  isDownloading
                                      ? 'Downloading...'
                                      : 'Download Studio Voice (~110 MB)',
                                ),
                              )
                            else ...[
                              Chip(
                                avatar: Icon(
                                  Icons.verified_rounded,
                                  size: 16,
                                  color: aura.googleBadge,
                                ),
                                label: Text(
                                  kokoroState == KokoroReadinessState.ready
                                      ? 'Preloaded & Instant Ready'
                                      : 'Verified on Device',
                                ),
                              ),
                              OutlinedButton.icon(
                                onPressed: provider.deleteKokoroPack,
                                icon: const Icon(Icons.delete_outline_rounded,
                                    size: 16),
                                label: const Text('Remove Pack'),
                              ),
                            ],
                          ],
                        ),
                      ],
                    ),
                  ),

                  if (!vp.voiceType.isKokoro) ...[
                    const SizedBox(height: 12),
                    Text(
                      'Device Voice Preference',
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: KoshiraVoiceChoice.values.map((choice) {
                        return ChoiceChip(
                          label: Text(choice.label),
                          selected: vp.voiceChoice == choice,
                          onSelected: (_) => provider.updateVoicePrefs(
                            vp.copyWith(voiceChoice: choice),
                          ),
                        );
                      }).toList(),
                    ),
                  ],

                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      FilledButton.tonalIcon(
                        onPressed: () {
                          if (provider.isSpeaking) {
                            provider.stopSpeaking();
                          } else {
                            provider.previewVoice();
                          }
                        },
                        icon: Icon(
                          provider.isSpeaking
                              ? Icons.stop_rounded
                              : Icons.play_arrow_rounded,
                        ),
                        label: Text(
                          provider.isSpeaking ? 'Stop' : 'Preview Voice',
                        ),
                      ),
                      if (provider.isSpeaking)
                        OutlinedButton.icon(
                          onPressed: () {
                            if (provider.isSpeechPaused) {
                              provider.resumeSpeaking();
                            } else {
                              provider.pauseSpeaking();
                            }
                          },
                          icon: Icon(
                            provider.isSpeechPaused
                                ? Icons.play_arrow_rounded
                                : Icons.pause_rounded,
                            size: 18,
                          ),
                          label: Text(
                            provider.isSpeechPaused ? 'Resume' : 'Pause',
                          ),
                        ),
                    ],
                  ),
                  if (provider.lastSpeechError != null) ...[
                    const SizedBox(height: 10),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.orangeAccent.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: Colors.orangeAccent.withValues(alpha: 0.45),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(
                                Icons.error_outline_rounded,
                                size: 18,
                                color: Colors.orangeAccent,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: SelectableText(
                                  provider.lastSpeechError!.message,
                                  style: const TextStyle(fontSize: 12.5),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            children: [
                              FilledButton.tonal(
                                onPressed: provider.retryLastSpeech,
                                child: const Text('Retry Kokoro'),
                              ),
                              if (vp.voiceType.isKokoro)
                                TextButton(
                                  onPressed: provider.switchToDeviceVoiceAndRetry,
                                  child: const Text('Switch to Device Voice'),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 10),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: aura.primaryAccent.withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: aura.glassBorder),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Engine: ${provider.voiceService.lastUsedEngine}',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          provider.kokoroBackendLabel,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: aura.primaryAccent,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          provider.voiceService.lastDiagnostic,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Speaking Speed (${(vp.speechRate * 2).toStringAsFixed(1)}x)',
                  ),
                  Slider(
                    value: vp.speechRate.clamp(0.35, 0.65),
                    min: 0.35,
                    max: 0.65,
                    onChanged: (v) =>
                        provider.updateVoicePrefs(vp.copyWith(speechRate: v)),
                  ),
                  const Divider(),
                  Text(
                    'Offline Whisper Speech Recognition (tiny.en int8)',
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  const SizedBox(height: 6),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: aura.primaryAccent.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: aura.glassBorder),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              Icons.hearing_rounded,
                              size: 18,
                              color: aura.primaryAccent,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'On-Device Whisper STT (No Google Dictation Needed)',
                                style: Theme.of(context)
                                    .textTheme
                                    .titleSmall
                                    ?.copyWith(fontWeight: FontWeight.w700),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          provider.whisperStatusDetail,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        if (provider.whisperReadiness ==
                            WhisperReadinessState.downloading) ...[
                          const SizedBox(height: 8),
                          LinearProgressIndicator(
                            value: provider.whisperDownloadProgress > 0
                                ? provider.whisperDownloadProgress
                                : null,
                            minHeight: 6,
                            borderRadius: BorderRadius.circular(999),
                          ),
                        ],
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            if (!provider.isWhisperDownloaded)
                              FilledButton.tonalIcon(
                                onPressed: provider.whisperReadiness ==
                                        WhisperReadinessState.downloading
                                    ? null
                                    : () => provider.downloadWhisperModel(),
                                icon: const Icon(
                                  Icons.download_rounded,
                                  size: 18,
                                ),
                                label: Text(
                                  provider.whisperReadiness ==
                                          WhisperReadinessState.downloading
                                      ? 'Downloading Whisper...'
                                      : 'Download Offline Whisper (~42 MB)',
                                ),
                              )
                            else ...[
                              Chip(
                                avatar: Icon(
                                  Icons.verified_rounded,
                                  size: 16,
                                  color: aura.googleBadge,
                                ),
                                label: Text(
                                  'Installed · ${provider.whisperBackendLabel}',
                                ),
                              ),
                              OutlinedButton.icon(
                                onPressed: provider.deleteWhisperModel,
                                icon: const Icon(
                                  Icons.delete_outline_rounded,
                                  size: 16,
                                ),
                                label: const Text('Remove'),
                              ),
                            ],
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'Hands-Free Wake Word (100% On-Device · Opt-In)',
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  const SizedBox(height: 4),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: vp.wakeWordEnabled,
                    onChanged: (v) async {
                      if (v && !provider.voiceCalibration.calibrated) {
                        await Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const WakeWordCalibrationScreen(),
                          ),
                        );
                      } else {
                        await provider.setWakeWordEnabled(v);
                      }
                    },
                    title: Text('Enable "${vp.wakePhrase}" Wake Word'),
                    subtitle: const Text(
                      'Offline-first local command pipeline (add task, complete task, start/stop focus, enable detox, today\'s tasks, briefing). Shows a transparent notification on Android, yields to phone calls & respects Quiet Hours.',
                    ),
                  ),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Chip(
                        avatar: Icon(
                          provider.voiceCalibration.calibrated
                              ? Icons.verified_user_rounded
                              : Icons.tune_rounded,
                          size: 16,
                          color: provider.voiceCalibration.calibrated
                              ? aura.googleBadge
                              : aura.primaryAccent,
                        ),
                        label: Text(
                          provider.voiceCalibration.calibrated
                              ? 'Voice Calibrated · ${provider.voiceCalibration.wakeSamplesRecorded} wake + ${provider.voiceCalibration.commandSamplesRecorded} cmds'
                              : 'Not Calibrated Yet',
                        ),
                      ),
                      FilledButton.tonalIcon(
                        key: const ValueKey('train_hey_koshira_btn'),
                        onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const WakeWordCalibrationScreen(),
                          ),
                        ),
                        icon: const Icon(Icons.mic_rounded, size: 18),
                        label: Text(
                          provider.voiceCalibration.calibrated
                              ? 'Retrain "Hey Koshira"'
                              : 'Train "Hey Koshira" (5 Prompts)',
                        ),
                      ),
                      OutlinedButton.icon(
                        onPressed: provider.isListeningVoice
                            ? provider.stopActiveVoiceCapture
                            : () => provider.captureVoiceCommand(),
                        icon: Icon(
                          provider.isListeningVoice
                              ? Icons.stop_rounded
                              : Icons.graphic_eq_rounded,
                          size: 18,
                        ),
                        label: Text(
                          provider.isListeningVoice
                              ? 'Stop Listening'
                              : 'Test VAD (1.2s Auto-Stop)',
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Mic & Wake Sensitivity (${(provider.voiceCalibration.sensitivity * 100).round()}%)',
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                      ),
                      Text(
                        'RMS ≥ ${AutoVadController.thresholdFromSensitivity(provider.voiceCalibration.sensitivity).toStringAsFixed(3)}',
                        style: Theme.of(context).textTheme.labelSmall,
                      ),
                    ],
                  ),
                  Slider(
                    key: const ValueKey('voice_sensitivity_slider'),
                    value: provider.voiceCalibration.sensitivity.clamp(0.0, 1.0),
                    min: 0.0,
                    max: 1.0,
                    divisions: 20,
                    onChanged: provider.setVoiceSensitivity,
                  ),
                  Text(
                    'Lower sensitivity ignores TV & room chatter; higher sensitivity picks up softer speech. VAD auto-stops after 1.2s of silence and decodes offline with Whisper.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    key: const ValueKey('wake_phrase_input'),
                    initialValue: vp.wakePhrase,
                    decoration: const InputDecoration(
                      labelText: 'Custom Wake Phrase',
                      hintText: 'Hey Koshira',
                      isDense: true,
                    ),
                    onFieldSubmitted: provider.setWakePhrase,
                    onChanged: (v) {
                      if (v.trim().length >= 3) {
                        provider.setWakePhrase(v);
                      }
                    },
                  ),
                  if (provider.lastWakeWordFeedback != null) ...[
                    const SizedBox(height: 6),
                    Text(
                      provider.lastWakeWordFeedback!,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: aura.primaryAccent,
                            fontWeight: FontWeight.w600,
                          ),
                    ),
                  ],
                  const Divider(),
                  Text(
                    'What Koshira Is Allowed to Speak (All Off by Default · Auto-Stops on Minimize)',
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Nothing speaks automatically out of the box. Enable only the specific spoken announcements you want.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: vp.speakMorningBriefing,
                    onChanged: (v) => provider.updateVoicePrefs(
                      vp.copyWith(speakMorningBriefing: v),
                    ),
                    title: const Text('Morning Briefing'),
                    subtitle: const Text(
                      'Read today\'s weather, meetings & tasks when alarm triggers (Off by default)',
                    ),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: vp.speakResearchAnnouncements,
                    onChanged: (v) => provider.updateVoicePrefs(
                      vp.copyWith(speakResearchAnnouncements: v),
                    ),
                    title: const Text('Focus / Research Session Start & Prompts'),
                    subtitle: const Text(
                      'One-shot announcement when you start a session or break (Off by default)',
                    ),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: vp.speakTaskReminders,
                    onChanged: (v) => provider.updateVoicePrefs(
                      vp.copyWith(speakTaskReminders: v),
                    ),
                    title: const Text('Task / Reminder Announcements'),
                    subtitle: const Text(
                      'Announce newly due tasks & reminders only while active (Off by default)',
                    ),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: vp.speakMeetingReminders,
                    onChanged: (v) => provider.updateVoicePrefs(
                      vp.copyWith(speakMeetingReminders: v),
                    ),
                    title: const Text('Meeting Reminders'),
                    subtitle: const Text(
                      'Announce upcoming Google & Outlook meetings (Off by default)',
                    ),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: vp.speakAssistantReplies,
                    onChanged: (v) => provider.updateVoicePrefs(
                      vp.copyWith(speakAssistantReplies: v),
                    ),
                    title: const Text('AI Action Confirmations'),
                    subtitle: const Text(
                      'Speak Koshira productivity assistant confirmations aloud (Off by default)',
                    ),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: vp.speakDetoxMessages,
                    onChanged: (v) => provider.updateVoicePrefs(
                      vp.copyWith(speakDetoxMessages: v),
                    ),
                    title: const Text('Detox Mode Alerts'),
                    subtitle: const Text(
                      'Speak motivational reminder when a locked app is opened (Off by default)',
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
