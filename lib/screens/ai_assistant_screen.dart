import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../models/models.dart';
import '../services/ai_assistant_service.dart';
import '../state/aura_provider.dart';
import '../theme/aura_theme.dart';
import 'ai_voice_preferences_screen.dart';

class AiAssistantScreen extends StatefulWidget {
  final VoidCallback? onJumpToFocus;

  const AiAssistantScreen({super.key, this.onJumpToFocus});

  @override
  State<AiAssistantScreen> createState() => _AiAssistantScreenState();
}

class _AiAssistantScreenState extends State<AiAssistantScreen> {
  static const List<({String label, String prompt, IconData icon})>
      _suggestedActions = [
    (
      label: 'Plan my week',
      prompt: 'Plan my week',
      icon: Icons.calendar_view_week_rounded,
    ),
    (
      label: 'Review my day',
      prompt: 'Review my day',
      icon: Icons.wb_sunny_outlined,
    ),
    (
      label: 'Create reminder',
      prompt: 'Create a reminder for tomorrow',
      icon: Icons.notifications_active_outlined,
    ),
    (
      label: 'Create research task',
      prompt: 'Create a research task for my active project',
      icon: Icons.science_outlined,
    ),
    (
      label: 'Start focus session',
      prompt: 'Create a focus session',
      icon: Icons.timer_outlined,
    ),
  ];

  static const List<String> _executiveFollowUps = [
    "What's my top priority today?",
    'Schedule deep work',
    'Move this task to Friday',
    'Build a study plan',
    'Plan research milestones',
    'Track research progress',
    'Suggest scheduling',
  ];

  AiActionType _selectedAction = AiActionType.planMyWeek;
  final _promptCtrl = TextEditingController();
  bool _showSettings = false;
  bool _hasInteracted = false;

  @override
  void dispose() {
    _promptCtrl.dispose();
    super.dispose();
  }

  Future<void> _submitPrompt(AuraProvider provider, String raw) async {
    final clean = raw.trim();
    if (clean.isEmpty || provider.isAiBusy) return;
    setState(() => _hasInteracted = true);
    _promptCtrl.clear();
    await provider.sendAssistantMessage(clean);
  }

