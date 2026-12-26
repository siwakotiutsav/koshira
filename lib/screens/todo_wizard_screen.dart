import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../models/models.dart';
import '../services/nepali_calendar_service.dart';
import '../state/aura_provider.dart';
import '../theme/aura_theme.dart';
import '../widgets/nepali_date_picker_dialog.dart';
import '../widgets/shared_widgets.dart';

/// Guided Koshira To-Do Wizard — starts 100% clean with zero preloaded or
/// prefilled sample tasks and subtasks. Only tasks and subtasks explicitly
/// entered by the user are created.
class TodoWizardScreen extends StatefulWidget {
  const TodoWizardScreen({super.key});

  @override
  State<TodoWizardScreen> createState() => _TodoWizardScreenState();
}

class _TodoWizardScreenState extends State<TodoWizardScreen> {
  static const _categories = [
    ('personal', 'Personal', Icons.home_rounded),
    ('work', 'Work', Icons.work_rounded),
    ('school', 'School / University', Icons.school_rounded),
    ('health', 'Habit', Icons.repeat_rounded),
    ('project', 'Project', Icons.rocket_launch_rounded),
  ];

  int _step = 0;
  String _category = 'personal';
  final _goalCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();
  final _newStepCtrl = TextEditingController();

  TaskPriority _priority = TaskPriority.medium;
  DateTime? _dueDate;
  bool _enableReminder = false;
  bool _addCalendarBlock = false;
  bool _inMyDay = true;
  bool _isImportant = false;
  RecurrenceConfig _recurrence = const RecurrenceConfig();
  final List<String> _steps = [];

  @override
  void dispose() {
    _goalCtrl.dispose();
    _notesCtrl.dispose();
    _newStepCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDueDate() async {
    final provider = context.read<AuraProvider>();
    final initial = _dueDate ?? DateTime.now().add(const Duration(days: 1));
    final d = await showKoshiraDatePicker(
      context: context,
      initialDate: initial,
      prefs: provider.nepaliCalendarPrefs,
    );
    if (d == null || !mounted) return;
    final t = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(initial),
    );
    if (t == null) return;
    setState(() {
      _dueDate = DateTime(d.year, d.month, d.day, t.hour, t.minute);
    });
  }

  Future<void> _launchWizardPlan() async {
    final title = _goalCtrl.text.trim();
    if (title.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter a task title first.')),
      );
      setState(() => _step = 0);
      return;
    }

    final provider = context.read<AuraProvider>();
    final listId = switch (_category) {
      'work' || 'project' => 'work',
      'health' => 'health',
      _ => 'personal',
    };

