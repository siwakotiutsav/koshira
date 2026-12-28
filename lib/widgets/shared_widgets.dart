import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../models/models.dart';
import '../services/device_bridge.dart';
import '../services/natural_language_parser.dart';
import '../services/nepali_calendar_service.dart';
import '../state/aura_provider.dart';
import '../theme/aura_theme.dart';

IconData iconFromName(String name) {
  switch (name) {
    case 'home':
      return Icons.home_rounded;
    case 'work':
      return Icons.work_rounded;
    case 'fitness':
      return Icons.fitness_center_rounded;
    case 'shopping':
      return Icons.shopping_bag_rounded;
    case 'rocket':
      return Icons.rocket_launch_rounded;
    case 'sunny':
      return Icons.wb_sunny_rounded;
    case 'school':
      return Icons.school_rounded;
    case 'flight':
      return Icons.flight_takeoff_rounded;
    case 'sparkles':
      return Icons.auto_awesome_rounded;
    case 'water':
      return Icons.water_drop_rounded;
    case 'bolt':
      return Icons.bolt_rounded;
    case 'moon':
      return Icons.nightlight_round;
    default:
      return Icons.checklist_rounded;
  }
}

Color priorityColor(TaskPriority p) {
  switch (p) {
    case TaskPriority.urgent:
      return const Color(0xFFF43F5E);
    case TaskPriority.high:
      return const Color(0xFFF59E0B);
    case TaskPriority.medium:
      return const Color(0xFFA855F7);
    case TaskPriority.low:
      return const Color(0xFF64748B);
  }
}

class SourceBadge extends StatelessWidget {
  final TaskSource source;
  final bool compact;
  final String? labelOverride;
  final bool isPhoneCalendar;

  const SourceBadge({
    super.key,
    required this.source,
    this.compact = false,
    this.labelOverride,
    this.isPhoneCalendar = false,
  });