  Future<void> _handlePushToTalk(
    BuildContext context,
    AuraProvider provider,
  ) async {
    if (!provider.permissions.microphoneEnabled ||
        !provider.permissions.speechRecognitionEnabled) {
      final allowed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          icon: const Icon(Icons.mic_rounded),
          title: const Text('Enable Voice Permissions?'),
          content: const Text(
            'To use Push-to-Talk and wake-phrase commands like "Hey Koshira, create a task", '
            'Koshira needs Microphone and Speech Recognition permissions.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Not Now'),
            ),
            FilledButton.icon(
              onPressed: () => Navigator.pop(ctx, true),
              icon: const Icon(Icons.mic_rounded, size: 18),
              label: const Text('Allow & Listen'),
            ),
          ],
        ),
      );
      if (allowed != true) return;
      final ok = await provider.requestVoiceAndSpeechPermissions();
      if (!ok || !context.mounted) return;
    }

    setState(() => _hasInteracted = true);
    if (provider.isListeningVoice) {
      await provider.stopActiveVoiceCapture();
      return;
    }
    final heard = await provider.captureVoiceCommand(requireWakePhrase: false);
    if (heard != null && heard.isNotEmpty) {
      _promptCtrl.text = heard;
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AuraProvider>();
    final aura = context.aura;
    final ai = provider.aiSettings;
    final resp = provider.lastAiResponse;
    final lastCmd = provider.lastAssistantCommandOutcome;
    final showExecutivePanel = _hasInteracted ||
        lastCmd != null ||
        resp != null ||
        provider.chatMessages.isNotEmpty;

    return Scaffold(
      appBar: Navigator.of(context).canPop()
          ? AppBar(title: const Text('Koshira Assistant'))
          : null,
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 100),
        children: [
          // Clean Title Row
          Text(
            'Koshira Assistant',
            style: Theme.of(context).textTheme.headlineMedium,
          ),
          const SizedBox(height: 4),
          Text(
            '${ai.provider.label} · ${provider.privacyMode.label}',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 12),

          // Utility Actions Row below Title
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton.tonalIcon(
                onPressed: () => setState(() => _showSettings = !_showSettings),
                icon: Icon(
                  _showSettings ? Icons.auto_awesome_rounded : Icons.tune_rounded,
                  size: 18,
                ),
                label: Text(_showSettings ? 'Back to Assistant' : 'AI Settings'),
              ),
              OutlinedButton.icon(
                onPressed: provider.isAiBusy
                    ? null
                    : () => _handlePushToTalk(context, provider),
                icon: Icon(
                  provider.isListeningVoice
                      ? Icons.hearing_rounded
                      : Icons.mic_none_rounded,
                  size: 18,
                ),
                label: Text(
                  provider.isListeningVoice
                      ? 'Stop Listening'
                      : (provider.voicePrefs.voiceType.isGeminiLive
                          ? 'Gemini Live Push-to-Talk'
                          : 'Push-to-Talk'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          if (_showSettings)
            _AiSettingsPanel(provider: provider)
          else ...[
            // Primary Assistant Input Experience ("Ask Koshira...")
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.auto_awesome_rounded,
                          size: 20,
                          color: aura.primaryAccent,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'Ask Koshira...',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _promptCtrl,
                      minLines: 2,
                      maxLines: 4,
                      textInputAction: TextInputAction.send,
                      decoration: InputDecoration(
                        hintText:
                            'Koshira productivity command... e.g., "Plan my week", "Create task", "Start research session"',
                        suffixIcon: IconButton(
                          tooltip: 'Push-to-Talk Voice Command',
                          onPressed: provider.isAiBusy
                              ? null
                              : () => _handlePushToTalk(context, provider),
                          icon: Icon(
                            provider.isListeningVoice
                                ? Icons.mic_rounded
                                : Icons.mic_none_rounded,
                            color: provider.isListeningVoice
                                ? aura.warmHighlight
                                : aura.primaryAccent,
                          ),
                        ),
                      ),
                      onSubmitted: (v) => _submitPrompt(provider, v),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: provider.isAiBusy
                                ? null
                                : () => _submitPrompt(provider, _promptCtrl.text),
                            icon: provider.isAiBusy
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : const Icon(Icons.send_rounded, size: 18),
                            label: Text(
                              provider.isAiBusy ? 'Thinking...' : 'Ask Koshira',
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (provider.voicePipelineStage != VoicePipelineStage.idle ||
                        provider.voiceStatusMessage.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Icon(
                            provider.isListeningVoice
                                ? Icons.mic_rounded
                                : provider.isSpeaking
                                    ? Icons.volume_up_rounded
                                    : Icons.hearing_rounded,
                            size: 16,
                            color: aura.primaryAccent,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            provider.voicePipelineStage.label,
                            style: TextStyle(
                              color: aura.primaryAccent,
                              fontWeight: FontWeight.w700,
                              fontSize: 12,
                            ),
                          ),
                          if (provider.isSpeaking) ...[
                            const Spacer(),
                            TextButton.icon(
                              onPressed: () => provider.stopSpeaking(),
                              icon: const Icon(Icons.stop_rounded, size: 16),
                              label: const Text('Stop'),
                            ),
                          ],
                        ],
                      ),
                      if (provider.isListeningVoice) ...[
                        const SizedBox(height: 4),
                        LinearProgressIndicator(
                          value: (provider.micActivityLevel * 4).clamp(0.08, 1.0),
                          minHeight: 4,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ],
                      if (provider.voiceStatusMessage.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          provider.voiceStatusMessage,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ],
                  ],
                ),
              ),
            ),

            // Voice Fallback Notice Banner (e.g. Gemini Live HTTP 429 -> Device Voice)
            if (provider.lastSpeechError != null) ...[
              const SizedBox(height: 12),
              Card(
                color: Colors.orangeAccent.withValues(alpha: 0.14),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.info_outline_rounded,
                        color: Colors.orangeAccent,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          provider.lastSpeechError!.message,
                          style: const TextStyle(fontSize: 12.5),
                        ),
                      ),
                      TextButton(
                        onPressed: provider.dismissSpeechError,
                        child: const Text('Dismiss'),
                      ),
                    ],
                  ),
                ),
              ),
            ],

            // Destructive / Significant AI Action Confirmation Gate
            if (provider.pendingAiAction != null) ...[
              const SizedBox(height: 12),
              Card(
                color: Colors.orangeAccent.withValues(alpha: 0.14),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(
                            Icons.warning_amber_rounded,
                            color: Colors.orangeAccent,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'Confirmation Required',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(provider.pendingAiAction!.confirmationPrompt),
                      const SizedBox(height: 10),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          TextButton(
                            onPressed: () => provider.cancelPendingAiAction(),
                            child: const Text('Cancel'),
                          ),
                          const SizedBox(width: 8),
                          FilledButton(
                            onPressed: () => provider.confirmPendingAiAction(),
                            child: const Text('Confirm'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],

            // Multi-Turn General & Productivity Conversation History
            if (provider.chatMessages.isNotEmpty) ...[
              const SizedBox(height: 14),
              Row(
                children: [
                  Text(
                    'Conversation',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const Spacer(),
                  TextButton(
                    onPressed: () => provider.clearChatHistory(),
                    child: const Text('Clear'),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              ...provider.chatMessages.map((msg) {
                return Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  color: msg.isUser
                      ? aura.primaryAccent.withValues(alpha: 0.14)
                      : null,
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              msg.isUser
                                  ? Icons.person_outline_rounded
                                  : Icons.auto_awesome_rounded,
                              size: 16,
                              color: aura.primaryAccent,
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                msg.isUser
                                    ? 'You'
                                    : (msg.providerLabel ?? 'Koshira AI'),
                                style: Theme.of(context)
                                    .textTheme
                                    .labelMedium
                                    ?.copyWith(color: aura.primaryAccent),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            if (msg.actionBadge != null)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: aura.primaryAccent
                                      .withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  msg.actionBadge!,
                                  style: const TextStyle(fontSize: 10.5),
                                ),
                              ),
                            if (!msg.isUser && msg.text.isNotEmpty)
                              IconButton(
                                visualDensity: VisualDensity.compact,
                                tooltip: provider.isSpeaking
                                    ? 'Stop Speaking'
                                    : 'Read Aloud',
                                onPressed: () {
                                  if (provider.isSpeaking) {
                                    provider.stopSpeaking();
                                  } else {
                                    provider.speakText(
                                      msg.text,
                                      sourceTag: 'chat_readout',
                                    );
                                  }
                                },
                                icon: Icon(
                                  provider.isSpeaking
                                      ? Icons.stop_circle_outlined
                                      : Icons.volume_up_outlined,
                                  size: 18,
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        SelectableText(
                          msg.isStreaming && msg.text.isEmpty
                              ? 'Streaming response...'
                              : msg.text,
                          style: Theme.of(context)
                              .textTheme
                              .bodyMedium
                              ?.copyWith(height: 1.45),
                        ),
                      ],
                    ),
                  ),
                );
              }),
            ],

            const SizedBox(height: 14),

            // Clean Suggested Actions Section (5 focused starters)
            Text(
              'Suggested Actions',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _suggestedActions
                  .map(
                    (item) => ActionChip(
                      avatar: Icon(
                        item.icon,
                        size: 16,
                        color: aura.primaryAccent,
                      ),
                      label: Text(item.label),
                      onPressed: provider.isAiBusy
                          ? null
                          : () {
                              _promptCtrl.text = item.prompt;
                              _submitPrompt(provider, item.prompt);
                            },
                    ),
                  )
                  .toList(),
            ),

            // Last Command Result Card
            if (lastCmd != null) ...[
              const SizedBox(height: 14),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            lastCmd.succeeded
                                ? Icons.check_circle_rounded
                                : Icons.info_outline_rounded,
                            size: 18,
                            color: lastCmd.succeeded
                                ? aura.primaryAccent
                                : Colors.orangeAccent,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'Last Action · ${lastCmd.actionCategory ?? 'Assistant'}',
                            style: Theme.of(context)
                                .textTheme
                                .labelMedium
                                ?.copyWith(color: aura.primaryAccent),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      SelectableText(
                        lastCmd.summary,
                        style: Theme.of(context)
                            .textTheme
                            .bodyMedium
                            ?.copyWith(height: 1.45),
                      ),
                    ],
                  ),
                ),
              ),
            ],

            // Executive Actions appear cleanly AFTER user interaction
            if (showExecutivePanel) ...[
              const SizedBox(height: 16),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.hub_rounded,
                              size: 18, color: aura.primaryAccent),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Koshira Executive Actions',
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          _ContextStatPill(
                            icon: Icons.task_alt_rounded,
                            label:
                                '${provider.todos.where((t) => !t.isCompleted).length} open tasks',
                            color: aura.primaryAccent,
                          ),
                          _ContextStatPill(
                            icon: Icons.calendar_today_rounded,
                            label: '${provider.todayEvents.length} today events',
                            color: aura.secondaryAccent,
                          ),
                          _ContextStatPill(
                            icon: Icons.science_outlined,
                            label:
                                '${provider.researchTasksRemainingCount} research tasks',
                            color: aura.warmHighlight,
                          ),
                          _ContextStatPill(
                            icon: Icons.notifications_active_outlined,
                            label: '${provider.activeReminders.length} reminders',
                            color: aura.googleBadge,
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: _executiveFollowUps
                            .map(
                              (ex) => ActionChip(
                                avatar: Icon(Icons.bolt_rounded,
                                    size: 15, color: aura.primaryAccent),
                                label: Text(ex,
                                    style: const TextStyle(fontSize: 12)),
                                onPressed: provider.isAiBusy
                                    ? null
                                    : () {
                                        _promptCtrl.text = ex;
                                        _submitPrompt(provider, ex);
                                      },
                              ),
                            )
                            .toList(),
                      ),
                      const Divider(height: 22),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: AiActionType.values.map((action) {
                          final selected = action == _selectedAction;
                          return ChoiceChip(
                            selected: selected,
                            selectedColor:
                                aura.primaryAccent.withValues(alpha: 0.24),
                            label: Text(action.title),
                            onSelected: (_) {
                              setState(() => _selectedAction = action);
                              provider.runAiAction(action);
                            },
                          );
                        }).toList(),
                      ),
                    ],
                  ),
                ),
              ),
            ],

            if (resp != null) ...[
              const SizedBox(height: 16),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.auto_awesome_rounded,
                              size: 18, color: aura.primaryAccent),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              resp.providerUsed,
                              style: Theme.of(context)
                                  .textTheme
                                  .labelMedium
                                  ?.copyWith(color: aura.primaryAccent),
                            ),
                          ),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            tooltip: provider.isSpeaking
                                ? 'Stop reading'
                                : 'Read plan aloud (${provider.voicePrefs.voiceChoice.label})',
                            onPressed: () {
                              if (provider.isSpeaking) {
                                provider.stopSpeaking();
                              } else {
                                provider.speakText(resp.text);
                              }
                            },
                            icon: Icon(
                              provider.isSpeaking
                                  ? Icons.stop_rounded
                                  : Icons.volume_up_rounded,
                              size: 18,
                            ),
                          ),
                        ],
                      ),
                      const Divider(height: 18),
                      SelectableText(
                        resp.text,
                        style: Theme.of(context)
                            .textTheme
                            .bodyMedium
                            ?.copyWith(height: 1.5),
                      ),
                      if (resp.hasExecutableActions) ...[
                        const SizedBox(height: 14),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            if (resp.suggestedTasks.isNotEmpty)
                              FilledButton.icon(
                                onPressed: () async {
                                  final added = await provider
                                      .applyAiSuggestedTasks(
                                          resp.suggestedTasks);
                                  if (context.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          'Added $added AI-generated task(s) to To-Do!',
                                        ),
                                      ),
                                    );
                                  }
                                },
                                icon: const Icon(Icons.playlist_add_check_rounded),
                                label: Text(
                                  'Add ${resp.suggestedTasks.length} Task(s)',
                                ),
                              ),
                            if (resp.suggestedTimeBlocks.isNotEmpty)
                              FilledButton.tonalIcon(
                                onPressed: () async {
                                  final added = await provider
                                      .applyAiTimeBlocks(
                                          resp.suggestedTimeBlocks);
                                  if (context.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          'Scheduled $added Deep Work focus block(s) on your Calendar!',
                                        ),
                                      ),
                                    );
                                  }
                                },
                                icon: const Icon(Icons.event_available_rounded),
                                label: Text(
                                  'Add ${resp.suggestedTimeBlocks.length} Focus Block(s) to Calendar',
                                ),
                              ),
                            if (resp.taskReschedules.isNotEmpty)
                              FilledButton.tonalIcon(
                                onPressed: () async {
                                  final moved = await provider
                                      .applyAiTaskReschedules(
                                          resp.taskReschedules);
                                  if (context.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          'Rescheduled $moved low-priority task(s) to later this week!',
                                        ),
                                      ),
                                    );
                                  }
                                },
                                icon: const Icon(Icons.low_priority_rounded),
                                label: Text(
                                  'Reschedule ${resp.taskReschedules.length} Low-Priority Task(s)',
                                ),
                              ),
                            if (resp.recommendedFocus != null)
                              OutlinedButton.icon(
                                onPressed: () async {
                                  final rec = await provider
                                      .startAiRecommendedFocusSession(
                                    override: resp.recommendedFocus,
                                  );
                                  widget.onJumpToFocus?.call();
                                  if (context.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          'Started ${rec.minutes}m ${rec.mode.label} on "${rec.taskTitle}"!',
                                        ),
                                      ),
                                    );
                                  }
                                },
                                icon: const Icon(Icons.timer_rounded, size: 18),
                                label: Text(
                                  'Start ${resp.recommendedFocus!.minutes}m ${resp.recommendedFocus!.mode.label}',
                                ),
                              ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }
}

