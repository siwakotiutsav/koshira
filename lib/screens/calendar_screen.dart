import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../models/models.dart';
import '../state/aura_provider.dart';
import '../theme/aura_theme.dart';
import '../widgets/shared_widgets.dart';
import 'calendar_wizard_screen.dart';

enum _CalendarViewMode { month, week }

class CalendarScreen extends StatefulWidget {
  const CalendarScreen({super.key});

  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends State<CalendarScreen> {
  DateTime _focusedMonth = DateTime(DateTime.now().year, DateTime.now().month);
  DateTime _selectedDay = DateTime(
    DateTime.now().year,
    DateTime.now().month,
    DateTime.now().day,
  );
  TaskSource? _sourceFilter;
  _CalendarViewMode _viewMode = _CalendarViewMode.month;

  bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  Color _sourceColor(TaskSource source, AuraProvider provider) {
    final c = provider.calendarColors;
    return switch (source) {
      TaskSource.google => Color(c.googleColor),
      TaskSource.outlook => Color(c.outlookColor),
      TaskSource.local => Color(c.localColor),
    };
  }

  Future<void> _showAddEventDialog() async {
    final titleCtrl = TextEditingController();
    final locCtrl = TextEditingController();
    TimeOfDay startTime = const TimeOfDay(hour: 10, minute: 0);
    TimeOfDay endTime = const TimeOfDay(hour: 11, minute: 0);
    bool addToTodo = true;

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: const Text('Schedule New Event'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: titleCtrl,
                  autofocus: true,
                  decoration: const InputDecoration(labelText: 'Event Title'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: locCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Location or Meeting Link',
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () async {
                          final picked = await showTimePicker(
                            context: ctx,
                            initialTime: startTime,
                          );
                          if (picked != null) setState(() => startTime = picked);
                        },
                        child: Text('Start ${startTime.format(ctx)}'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () async {
                          final picked = await showTimePicker(
                            context: ctx,
                            initialTime: endTime,
                          );
                          if (picked != null) setState(() => endTime = picked);
                        },
                        child: Text('End ${endTime.format(ctx)}'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: addToTodo,
                  onChanged: (v) => setState(() => addToTodo = v),
                  title: const Text('Also add to Scheduled To-Dos'),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );

    if (saved == true && titleCtrl.text.trim().isNotEmpty && mounted) {
      final s = DateTime(
        _selectedDay.year,
        _selectedDay.month,
        _selectedDay.day,
        startTime.hour,
        startTime.minute,
      );
      final e = DateTime(
        _selectedDay.year,
        _selectedDay.month,
        _selectedDay.day,
        endTime.hour,
        endTime.minute,
      );
      await context.read<AuraProvider>().addCalendarEvent(
            title: titleCtrl.text,
            location: locCtrl.text,
            startTime: s,
            endTime: e.isAfter(s) ? e : s.add(const Duration(hours: 1)),
            alsoAddToTodos: addToTodo,
          );
    }
  }

  Widget _buildCalendarSurface(AuraProvider provider, AuraPalette aura) {
    final today = DateTime.now();

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            // Clean Date Hierarchy & Navigation Row
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        DateFormat('MMMM yyyy').format(
                          _viewMode == _CalendarViewMode.month
                              ? _focusedMonth
                              : _selectedDay,
                        ),
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      Text(
                        _viewMode == _CalendarViewMode.month
                            ? 'Monthly overview'
                            : 'Week of ${DateFormat('MMM d').format(_startOfWeek(_selectedDay))}',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                  ),
                  onPressed: () => setState(() {
                    _focusedMonth = DateTime(today.year, today.month);
                    _selectedDay = DateTime(today.year, today.month, today.day);
                  }),
                  child: const Text('Today'),
                ),
                const SizedBox(width: 4),
                IconButton(
                  tooltip: _viewMode == _CalendarViewMode.month
                      ? 'Previous month'
                      : 'Previous week',
                  icon: const Icon(Icons.chevron_left_rounded),
                  onPressed: () => setState(() {
                    if (_viewMode == _CalendarViewMode.month) {
                      _focusedMonth = DateTime(
                        _focusedMonth.year,
                        _focusedMonth.month - 1,
                      );
                    } else {
                      _selectedDay =
                          _selectedDay.subtract(const Duration(days: 7));
                      _focusedMonth =
                          DateTime(_selectedDay.year, _selectedDay.month);
                    }
                  }),
                ),
                IconButton(
                  tooltip: _viewMode == _CalendarViewMode.month
                      ? 'Next month'
                      : 'Next week',
                  icon: const Icon(Icons.chevron_right_rounded),
                  onPressed: () => setState(() {
                    if (_viewMode == _CalendarViewMode.month) {
                      _focusedMonth = DateTime(
                        _focusedMonth.year,
                        _focusedMonth.month + 1,
                      );
                    } else {
                      _selectedDay = _selectedDay.add(const Duration(days: 7));
                      _focusedMonth =
                          DateTime(_selectedDay.year, _selectedDay.month);
                    }
                  }),
                ),
              ],
            ),
            const SizedBox(height: 12),

            // Weekday Header Row
            Row(
              children: const ['SUN', 'MON', 'TUE', 'WED', 'THU', 'FRI', 'SAT']
                  .map(
                    (d) => Expanded(
                      child: Center(
                        child: Text(
                          d,
                          style: Theme.of(context)
                              .textTheme
                              .labelSmall
                              ?.copyWith(
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.6,
                              ),
                        ),
                      ),
                    ),
                  )
                  .toList(),
            ),
            const SizedBox(height: 10),

            if (_viewMode == _CalendarViewMode.month)
              _buildMonthGrid(provider, aura, today)
            else
              _buildWeekStrip(provider, aura, today),
          ],
        ),
      ),
    );
  }

  DateTime _startOfWeek(DateTime d) {
    final daysFromSun = d.weekday % 7;
    return DateTime(d.year, d.month, d.day - daysFromSun);
  }

  Widget _buildWeekStrip(
    AuraProvider provider,
    AuraPalette aura,
    DateTime today,
  ) {
    final start = _startOfWeek(_selectedDay);
    return Row(
      children: List.generate(7, (idx) {
        final date = start.add(Duration(days: idx));
        return Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            child: SizedBox(
              height: 62,
              child: _buildDayCell(date, provider, aura, today),
            ),
          ),
        );
      }),
    );
  }

  Widget _buildMonthGrid(
    AuraProvider provider,
    AuraPalette aura,
    DateTime today,
  ) {
    final firstOfMonth = DateTime(_focusedMonth.year, _focusedMonth.month, 1);
    final daysInMonth =
        DateTime(_focusedMonth.year, _focusedMonth.month + 1, 0).day;
    final leadingBlanks = firstOfMonth.weekday % 7;
    final totalCells = ((leadingBlanks + daysInMonth + 6) ~/ 7) * 7;

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: totalCells,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 7,
        mainAxisSpacing: 6,
        crossAxisSpacing: 4,
        childAspectRatio: 1.05,
      ),
      itemBuilder: (context, idx) {
        final dayNum = idx - leadingBlanks + 1;
        if (dayNum < 1 || dayNum > daysInMonth) {
          return const SizedBox.shrink();
        }
        final date = DateTime(_focusedMonth.year, _focusedMonth.month, dayNum);
        return _buildDayCell(date, provider, aura, today);
      },
    );
  }

  Widget _buildDayCell(
    DateTime date,
    AuraProvider provider,
    AuraPalette aura,
    DateTime today,
  ) {
    final isSelected = _sameDay(date, _selectedDay);
    final isToday = _sameDay(date, today);
    final events = provider.eventsForDay(date);
    final hasOutlook = events.any((e) => e.source == TaskSource.outlook);
    final hasGoogle = events.any((e) => e.source == TaskSource.google);
    final hasLocal = events.any((e) => e.source == TaskSource.local);

    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () => setState(() {
        _selectedDay = date;
        _focusedMonth = DateTime(date.year, date.month);
      }),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          color: isSelected
              ? aura.primaryAccent
              : isToday
                  ? aura.primaryAccent.withValues(alpha: 0.14)
                  : Colors.transparent,
          border: isToday && !isSelected
              ? Border.all(color: aura.primaryAccent, width: 1.3)
              : null,
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              '${date.day}',
              style: TextStyle(
                fontWeight:
                    isSelected || isToday ? FontWeight.w800 : FontWeight.w500,
                color: isSelected ? Colors.white : null,
              ),
            ),
            if (events.isNotEmpty) ...[
              const SizedBox(height: 4),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (hasGoogle)
                    _dot(
                      isSelected
                          ? Colors.white
                          : _sourceColor(TaskSource.google, provider),
                    ),
                  if (hasOutlook)
                    _dot(
                      isSelected
                          ? Colors.white
                          : _sourceColor(TaskSource.outlook, provider),
                    ),
                  if (hasLocal)
                    _dot(
                      isSelected
                          ? Colors.white
                          : _sourceColor(TaskSource.local, provider),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _dot(Color color) => Container(
        width: 5,
        height: 5,
        margin: const EdgeInsets.symmetric(horizontal: 1.5),
        decoration: BoxDecoration(shape: BoxShape.circle, color: color),
      );

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AuraProvider>();
    final aura = context.aura;

    final dayEvents = provider.eventsForDay(_selectedDay).where((e) {
      if (_sourceFilter == null) return true;
      return e.source == _sourceFilter;
    }).toList();

    return Scaffold(
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 100),
        children: [
          // Calendar Title on its own dedicated top row
          Text(
            'Calendar',
            style: Theme.of(context).textTheme.headlineMedium,
          ),
          const SizedBox(height: 4),
          Text(
            provider.syncStatusMessage,
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 12),

          // Dedicated Action Buttons Row underneath title
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton.tonalIcon(
                onPressed: provider.isSyncingCalendar
                    ? null
                    : () => provider.syncCalendars(),
                icon: provider.isSyncingCalendar
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.sync_rounded, size: 18),
                label: const Text('Sync'),
              ),
              FilledButton.tonalIcon(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => const CalendarWizardScreen(),
                  ),
                ),
                icon: const Icon(Icons.auto_fix_high_rounded, size: 18),
                label: const Text('Wizards'),
              ),
              FilledButton.icon(
                onPressed: _showAddEventDialog,
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('Add Event'),
              ),
              OutlinedButton.icon(
                onPressed: () {
                  if (provider.isSpeaking) {
                    provider.stopSpeaking();
                  } else {
                    provider.speakDaySchedule(_selectedDay);
                  }
                },
                icon: Icon(
                  provider.isSpeaking
                      ? Icons.stop_rounded
                      : Icons.volume_up_rounded,
                  size: 18,
                ),
                label: Text(provider.isSpeaking ? 'Stop' : 'Read Agenda'),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // View Mode Switcher (Month / Week) + Source Filter Strip
          Row(
            children: [
              SegmentedButton<_CalendarViewMode>(
                segments: const [
                  ButtonSegment(
                    value: _CalendarViewMode.month,
                    icon: Icon(Icons.calendar_view_month_rounded, size: 16),
                    label: Text('Month'),
                  ),
                  ButtonSegment(
                    value: _CalendarViewMode.week,
                    icon: Icon(Icons.calendar_view_week_rounded, size: 16),
                    label: Text('Week'),
                  ),
                ],
                selected: {_viewMode},
                onSelectionChanged: (set) =>
                    setState(() => _viewMode = set.first),
              ),
            ],
          ),
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                ChoiceChip(
                  label: const Text('All Sources'),
                  selected: _sourceFilter == null,
                  onSelected: (_) => setState(() => _sourceFilter = null),
                ),
                const SizedBox(width: 8),
                ChoiceChip(
                  label: const Text('Google'),
                  avatar: Icon(
                    Icons.event_available_rounded,
                    size: 16,
                    color: _sourceColor(TaskSource.google, provider),
                  ),
                  selected: _sourceFilter == TaskSource.google,
                  onSelected: (_) =>
                      setState(() => _sourceFilter = TaskSource.google),
                ),
                const SizedBox(width: 8),
                ChoiceChip(
                  label: const Text('Outlook'),
                  avatar: Icon(
                    Icons.mail_outline_rounded,
                    size: 16,
                    color: _sourceColor(TaskSource.outlook, provider),
                  ),
                  selected: _sourceFilter == TaskSource.outlook,
                  onSelected: (_) =>
                      setState(() => _sourceFilter = TaskSource.outlook),
                ),
                const SizedBox(width: 8),
                ChoiceChip(
                  label: const Text('Koshira'),
                  avatar: Icon(
                    Icons.auto_awesome_rounded,
                    size: 16,
                    color: _sourceColor(TaskSource.local, provider),
                  ),
                  selected: _sourceFilter == TaskSource.local,
                  onSelected: (_) =>
                      setState(() => _sourceFilter = TaskSource.local),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // Calendar Surface Card
          _buildCalendarSurface(provider, aura),
          const SizedBox(height: 22),

          // Selected Day Agenda Header
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      DateFormat('EEEE, MMMM d').format(_selectedDay),
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    Text(
                      '${dayEvents.length} ${dayEvents.length == 1 ? 'event' : 'events'} scheduled',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              TextButton.icon(
                onPressed: _showAddEventDialog,
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('New Event'),
              ),
            ],
          ),
          const SizedBox(height: 10),

          if (dayEvents.isEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Row(
                  children: [
                    Icon(
                      Icons.event_note_rounded,
                      color: aura.primaryAccent.withValues(alpha: 0.7),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'No events scheduled on this day.',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                    FilledButton.tonal(
                      onPressed: _showAddEventDialog,
                      child: const Text('Add Event'),
                    ),
                  ],
                ),
              ),
            )
          else
            ...dayEvents.map((evt) {
              final accent = _sourceColor(evt.source, provider);
              return Card(
                margin: const EdgeInsets.only(bottom: 10),
                child: IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Container(
                        width: 4,
                        decoration: BoxDecoration(
                          color: accent,
                          borderRadius: const BorderRadius.horizontal(
                            left: Radius.circular(20),
                          ),
                        ),
                      ),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              SizedBox(
                                width: 74,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      DateFormat('h:mm a').format(evt.startTime),
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 12,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      DateFormat('h:mm a').format(evt.endTime),
                                      style: Theme.of(context)
                                          .textTheme
                                          .labelSmall,
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      evt.title,
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleMedium
                                          ?.copyWith(
                                            decoration: evt.isCompleted
                                                ? TextDecoration.lineThrough
                                                : null,
                                          ),
                                    ),
                                    const SizedBox(height: 4),
                                    Wrap(
                                      spacing: 8,
                                      runSpacing: 4,
                                      crossAxisAlignment:
                                          WrapCrossAlignment.center,
                                      children: [
                                        SourceBadge(
                                          source: evt.source,
                                          compact: true,
                                        ),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 6,
                                            vertical: 2,
                                          ),
                                          decoration: BoxDecoration(
                                            color: evt.isDeviceCalendar
                                                ? Colors.teal
                                                    .withValues(alpha: 0.16)
                                                : (evt.isReadOnly
                                                    ? Colors.blueGrey
                                                        .withValues(alpha: 0.16)
                                                    : aura.primaryAccent
                                                        .withValues(
                                                            alpha: 0.14)),
                                            borderRadius:
                                                BorderRadius.circular(8),
                                          ),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Icon(
                                                evt.isDeviceCalendar
                                                    ? Icons.phone_android_rounded
                                                    : (evt.isReadOnly
                                                        ? Icons
                                                            .lock_outline_rounded
                                                        : Icons.edit_outlined),
                                                size: 11,
                                                color: evt.isDeviceCalendar
                                                    ? Colors.teal
                                                    : (evt.isReadOnly
                                                        ? Colors.blueGrey
                                                        : aura.primaryAccent),
                                              ),
                                              const SizedBox(width: 3),
                                              Text(
                                                evt.isDeviceCalendar
                                                    ? (evt.calendarName.isNotEmpty
                                                        ? 'Device · ${evt.calendarName}'
                                                        : 'Device Calendar')
                                                    : (evt.isReadOnly
                                                        ? 'Read-Only .ics'
                                                        : 'Koshira Event'),
                                                style: TextStyle(
                                                  fontSize: 10,
                                                  fontWeight: FontWeight.w700,
                                                  color: evt.isDeviceCalendar
                                                      ? Colors.teal
                                                      : (evt.isReadOnly
                                                          ? Colors.blueGrey
                                                          : aura.primaryAccent),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        if (evt.location.isNotEmpty)
                                          Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              const Icon(
                                                Icons.place_outlined,
                                                size: 13,
                                              ),
                                              const SizedBox(width: 3),
                                              Text(
                                                evt.location,
                                                style: Theme.of(context)
                                                    .textTheme
                                                    .bodySmall,
                                              ),
                                            ],
                                          ),
                                      ],
                                    ),
                                    if (evt.description.isNotEmpty) ...[
                                      const SizedBox(height: 4),
                                      Text(
                                        evt.description,
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodySmall,
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                              if (!evt.isReadOnly)
                                IconButton(
                                  visualDensity: VisualDensity.compact,
                                  tooltip: 'Delete Koshira event',
                                  icon: const Icon(Icons.delete_outline_rounded,
                                      size: 19),
                                  onPressed: () =>
                                      provider.deleteCalendarEvent(evt.id),
                                ),
                              IconButton(
                                visualDensity: VisualDensity.compact,
                                tooltip: 'Copy into Koshira Tasks',
                                icon: const Icon(Icons.playlist_add_rounded),
                                color: aura.primaryAccent,
                                onPressed: () async {
                                  await provider.convertEventToTodo(evt);
                                  if (context.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text(
                                          'Copied into Koshira Tasks',
                                        ),
                                      ),
                                    );
                                  }
                                },
                              ),
                              Checkbox(
                                value: evt.isCompleted,
                                onChanged: (_) => provider
                                    .toggleCalendarEventCompleted(evt.id),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }
}