    await provider.addFullTodo(
      title: title,
      notes: _notesCtrl.text.trim(),
      listId: listId,
      inMyDay: _inMyDay,
      isImportant: _isImportant,
      dueDate: _dueDate,
      reminderAt: (_enableReminder && _dueDate != null)
          ? _dueDate!.subtract(const Duration(minutes: 30))
          : null,
      priority: _priority,
      recurrenceConfig: _recurrence,
      stepTitles: List<String>.from(_steps),
      alsoCreateCalendarBlock: _addCalendarBlock && _dueDate != null,
    );
    if (mounted) Navigator.of(context).pop(true);
  }

  void _addStep() {
    final t = _newStepCtrl.text.trim();
    if (t.isEmpty) return;
    setState(() {
      _steps.add(t);
      _newStepCtrl.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final aura = context.aura;
    return Scaffold(
      appBar: AppBar(title: const Text('New Koshira Task Wizard')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
            child: Row(
              children: List.generate(4, (i) {
                final active = i <= _step;
                return Expanded(
                  child: Container(
                    height: 6,
                    margin: EdgeInsets.only(right: i == 3 ? 0 : 8),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(8),
                      color: active
                          ? aura.primaryAccent
                          : aura.primaryAccent.withValues(alpha: 0.18),
                    ),
                  ),
                );
              }),
            ),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: switch (_step) {
                0 => _buildStep1Goal(aura),
                1 => _buildStep2ScheduleAndRecurrence(aura),
                2 => _buildStep3Subtasks(aura),
                _ => _buildStep4Review(aura),
              },
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  if (_step > 0)
                    OutlinedButton.icon(
                      onPressed: () => setState(() => _step--),
                      icon: const Icon(Icons.arrow_back_rounded),
                      label: const Text('Back'),
                    ),
                  const Spacer(),
                  if (_step < 3)
                    FilledButton.icon(
                      onPressed: () {
                        if (_step == 0 && _goalCtrl.text.trim().isEmpty) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Enter a task title to continue.'),
                            ),
                          );
                          return;
                        }
                        setState(() => _step++);
                      },
                      icon: const Icon(Icons.arrow_forward_rounded),
                      label: const Text('Continue'),
                    )
                  else
                    FilledButton.icon(
                      onPressed: _launchWizardPlan,
                      icon: const Icon(Icons.check_rounded),
                      label: const Text('Create Task'),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStep1Goal(AuraPalette aura) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Step 1 · What do you want to accomplish?',
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        const SizedBox(height: 8),
        Text(
          'Start fresh — only tasks and subtasks you enter are created inside Koshira.',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 14),
        TextField(
          key: const ValueKey('wizard_goal_input'),
          controller: _goalCtrl,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'Task Title',
            hintText: 'Type your task...',
            prefixIcon: Icon(Icons.edit_note_rounded),
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _notesCtrl,
          maxLines: 2,
          decoration: const InputDecoration(
            labelText: 'Notes (optional)',
            hintText: 'Add any details or context...',
          ),
        ),
        const SizedBox(height: 16),
        Text('Category', style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: _categories
              .map(
                (c) => ChoiceChip(
                  avatar: Icon(c.$3, size: 16),
                  label: Text(c.$2),
                  selected: _category == c.$1,
                  onSelected: (_) => setState(() => _category = c.$1),
                ),
              )
              .toList(),
        ),
      ],
    );
  }

  Widget _buildStep2ScheduleAndRecurrence(AuraPalette aura) {
    const dayLetters = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Step 2 · Deadline, Priority & Recurrence',
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        const SizedBox(height: 14),
        Text('Priority', style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          children: TaskPriority.values
              .map(
                (p) => ChoiceChip(
                  label: Text(p.label),
                  selected: _priority == p,
                  selectedColor: priorityColor(p).withValues(alpha: 0.25),
                  onSelected: (_) => setState(() => _priority = p),
                ),
              )
              .toList(),
        ),
        const SizedBox(height: 14),
        Card(
          child: Column(
            children: [
              ListTile(
                leading: Icon(Icons.event_rounded, color: aura.primaryAccent),
                title: const Text('Deadline (AD / BS · optional)'),
                subtitle: Text(
                  _dueDate == null
                      ? 'No deadline set'
                      : NepaliCalendarService.formatDateForPrefs(
                          _dueDate!,
                          context.read<AuraProvider>().nepaliCalendarPrefs,
                          includeTime: true,
                        ),
                ),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (_dueDate != null)
                      IconButton(
                        tooltip: 'Clear deadline',
                        icon: const Icon(Icons.clear_rounded, size: 18),
                        onPressed: () => setState(() => _dueDate = null),
                      ),
                    const Icon(Icons.edit_calendar_rounded),
                  ],
                ),
                onTap: _pickDueDate,
              ),
              const Divider(height: 1),
              SwitchListTile(
                value: _enableReminder,
                onChanged: (v) => setState(() => _enableReminder = v),
                title: const Text('Smart Reminder (30 min before deadline)'),
              ),
              SwitchListTile(
                value: _addCalendarBlock,
                onChanged: (v) => setState(() => _addCalendarBlock = v),
                title: const Text('Add Koshira event block on Calendar'),
              ),
              SwitchListTile(
                value: _inMyDay,
                onChanged: (v) => setState(() => _inMyDay = v),
                title: const Text('Include in Today & Morning Briefing'),
              ),
              SwitchListTile(
                value: _isImportant,
                onChanged: (v) => setState(() => _isImportant = v),
                title: const Text('Star as Important'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Text('Recurring Schedule', style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: 8),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final entry in const [
                      (RecurrenceFrequency.none, 'None'),
                      (RecurrenceFrequency.daily, 'Every day'),
                      (RecurrenceFrequency.weekdays, 'Weekdays'),
                      (RecurrenceFrequency.weekly, 'Weekly'),
                      (RecurrenceFrequency.monthly, 'Monthly'),
                      (RecurrenceFrequency.yearly, 'Yearly'),
                      (RecurrenceFrequency.custom, 'Custom'),
                    ])
                      ChoiceChip(
                        label: Text(entry.$2),
                        selected: _recurrence.frequency == entry.$1,
                        onSelected: (_) => setState(() {
                          _recurrence = _recurrence.copyWith(
                            frequency: entry.$1,
                            weekdays: entry.$1 == RecurrenceFrequency.weekdays
                                ? const [1, 2, 3, 4, 5]
                                : _recurrence.weekdays,
                          );
                        }),
                      ),
                  ],
                ),
                if (_recurrence.isRecurring) ...[
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      const Text('Every '),
                      SizedBox(
                        width: 60,
                        child: DropdownButton<int>(
                          value: _recurrence.interval.clamp(1, 12),
                          items: List.generate(
                            12,
                            (i) => DropdownMenuItem(
                              value: i + 1,
                              child: Text('${i + 1}'),
                            ),
                          ),
                          onChanged: (v) {
                            if (v != null) {
                              setState(() => _recurrence =
                                  _recurrence.copyWith(interval: v));
                            }
                          },
                        ),
                      ),
                      if (_recurrence.frequency == RecurrenceFrequency.custom)
                        DropdownButton<RecurrenceUnit>(
                          value: _recurrence.customUnit,
                          items: RecurrenceUnit.values
                              .map((u) => DropdownMenuItem(
                                    value: u,
                                    child: Text(u.name),
                                  ))
                              .toList(),
                          onChanged: (u) {
                            if (u != null) {
                              setState(() => _recurrence =
                                  _recurrence.copyWith(customUnit: u));
                            }
                          },
                        ),
                    ],
                  ),
                  if (_recurrence.frequency == RecurrenceFrequency.weekly ||
                      (_recurrence.frequency == RecurrenceFrequency.custom &&
                          _recurrence.customUnit == RecurrenceUnit.weeks)) ...[
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      children: List.generate(7, (idx) {
                        final wd = idx + 1;
                        final active = _recurrence.weekdays.contains(wd);
                        return FilterChip(
                          label: Text(dayLetters[idx]),
                          showCheckmark: false,
                          selected: active,
                          onSelected: (v) {
                            final next = List<int>.from(_recurrence.weekdays);
                            if (v) {
                              if (!next.contains(wd)) next.add(wd);
                            } else {
                              next.remove(wd);
                            }
                            next.sort();
                            setState(() => _recurrence =
                                _recurrence.copyWith(weekdays: next));
                          },
                        );
                      }),
                    ),
                  ],
                  const SizedBox(height: 8),
                  Text(
                    'Active rule: ${_recurrence.humanSummary}',
                    style: TextStyle(
                      color: aura.primaryAccent,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildStep3Subtasks(AuraPalette aura) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Step 3 · Your Subtasks (${_steps.length})',
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        const SizedBox(height: 6),
        Text(
          'Optional: add your own subtasks below. Nothing is prefilled automatically.',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _newStepCtrl,
                decoration: const InputDecoration(
                  hintText: 'Add a subtask...',
                  prefixIcon: Icon(Icons.add_task_rounded),
                ),
                onSubmitted: (_) => _addStep(),
              ),
            ),
            const SizedBox(width: 8),
            FilledButton(onPressed: _addStep, child: const Text('Add')),
          ],
        ),
        const SizedBox(height: 12),
        if (_steps.isEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                'No subtasks added yet. Continue to create your task without subtasks, or add your own above.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
          )
        else
          ..._steps.asMap().entries.map(
                (entry) => Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: ListTile(
                    leading: CircleAvatar(
                      radius: 14,
                      backgroundColor: aura.primaryAccent.withValues(alpha: 0.16),
                      child: Text(
                        '${entry.key + 1}',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: aura.primaryAccent,
                        ),
                      ),
                    ),
                    title: Text(entry.value),
                    trailing: IconButton(
                      icon: const Icon(Icons.close_rounded, size: 18),
                      onPressed: () =>
                          setState(() => _steps.removeAt(entry.key)),
                    ),
                  ),
                ),
              ),
      ],
    );
  }

  Widget _buildStep4Review(AuraPalette aura) {
    final title = _goalCtrl.text.trim();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Step 4 · Review & Create',
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        const SizedBox(height: 14),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            gradient: LinearGradient(
              colors: aura.heroGradient,
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title.isEmpty ? 'Untitled Task' : title,
                style: Theme.of(context)
                    .textTheme
                    .headlineSmall
                    ?.copyWith(color: Colors.white),
              ),
              const SizedBox(height: 8),
              Text(
                '${_priority.label} Priority'
                '${_dueDate != null ? ' · Due ${NepaliCalendarService.formatDateForPrefs(_dueDate!, context.read<AuraProvider>().nepaliCalendarPrefs, includeTime: true)}' : ''}'
                ' · ${_recurrence.humanSummary}',
                style: TextStyle(color: Colors.white.withValues(alpha: 0.9)),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Text(
          '${_steps.length} ${_steps.length == 1 ? 'Subtask' : 'Subtasks'}',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 6),
        if (_steps.isEmpty)
          Text(
            'No subtasks.',
            style: Theme.of(context).textTheme.bodySmall,
          )
        else
          ..._steps.map(
            (s) => ListTile(
              dense: true,
              leading: Icon(Icons.check_circle_outline_rounded,
                  color: aura.primaryAccent),
              title: Text(s),
            ),
          ),
      ],
    );
  }
}
