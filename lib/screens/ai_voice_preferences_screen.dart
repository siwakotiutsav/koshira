import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../models/models.dart';
import '../services/gemini_live_service.dart';
import '../state/aura_provider.dart';
import '../theme/aura_theme.dart';
import 'ai_assistant_screen.dart';

/// Clear, concise BYOK setup card shared across AI & Voice settings.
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
                'Gemini BYOK Setup & Free Tier Guide',
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          const Text(
            '1. Get a free API key from Google AI Studio (aistudio.google.com).\n'
            '2. Free Tier will NOT auto-charge without billing (returns HTTP 429 on limit). Note: Free-tier audio/text may be used by Google to improve models.\n'
            '3. Your key is stored strictly on-device in platform secure storage (Android Keystore / Windows DPAPI).\n'
            '4. If HTTP 429 or a network error occurs, Koshira automatically falls back to Device Voice.',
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
/// Option 1: Gemini Multimodal Live API (BYOK, Push-to-Talk / Active Session only)
/// Option 2 (Default / Fallback): Highest-quality installed Device OS Natural Voice + Native OS Push-to-Talk STT.
class VoicePreferencesScreen extends StatelessWidget {
  const VoicePreferencesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AuraProvider>();
    final vp = provider.voicePrefs;
    final ai = provider.aiSettings;
    final aura = context.aura;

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
                    'Device Voice is active by default with zero background memory or startup lag. Optionally enable Gemini Multimodal Live (BYOK) for push-to-talk sessions — automatically falls back to Device Voice on HTTP 429 or network errors.',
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
                            ],
                          ),
                        ),
                      ),
                    );
                  }),
                  const SizedBox(height: 8),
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

                  if (vp.voiceType.isGeminiLive) ...[
                    const SizedBox(height: 14),
                    const GeminiByokGuideCard(),
                    const SizedBox(height: 12),
                    TextFormField(
                      key: const ValueKey('voice_gemini_key'),
                      initialValue: ai.geminiApiKey,
                      obscureText: true,
                      decoration: InputDecoration(
                        labelText: 'Gemini API Key (BYOK · Secure Storage)',
                        hintText: 'AIza...',
                        helperText: ai.geminiApiKey.isNotEmpty
                            ? 'Saved securely (${GeminiLiveService.maskApiKey(ai.geminiApiKey)}) · Trailing # and whitespace stripped automatically'
                            : 'Paste your free Google AI Studio key (whitespace & trailing # cleaned automatically)',
                      ),
                      onChanged: (v) => provider.updateAiSettings(
                        ai.copyWith(geminiApiKey: v),
                      ),
                    ),
                  ],

                  const SizedBox(height: 12),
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
                      child: Row(
                        children: [
                          const Icon(
                            Icons.info_outline_rounded,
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
                      'Speak motivational reminder when a blocked app is opened (Off by default)',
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