class _AiSettingsPanel extends StatelessWidget {
  final AuraProvider provider;

  const _AiSettingsPanel({required this.provider});

  @override
  Widget build(BuildContext context) {
    final ai = provider.aiSettings;
    final privacy = provider.privacyMode;
    final aura = context.aura;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Gemini Productivity AI Settings',
                style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 6),
            Text(
              'Koshira uses Google Gemini (BYOK) strictly for productivity actions — Tasks, Calendar, Reminders, Research Mode, and Detox Mode.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 12),
            const GeminiByokGuideCard(),
            const SizedBox(height: 14),
            DropdownButtonFormField<ExecutionPrivacyMode>(
              initialValue: privacy,
              isExpanded: true,
              decoration:
                  const InputDecoration(labelText: 'Privacy & Execution Mode'),
              items: ExecutionPrivacyMode.values
                  .map((m) => DropdownMenuItem(value: m, child: Text(m.label)))
                  .toList(),
              onChanged: (m) {
                if (m != null) {
                  provider.setPrivacyMode(m);
                }
              },
            ),
            const SizedBox(height: 12),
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
              key: const ValueKey('gemini_key'),
              initialValue: ai.geminiApiKey,
              obscureText: true,
              decoration: const InputDecoration(
                labelText: 'Google Gemini API Key (Stored Securely)',
                hintText: 'AIza...',
              ),
              onChanged: (v) =>
                  provider.updateAiSettings(ai.copyWith(geminiApiKey: v)),
            ),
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
                      'Usage Tracking: ${ai.totalRequests} requests · ~${ai.estimatedTokensUsed} tokens used',
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ContextStatPill extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;

  const _ContextStatPill({
    required this.icon,
    required this.label,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: color),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