  @override
  Widget build(BuildContext context) {
    final aura = context.aura;
    final Color color;
    final IconData icon;
    if (isPhoneCalendar) {
      color = Colors.teal;
      icon = Icons.phone_android_rounded;
    } else {
      switch (source) {
        case TaskSource.outlook:
          color = aura.outlookBadge;
          icon = Icons.mail_outline_rounded;
        case TaskSource.google:
          color = aura.googleBadge;
          icon = Icons.event_available_rounded;
        case TaskSource.local:
          color = aura.localBadge;
          icon = Icons.auto_awesome_rounded;
      }
    }

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 7 : 9,
        vertical: compact ? 3 : 4,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: compact ? 11 : 13, color: color),
          const SizedBox(width: 4),
          Text(
            labelOverride ?? (isPhoneCalendar ? 'Phone Calendar' : source.label),
            style: TextStyle(
              fontSize: compact ? 10 : 11,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

class QuickAddTaskBar extends StatefulWidget {
  final String? defaultListId;
  final VoidCallback? onOpenWizard;

  const QuickAddTaskBar({
    super.key,
    this.defaultListId,
    this.onOpenWizard,
  });

  @override
  State<QuickAddTaskBar> createState() => _QuickAddTaskBarState();
}

class _QuickAddTaskBarState extends State<QuickAddTaskBar> {
  final _controller = TextEditingController();
  ParsedTaskInput? _preview;
  bool _isListeningVoice = false;

  void _onChanged(String val) {
    setState(() {
      _preview = val.trim().isEmpty ? null : NaturalLanguageParser.parse(val);
    });
  }

  Future<void> _voiceToTaskDump() async {
    if (_isListeningVoice) return;
    final provider = context.read<AuraProvider>();
    final hasMic = await DeviceBridge.hasMicrophonePermission();
    if (!hasMic) {
      final granted = await provider.requestVoiceAndSpeechPermissions();
      if (!granted) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Microphone permission required for Voice-to-Task Dump.'),
            ),
          );
        }
        return;
      }
    }
    if (!mounted) return;
    setState(() => _isListeningVoice = true);
    try {
      final spoken = await DeviceBridge.listenOnce(
        prompt: 'Speak your task (e.g. Finish NGC 253 plot tomorrow at 2 PM !high)',
      );
      if (!mounted) return;
      if (spoken == null || spoken.trim().isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No voice detected. Try tapping Mic again.')),
        );
        return;
      }
      final created = await provider.addQuickTask(
        spoken.trim(),
        fallbackListId: widget.defaultListId,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Voice task added: "${created.title}"'),
            duration: const Duration(seconds: 2),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isListeningVoice = false);
    }
  }

  Future<void> _submit() async {
    final text = _controller.text.trim();
    if (text.isEmpty) return;
    await context.read<AuraProvider>().addQuickTask(
          text,
          fallbackListId: widget.defaultListId,
        );
    _controller.clear();
    setState(() => _preview = null);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Task added with smart scheduling'),
          duration: Duration(seconds: 2),
        ),
      );
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final aura = context.aura;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _controller,
                    onChanged: _onChanged,
                    onSubmitted: (_) => _submit(),
                    decoration: InputDecoration(
                      hintText:
                          'Quick add: "Gym tomorrow 7am !high #Health"',
                      prefixIcon: Icon(
                        Icons.auto_fix_high_rounded,
                        color: aura.primaryAccent,
                      ),
                      suffixIcon: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            icon: Icon(
                              _isListeningVoice
                                  ? Icons.hearing_rounded
                                  : Icons.mic_none_rounded,
                            ),
                            color: _isListeningVoice
                                ? Colors.redAccent
                                : aura.primaryAccent,
                            onPressed: _voiceToTaskDump,
                            tooltip: 'Voice-to-Task Dump',
                          ),
                          if (_controller.text.isNotEmpty)
                            IconButton(
                              icon: const Icon(Icons.send_rounded),
                              color: aura.primaryAccent,
                              onPressed: _submit,
                              tooltip: 'Add task',
                            ),
                        ],
                      ),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                    ),
                  ),
                ),
                if (widget.onOpenWizard != null) ...[
                  const SizedBox(width: 8),
                  FilledButton.tonalIcon(
                    onPressed: widget.onOpenWizard,
                    icon: const Icon(Icons.auto_awesome_rounded, size: 18),
                    label: const Text('Wizard'),
                  ),
                ],
              ],
            ),
            if (_preview != null) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  _ParseChip(
                    icon: Icons.title_rounded,
                    label: _preview!.title,
                    color: aura.primaryAccent,
                  ),
                  if (_preview!.dueDate != null)
                    _ParseChip(
                      icon: Icons.schedule_rounded,
                      label: DateFormat('EEE, MMM d · h:mm a')
                          .format(_preview!.dueDate!),
                      color: aura.secondaryAccent,
                    ),
                  if (_preview!.priority != TaskPriority.medium)
                    _ParseChip(
                      icon: Icons.flag_rounded,
                      label: _preview!.priority.label,
                      color: priorityColor(_preview!.priority),
                    ),
                  if (_preview!.listTag != null)
                    _ParseChip(
                      icon: Icons.tag_rounded,
                      label: '#${_preview!.listTag}',
                      color: aura.warmHighlight,
                    ),
                  if (_preview!.recurrence != RecurrenceRule.none)
                    _ParseChip(
                      icon: Icons.repeat_rounded,
                      label: _preview!.recurrence.label,
                      color: aura.googleBadge,
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ParseChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;

  const _ParseChip({
    required this.icon,
    required this.label,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

class AuraTaskCard extends StatefulWidget {
  final TodoItem task;
  final VoidCallback? onOpenDetail;
  final VoidCallback? onStartFocus;

  const AuraTaskCard({
    super.key,
    required this.task,
    this.onOpenDetail,
    this.onStartFocus,
  });

  @override
  State<AuraTaskCard> createState() => _AuraTaskCardState();
}

class _AuraTaskCardState extends State<AuraTaskCard> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final provider = context.read<AuraProvider>();
    final nepaliPrefs = context.select<AuraProvider, NepaliCalendarPrefs>(
      (p) => p.nepaliCalendarPrefs,
    );
    final aura = context.aura;
    final task = widget.task;
    final calLink = task.calendarLink;
    final pColor = priorityColor(task.priority);

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: widget.onOpenDetail,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  GestureDetector(
                    onTap: () => provider.toggleTodoCompleted(task.id),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      width: 24,
                      height: 24,
                      margin: const EdgeInsets.only(top: 1),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: task.isCompleted
                            ? aura.primaryAccent
                            : Colors.transparent,
                        border: Border.all(
                          color: task.isCompleted ? aura.primaryAccent : pColor,
                          width: 2,
                        ),
                      ),
                      child: task.isCompleted
                          ? const Icon(Icons.check_rounded,
                              size: 15, color: Colors.white)
                          : null,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          task.title,
                          style:
                              Theme.of(context).textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.w600,
                                    height: 1.28,
                                    decoration: task.isCompleted
                                        ? TextDecoration.lineThrough
                                        : null,
                                    color: task.isCompleted
                                        ? Theme.of(context)
                                            .colorScheme
                                            .onSurface
                                            .withValues(alpha: 0.45)
                                        : null,
                                  ),
                        ),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            if (task.isCalendarDerived)
                              SourceBadge(
                                source: task.source,
                                compact: true,
                                isPhoneCalendar: calLink?.provider == 'phone',
                                labelOverride: calLink?.providerDisplayName,
                              )
                            else if (task.source != TaskSource.local)
                              SourceBadge(source: task.source, compact: true),
                            if (calLink != null)
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.event_rounded,
                                    size: 13,
                                    color: aura.secondaryAccent,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    calLink.isAllDay
                                        ? '${NepaliCalendarService.formatDateForPrefs(calLink.eventStartTime, nepaliPrefs)} · All Day'
                                        : '${NepaliCalendarService.formatDateForPrefs(calLink.eventStartTime, nepaliPrefs, includeTime: true)} – ${DateFormat('h:mm a').format(calLink.eventEndTime)}',
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodySmall
                                        ?.copyWith(
                                          color: aura.secondaryAccent,
                                          fontWeight: FontWeight.w600,
                                        ),
                                  ),
                                ],
                              )
                            else if (task.dueDate != null)
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.schedule_rounded,
                                    size: 13,
                                    color: aura.secondaryAccent,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    NepaliCalendarService.formatDateForPrefs(
                                      task.dueDate!,
                                      nepaliPrefs,
                                      includeTime: true,
                                    ),
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodySmall
                                        ?.copyWith(
                                          color: aura.secondaryAccent,
                                          fontWeight: FontWeight.w600,
                                        ),
                                  ),
                                ],
                              ),
                            if (calLink != null && calLink.location.isNotEmpty)
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Icons.place_outlined,
                                    size: 13,
                                  ),
                                  const SizedBox(width: 2),
                                  Text(
                                    calLink.location,
                                    style: Theme.of(context).textTheme.bodySmall,
                                  ),
                                ],
                              ),
                            if (task.subTasks.isNotEmpty)
                              InkWell(
                                borderRadius: BorderRadius.circular(8),
                                onTap: () =>
                                    setState(() => _expanded = !_expanded),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: aura.primaryAccent
                                        .withValues(alpha: 0.14),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        _expanded
                                            ? Icons.expand_less_rounded
                                            : Icons.checklist_rounded,
                                        size: 13,
                                        color: aura.primaryAccent,
                                      ),
                                      const SizedBox(width: 4),
                                      Text(
                                        '${task.completedSubTaskCount}/${task.subTasks.length} steps',
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700,
                                          color: aura.primaryAccent,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            if (task.isRecurring)
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.repeat_rounded,
                                    size: 13,
                                    color: aura.secondaryAccent,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    task.recurrenceSummary,
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                      color: aura.secondaryAccent,
                                    ),
                                  ),
                                ],
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  if (widget.onStartFocus != null && !task.isCompleted)
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      icon: const Icon(Icons.science_outlined, size: 19),
                      tooltip: 'Research Mode Timer',
                      color: aura.secondaryAccent,
                      onPressed: widget.onStartFocus,
                    ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    icon: Icon(
                      task.isImportant
                          ? Icons.star_rounded
                          : Icons.star_outline_rounded,
                      size: 21,
                    ),
                    color: task.isImportant
                        ? aura.warmHighlight
                        : Theme.of(context)
                            .colorScheme
                            .onSurface
                            .withValues(alpha: 0.45),
                    onPressed: () => provider.toggleTodoImportant(task.id),
                    tooltip: 'Mark Important',
                  ),
                ],
              ),
              if (task.subTasks.isNotEmpty) ...[
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    value: task.progress,
                    minHeight: 5,
                    backgroundColor: aura.primaryAccent.withValues(alpha: 0.12),
                    valueColor: AlwaysStoppedAnimation(aura.primaryAccent),
                  ),
                ),
              ],
              if (_expanded && task.subTasks.isNotEmpty) ...[
                const SizedBox(height: 10),
                ...task.subTasks.map(
                  (sub) => InkWell(
                    onTap: () => provider.toggleSubTask(task.id, sub.id),
                    borderRadius: BorderRadius.circular(10),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: 5,
                        horizontal: 4,
                      ),
                      child: Row(
                        children: [
                          Icon(
                            sub.isCompleted
                                ? Icons.check_circle_rounded
                                : Icons.radio_button_unchecked_rounded,
                            size: 18,
                            color: sub.isCompleted
                                ? aura.primaryAccent
                                : Theme.of(context)
                                    .colorScheme
                                    .onSurface
                                    .withValues(alpha: 0.45),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              sub.title,
                              style: Theme.of(context)
                                  .textTheme
                                  .bodyMedium
                                  ?.copyWith(
                                    decoration: sub.isCompleted
                                        ? TextDecoration.lineThrough
                                        : null,
                                    color: sub.isCompleted
                                        ? Theme.of(context)
                                            .colorScheme
                                            .onSurface
                                            .withValues(alpha: 0.45)
                                        : null,
                                  ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
