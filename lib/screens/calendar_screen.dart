import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../models/models.dart';
import '../services/nepali_calendar_service.dart';
import '../services/nepali_festivals_data.dart';
import '../state/aura_provider.dart';
import '../theme/aura_theme.dart';
import '../widgets/nepali_date_picker_dialog.dart';
import '../widgets/shared_widgets.dart';
import 'calendar_wizard_screen.dart';

enum _CalendarViewMode { month, week, day }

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
    final provider = context.read<AuraProvider>();
    final titleCtrl = TextEditingController();
    final locCtrl = TextEditingController();
    DateTime pickedDay = _selectedDay;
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
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: () async {
                      final d = await showKoshiraDatePicker(
                        context: ctx,
                        initialDate: pickedDay,
                        prefs: provider.nepaliCalendarPrefs,
                      );
                      if (d != null) setState(() => pickedDay = d);
                    },
                    icon: const Icon(Icons.calendar_month_rounded, size: 16),
                    label: Text(
                      NepaliCalendarService.formatDateForPrefs(
                        pickedDay,
                        provider.nepaliCalendarPrefs,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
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
        pickedDay.year,
        pickedDay.month,
        pickedDay.day,
        startTime.hour,
        startTime.minute,
      );
      final e = DateTime(
        pickedDay.year,
        pickedDay.month,
        pickedDay.day,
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

  Future<void> _showNepaliSettingsDialog(AuraProvider provider) async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => Consumer<AuraProvider>(
        builder: (ctx, p, _) {
          final np = p.nepaliCalendarPrefs;
          return AlertDialog(
            title: const Text('Nepali Calendar (Bikram Sambat)'),
            content: SizedBox(
              width: 380,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Calendar Display Mode',
                      style: Theme.of(ctx).textTheme.titleSmall,
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: CalendarDisplayMode.values
                          .map(
                            (mode) => ChoiceChip(
                              label: Text(mode.label),
                              selected: np.displayMode == mode,
                              onSelected: (_) => p.updateNepaliCalendarPrefs(
                                np.copyWith(displayMode: mode),
                              ),
                            ),
                          )
                          .toList(),
                    ),
                    const SizedBox(height: 10),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      value: np.useNepaliNumerals,
                      onChanged: (v) => p.updateNepaliCalendarPrefs(
                        np.copyWith(useNepaliNumerals: v),
                      ),
                      title: const Text('Use Nepali Numerals (०–९)'),
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      value: np.showFestivals,
                      onChanged: (v) => p.updateNepaliCalendarPrefs(
                        np.copyWith(showFestivals: v),
                      ),
                      title: const Text('Show Nepali Festivals & Holidays'),
                    ),
                    const Divider(),
                    Text(
                      'Supported offline BS conversion: ${NepaliCalendarService.minSupportedBsYear}–${NepaliCalendarService.maxSupportedBsYear} BS (verified Nepal Panchanga month lengths).',
                      style: Theme.of(ctx).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              FilledButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Done'),
              ),
            ],
          );
        },
      ),
    );
  }

  /// Authentic muted Nepali Patro red accent adapted for high contrast in
  /// both Classic (light) and Dark modes (used for Saturdays & Nepal Rajpatra
  /// public holidays/festivals).
  Color _patroRed(Brightness brightness) => brightness == Brightness.dark
      ? const Color(0xFFEF6C6C)
      : const Color(0xFFB91C1C);

  Widget _buildCalendarSurface(AuraProvider provider, AuraPalette aura) {
    final today = DateTime.now();
    final np = provider.nepaliCalendarPrefs;
    final brightness = Theme.of(context).brightness;
    final patroRed = _patroRed(brightness);
    final anchor =
        _viewMode == _CalendarViewMode.month ? _focusedMonth : _selectedDay;
    final adHeader = DateFormat('MMMM yyyy').format(anchor);
    final bsSpan = NepaliCalendarService.formatBsSpanForAdMonth(
      anchor,
      useNepaliNumerals: np.useNepaliNumerals,
    );
    // Authentic Nepali Patro header: show BS month/year prominently alongside AD
    final showBsProminent = np.displayMode != CalendarDisplayMode.gregorianOnly;
    final headerPrimary = showBsProminent ? bsSpan : adHeader;
    final headerSecondary = switch (np.displayMode) {
      CalendarDisplayMode.dual => adHeader,
      CalendarDisplayMode.nepaliOnly => adHeader,
      CalendarDisplayMode.gregorianOnly => _viewMode == _CalendarViewMode.month
          ? 'Monthly overview'
          : _viewMode == _CalendarViewMode.week
              ? 'Week of ${DateFormat('MMM d').format(_startOfWeek(_selectedDay))}'
              : DateFormat('EEEE, MMM d').format(_selectedDay),
    };
    final weekdays = np.displayMode == CalendarDisplayMode.nepaliOnly
        ? NepaliCalendarService.nepaliWeekdaysShortSunFirst
        : const ['SUN', 'MON', 'TUE', 'WED', 'THU', 'FRI', 'SAT'];
    final nepaliWeekdays = NepaliCalendarService.nepaliWeekdaysShortSunFirst;

    return Card(
      key: const ValueKey('nepali_patro_surface_card'),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          // Clean Authentic Patro Header Strip (BS prominently alongside AD)
          Container(
            padding: const EdgeInsets.fromLTRB(16, 14, 10, 12),
            decoration: BoxDecoration(
              color: aura.primaryAccent.withValues(alpha: 0.08),
              border: Border(
                bottom: BorderSide(color: aura.glassBorder, width: 1.0),
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        headerPrimary,
                        key: const ValueKey('patro_header_primary'),
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.2,
                            ),
                      ),
                      const SizedBox(height: 2),
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: aura.primaryAccent.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              headerSecondary,
                              key: const ValueKey('patro_header_secondary'),
                              style: Theme.of(context)
                                  .textTheme
                                  .labelSmall
                                  ?.copyWith(
                                    color: aura.primaryAccent,
                                    fontWeight: FontWeight.w700,
                                  ),
                            ),
                          ),
                          if (showBsProminent) ...[
                            const SizedBox(width: 8),
                            Text(
                              'शनिवार & बिदा',
                              style: TextStyle(
                                color: patroRed,
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                  ),
                  onPressed: () => setState(() {
                    _focusedMonth = DateTime(today.year, today.month);
                    _selectedDay = DateTime(today.year, today.month, today.day);
                  }),
                  child: const Text('Today'),
                ),
                const SizedBox(width: 2),
                IconButton(
                  tooltip: 'Previous',
                  icon: const Icon(Icons.chevron_left_rounded),
                  onPressed: () => setState(() {
                    if (_viewMode == _CalendarViewMode.month) {
                      _focusedMonth = DateTime(
                        _focusedMonth.year,
                        _focusedMonth.month - 1,
                      );
                    } else if (_viewMode == _CalendarViewMode.week) {
                      _selectedDay =
                          _selectedDay.subtract(const Duration(days: 7));
                      _focusedMonth =
                          DateTime(_selectedDay.year, _selectedDay.month);
                    } else {
                      _selectedDay =
                          _selectedDay.subtract(const Duration(days: 1));
                      _focusedMonth =
                          DateTime(_selectedDay.year, _selectedDay.month);
                    }
                  }),
                ),
                IconButton(
                  tooltip: 'Next',
                  icon: const Icon(Icons.chevron_right_rounded),
                  onPressed: () => setState(() {
                    if (_viewMode == _CalendarViewMode.month) {
                      _focusedMonth = DateTime(
                        _focusedMonth.year,
                        _focusedMonth.month + 1,
                      );
                    } else if (_viewMode == _CalendarViewMode.week) {
                      _selectedDay = _selectedDay.add(const Duration(days: 7));
                      _focusedMonth =
                          DateTime(_selectedDay.year, _selectedDay.month);
                    } else {
                      _selectedDay = _selectedDay.add(const Duration(days: 1));
                      _focusedMonth =
                          DateTime(_selectedDay.year, _selectedDay.month);
                    }
                  }),
                ),
              ],
            ),
          ),

          if (_viewMode != _CalendarViewMode.day) ...[
            // Crisp Patro Weekday Header Strip (Saturday highlighted in muted red)
            Container(
              decoration: BoxDecoration(
                color: aura.cardBackground,
                border: Border(
                  bottom: BorderSide(color: aura.glassBorder, width: 1.0),
                ),
              ),
              child: Row(
                children: List.generate(7, (idx) {
                  final isSaturday = idx == 6;
                  return Expanded(
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 9),
                      decoration: BoxDecoration(
                        color: isSaturday
                            ? patroRed.withValues(alpha: 0.08)
                            : Colors.transparent,
                        border: idx < 6
                            ? Border(
                                right: BorderSide(
                                  color: aura.glassBorder.withValues(alpha: 0.55),
                                  width: 0.6,
                                ),
                              )
                            : null,
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            weekdays[idx],
                            style: Theme.of(context)
                                .textTheme
                                .labelSmall
                                ?.copyWith(
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.5,
                                  color: isSaturday
                                      ? patroRed
                                      : aura.textStrong,
                                ),
                          ),
                          if (np.displayMode == CalendarDisplayMode.dual)
                            Text(
                              nepaliWeekdays[idx],
                              style: TextStyle(
                                fontSize: 9.5,
                                fontWeight: FontWeight.w700,
                                color: isSaturday
                                    ? patroRed.withValues(alpha: 0.9)
                                    : aura.textMuted,
                              ),
                            ),
                        ],
                      ),
                    ),
                  );
                }),
              ),
            ),

            if (_viewMode == _CalendarViewMode.month)
              _buildMonthGrid(provider, aura, today)
            else
              _buildWeekStrip(provider, aura, today),
          ],
        ],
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
          child: SizedBox(
            height: 70,
            child: _buildDayCell(
              date,
              provider,
              aura,
              today,
              showRightBorder: idx < 6,
              showBottomBorder: false,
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
    final rowCount = totalCells ~/ 7;

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: totalCells,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 7,
        mainAxisSpacing: 0,
        crossAxisSpacing: 0,
        childAspectRatio: 0.86,
      ),
      itemBuilder: (context, idx) {
        final col = idx % 7;
        final row = idx ~/ 7;
        final showRight = col < 6;
        final showBottom = row < rowCount - 1;
        final dayNum = idx - leadingBlanks + 1;
        if (dayNum < 1 || dayNum > daysInMonth) {
          return Container(
            decoration: BoxDecoration(
              color: aura.scaffoldBackground.withValues(alpha: 0.35),
              border: Border(
                right: showRight
                    ? BorderSide(
                        color: aura.glassBorder.withValues(alpha: 0.65),
                        width: 0.7,
                      )
                    : BorderSide.none,
                bottom: showBottom
                    ? BorderSide(
                        color: aura.glassBorder.withValues(alpha: 0.65),
                        width: 0.7,
                      )
                    : BorderSide.none,
              ),
            ),
          );
        }
        final date = DateTime(_focusedMonth.year, _focusedMonth.month, dayNum);
        return _buildDayCell(
          date,
          provider,
          aura,
          today,
          showRightBorder: showRight,
          showBottomBorder: showBottom,
        );
      },
    );
  }

  Widget _buildDayCell(
    DateTime date,
    AuraProvider provider,
    AuraPalette aura,
    DateTime today, {
    bool showRightBorder = true,
    bool showBottomBorder = true,
  }) {
    final isSelected = _sameDay(date, _selectedDay);
    final isToday = _sameDay(date, today);
    final isSaturday = date.weekday == DateTime.saturday;
    final events = provider.eventsForDay(date);
    final np = provider.nepaliCalendarPrefs;
    final bs = np.displayMode == CalendarDisplayMode.gregorianOnly
        ? null
        : NepaliCalendarService.tryAdToBs(date).value;
    final festivals = np.showFestivals
        ? NepaliFestivalsDatabase.festivalsForAdDate(date)
        : const <NepaliFestival>[];
    final hasFestival = festivals.isNotEmpty;
    final isPublicHoliday = festivals.any(
      (f) => f.category == NepaliHolidayCategory.nationalHoliday,
    );
    final isPatroHolidayAccent = isSaturday || isPublicHoliday || hasFestival;
    final patroRed = _patroRed(Theme.of(context).brightness);

    final hasOutlook = events.any((e) => e.source == TaskSource.outlook);
    final hasGoogle = events.any((e) => e.source == TaskSource.google);
    final hasLocal = events.any((e) => e.source == TaskSource.local);

    // Clear Patro hierarchy: BS primary bold centered in Dual & Nepali modes;
    // AD smaller in the corner (or AD primary when Gregorian-only).
    final String primaryDayText;
    final String? cornerDayText;
    if (np.displayMode == CalendarDisplayMode.gregorianOnly || bs == null) {
      primaryDayText = '${date.day}';
      cornerDayText = null;
    } else if (np.displayMode == CalendarDisplayMode.nepaliOnly) {
      primaryDayText = NepaliCalendarService.formatNumber(
        bs.day,
        useNepaliNumerals: np.useNepaliNumerals,
      );
      cornerDayText = null;
    } else {
      // Dual mode: bold BS date centered + crisp AD date in top-right corner
      primaryDayText = NepaliCalendarService.formatNumber(
        bs.day,
        useNepaliNumerals: np.useNepaliNumerals,
      );
      cornerDayText = '${date.day}';
    }

    final cellBg = isSelected
        ? aura.primaryAccent
        : isToday
            ? aura.primaryAccent.withValues(alpha: 0.14)
            : isPatroHolidayAccent
                ? patroRed.withValues(alpha: 0.06)
                : Colors.transparent;

    final primaryTextColor = isSelected
        ? aura.onPrimaryAccent
        : isPatroHolidayAccent
            ? patroRed
            : aura.textStrong;

    final cornerTextColor = isSelected
        ? aura.onPrimaryAccent.withValues(alpha: 0.82)
        : isPatroHolidayAccent
            ? patroRed.withValues(alpha: 0.78)
            : aura.textMuted;

    final borderSide = BorderSide(
      color: aura.glassBorder.withValues(alpha: 0.75),
      width: 0.75,
    );

    return InkWell(
      key: ValueKey('patro_day_${date.year}_${date.month}_${date.day}'),
      onTap: () => setState(() {
        _selectedDay = date;
        _focusedMonth = DateTime(date.year, date.month);
      }),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        decoration: BoxDecoration(
          color: cellBg,
          border: isToday && !isSelected
              ? Border.all(color: aura.primaryAccent, width: 1.6)
              : Border(
                  right: showRightBorder ? borderSide : BorderSide.none,
                  bottom: showBottomBorder ? borderSide : BorderSide.none,
                ),
        ),
        child: Stack(
          children: [
            // Secondary date cleanly tucked in the top-right corner
            if (cornerDayText != null)
              Positioned(
                top: 3,
                right: 4,
                child: Text(
                  cornerDayText,
                  style: TextStyle(
                    fontSize: 10,
                    height: 1.0,
                    fontWeight: FontWeight.w700,
                    color: cornerTextColor,
                  ),
                ),
              ),

            // Bold, high-contrast centered primary date number
            Center(
              child: Padding(
                padding: EdgeInsets.only(
                  bottom: (events.isNotEmpty || hasFestival) ? 6 : 0,
                ),
                child: Text(
                  primaryDayText,
                  style: TextStyle(
                    fontSize: 17.5,
                    height: 1.05,
                    fontWeight: FontWeight.w800,
                    color: primaryTextColor,
                  ),
                ),
              ),
            ),

            // Subtle indicator dots along the bottom edge
            if (events.isNotEmpty || hasFestival)
              Positioned(
                left: 0,
                right: 0,
                bottom: 4,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (hasFestival)
                      _dot(isSelected ? aura.onPrimaryAccent : patroRed),
                    if (hasGoogle)
                      _dot(
                        isSelected
                            ? aura.onPrimaryAccent
                            : _sourceColor(TaskSource.google, provider),
                      ),
                    if (hasOutlook)
                      _dot(
                        isSelected
                            ? aura.onPrimaryAccent
                            : _sourceColor(TaskSource.outlook, provider),
                      ),
                    if (hasLocal)
                      _dot(
                        isSelected
                            ? aura.onPrimaryAccent
                            : _sourceColor(TaskSource.local, provider),
                      ),
                  ],
                ),
              ),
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
                key: const ValueKey('calendar_nepali_settings_btn'),
                onPressed: () => _showNepaliSettingsDialog(provider),
                icon: const Icon(Icons.translate_rounded, size: 17),
                label: Text(provider.nepaliCalendarPrefs.displayMode.shortLabel),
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

          // View Mode Switcher (Month / Week / Day) + Source Filter Strip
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
                  ButtonSegment(
                    value: _CalendarViewMode.day,
                    icon: Icon(Icons.calendar_view_day_rounded, size: 16),
                    label: Text('Day'),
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

          // Selected Day Agenda Header (Dual AD / BS Date)
          Builder(
            builder: (context) {
              final np = provider.nepaliCalendarPrefs;
              final bsRes = NepaliCalendarService.tryAdToBs(_selectedDay);
              final selectedFestivals = np.showFestivals
                  ? NepaliFestivalsDatabase.festivalsForAdDate(_selectedDay)
                  : const <NepaliFestival>[];

              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              np.displayMode == CalendarDisplayMode.nepaliOnly &&
                                      bsRes.isSupported
                                  ? '${NepaliCalendarService.formatBsFull(bsRes.value!, useNepaliNumerals: np.useNepaliNumerals)} BS · ${bsRes.value!.weekdayNepali}'
                                  : DateFormat('EEEE, MMMM d').format(_selectedDay),
                              style: Theme.of(context).textTheme.titleLarge,
                            ),
                            if (np.displayMode == CalendarDisplayMode.dual &&
                                bsRes.isSupported)
                              Text(
                                '${NepaliCalendarService.formatBsFull(bsRes.value!, useNepaliNumerals: np.useNepaliNumerals)} BS · ${bsRes.value!.weekdayNepali}',
                                style: Theme.of(context)
                                    .textTheme
                                    .bodySmall
                                    ?.copyWith(
                                      color: aura.primaryAccent,
                                      fontWeight: FontWeight.w700,
                                    ),
                              )
                            else if (np.displayMode ==
                                    CalendarDisplayMode.nepaliOnly &&
                                !bsRes.isSupported)
                              Text(
                                bsRes.error ?? 'Out of supported BS range',
                                style: Theme.of(context).textTheme.bodySmall,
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
                  if (selectedFestivals.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    ...selectedFestivals.map((fest) {
                      final remEnabled = np.enabledFestivalReminderIds
                          .contains(fest.id);
                      return Card(
                        margin: const EdgeInsets.only(bottom: 8),
                        color: Colors.amber.withValues(alpha: 0.10),
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  const Icon(
                                    Icons.celebration_rounded,
                                    size: 18,
                                    color: Colors.amber,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      '${fest.name} · ${fest.nepaliName}',
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleMedium
                                          ?.copyWith(
                                              fontWeight: FontWeight.w700),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Wrap(
                                spacing: 6,
                                runSpacing: 4,
                                children: [
                                  Chip(
                                    visualDensity: VisualDensity.compact,
                                    label: Text(
                                      fest.category.label,
                                      style: const TextStyle(fontSize: 10.5),
                                    ),
                                  ),
                                  Chip(
                                    visualDensity: VisualDensity.compact,
                                    label: Text(
                                      '${DateFormat('MMM d, y').format(fest.adDate)} · ${fest.formattedBsDate(useNepaliNumerals: np.useNepaliNumerals)}',
                                      style: const TextStyle(fontSize: 10.5),
                                    ),
                                  ),
                                  if (!fest.verified)
                                    const Chip(
                                      visualDensity: VisualDensity.compact,
                                      label: Text(
                                        'Unconfirmed future date',
                                        style: TextStyle(fontSize: 10.5),
                                      ),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Text(
                                fest.description,
                                style: Theme.of(context)
                                    .textTheme
                                    .bodySmall
                                    ?.copyWith(height: 1.4),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Community/Region: ${fest.community} (${fest.region})\nSource: ${fest.source}',
                                style: Theme.of(context)
                                    .textTheme
                                    .labelSmall
                                    ?.copyWith(height: 1.35),
                              ),
                              if (fest.verified) ...[
                                const SizedBox(height: 8),
                                Align(
                                  alignment: Alignment.centerLeft,
                                  child: FilterChip(
                                    avatar: Icon(
                                      remEnabled
                                          ? Icons.notifications_active_rounded
                                          : Icons.notifications_none_rounded,
                                      size: 16,
                                    ),
                                    label: Text(
                                      remEnabled
                                          ? 'Reminder active (${np.festivalReminderDaysBefore}d before)'
                                          : 'Remind me before ${fest.name}',
                                    ),
                                    selected: remEnabled,
                                    onSelected: (_) => provider
                                        .toggleNepaliFestivalReminder(fest.id),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      );
                    }),
                  ],
                ],
              );
            },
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
