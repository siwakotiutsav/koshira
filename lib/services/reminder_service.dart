import 'package:uuid/uuid.dart';
import '../models/models.dart';
import 'morning_briefing_service.dart';
import 'nepali_festivals_data.dart';
import 'platform_notify.dart';

class ReminderService {
  static const _uuid = Uuid();

  /// Applies smart scheduling: if [proposed] falls inside Quiet Hours and the
  /// reminder isn't an allowed Morning Briefing, defers to Quiet Hours end.
  static DateTime smartScheduleTime({
    required DateTime proposed,
    required ReminderType type,
    required QuietHoursConfig quietHours,
  }) {
    if (type == ReminderType.morningBriefing &&
        quietHours.allowMorningBriefing) {
      return proposed;
    }
    if (quietHours.isQuietAt(proposed)) {
      return quietHours.nextActiveTime(proposed);
    }
    return proposed;
  }

  /// Generates smart reminders across all 6 supported notification types:
  /// 1. Task reminders
  /// 2. Meeting reminders
  /// 3. Habit reminders
  /// 4. Focus session start reminders
  /// 5. Morning briefing notifications (respecting days of operation & briefing time)
  /// 6. Daily planning reminders
  static List<ReminderItem> syncSmartReminders({
    required List<ReminderItem> existing,
    required List<TodoItem> todos,
    required List<CalendarEvent> events,
    required List<HabitItem> habits,
    required List<AlarmModel> alarms,
    required QuietHoursConfig quietHours,
    MorningBriefingConfig? briefingConfig,
    WeatherData? weather,
    bool useFahrenheit = true,
    NepaliCalendarPrefs? nepaliCalendarPrefs,
    DateTime? now,
  }) {
    final base = now ?? DateTime.now();
    final updated = List<ReminderItem>.from(existing);
    final enabledFestIds =
        nepaliCalendarPrefs?.enabledFestivalReminderIds.toSet() ?? const {};
    // Remove un-selected festival reminders cleanly
    updated.removeWhere(
      (r) =>
          r.linkedEntityId != null &&
          r.linkedEntityId!.startsWith('np_fest_') &&
          !enabledFestIds.contains(r.linkedEntityId!.substring(8)),
    );
    final linkedIds = updated
        .where((r) => r.linkedEntityId != null)
        .map((r) => r.linkedEntityId!)
        .toSet();

    // 1. Task Reminders (30 min before due date).
    // Avoid duplicate notifications: if a calendar-derived task already has
    // an external calendar reminder (Google / Outlook / Phone) and the user did
    // not explicitly set an extra Koshira reminderAt, skip auto-creating one.
    for (final todo in todos) {
      if (todo.isCompleted || todo.dueDate == null) continue;
      if (todo.isCalendarDerived &&
          todo.reminderAt == null &&
          (todo.calendarLink?.hasExternalReminder ?? true)) {
        continue;
      }
      final key = 'task_${todo.id}';
      if (linkedIds.contains(key)) continue;
      final rawTime =
          todo.reminderAt ?? todo.dueDate!.subtract(const Duration(minutes: 30));
      if (rawTime.isAfter(base.subtract(const Duration(hours: 2))) &&
          rawTime.isBefore(base.add(const Duration(days: 7)))) {
        updated.add(
          ReminderItem(
            id: _uuid.v4(),
            title: todo.title,
            body: todo.isRecurring
                ? 'Recurring task · ${todo.recurrenceSummary}'
                : 'Task due soon · ${todo.priority.label} priority',
            type: ReminderType.task,
            scheduledAt: smartScheduleTime(
              proposed: rawTime,
              type: ReminderType.task,
              quietHours: quietHours,
            ),
            linkedEntityId: key,
          ),
        );
        linkedIds.add(key);
      }
    }

    // 2. Meeting Reminders (15 min before Google/Outlook/Local calendar events)
    for (final evt in events) {
      if (evt.isCompleted) continue;
      final key = 'evt_${evt.id}';
      if (linkedIds.contains(key)) continue;
      final rawTime = evt.startTime.subtract(const Duration(minutes: 15));
      if (rawTime.isAfter(base.subtract(const Duration(hours: 1))) &&
          rawTime.isBefore(base.add(const Duration(days: 3)))) {
        final isFocusBlock =
            evt.title.toLowerCase().contains('focus') ||
            evt.title.toLowerCase().contains('deep work');
        final type = isFocusBlock
            ? ReminderType.focusSessionStart
            : ReminderType.meeting;
        updated.add(
          ReminderItem(
            id: _uuid.v4(),
            title: isFocusBlock ? 'Focus Block: ${evt.title}' : 'Meeting: ${evt.title}',
            body: isFocusBlock
                ? 'Starts in 15 min · Protect your focus time'
                : 'Starts in 15 min · ${evt.source.label}${evt.location.isNotEmpty ? ' · ${evt.location}' : ''}',
            type: type,
            scheduledAt: smartScheduleTime(
              proposed: rawTime,
              type: type,
              quietHours: quietHours,
            ),
            linkedEntityId: key,
          ),
        );
        linkedIds.add(key);
      }
    }

    // 3. Habit Reminder (daily evening check-in for unfinished active habits)
    final unfinishedHabits =
        habits.where((h) => !h.isPaused && !h.isDoneOn(base)).toList();
    final habitKey = 'habit_daily_${base.year}_${base.month}_${base.day}';
    if (unfinishedHabits.isNotEmpty && !linkedIds.contains(habitKey)) {
      final eveningCheck = DateTime(base.year, base.month, base.day, 19, 30);
      updated.add(
        ReminderItem(
          id: _uuid.v4(),
          title: 'Habit Check-In',
          body:
              '${unfinishedHabits.length} habit${unfinishedHabits.length == 1 ? '' : 's'} left today: ${unfinishedHabits.take(2).map((h) => h.title).join(', ')}',
          type: ReminderType.habit,
          scheduledAt: smartScheduleTime(
            proposed: eveningCheck,
            type: ReminderType.habit,
            quietHours: quietHours,
          ),
          linkedEntityId: habitKey,
        ),
      );
      linkedIds.add(habitKey);
    }

    // 4. Morning Briefing Notification (respecting briefing time & days of operation)
    final cfg = briefingConfig;
    final activeAlarms = alarms.where((a) => a.enabled).toList();
    final briefKey = 'briefing_${base.year}_${base.month}_${base.day}';
    final shouldScheduleBriefing =
        (cfg != null && cfg.enabled && cfg.daysOfOperation.isNotEmpty &&
            (activeAlarms.isNotEmpty || todos.isNotEmpty || events.isNotEmpty)) ||
        activeAlarms.isNotEmpty;
    if (shouldScheduleBriefing && !linkedIds.contains(briefKey)) {
      final targetHour = cfg?.briefingHour ?? activeAlarms.first.hour;
      final targetMinute = cfg?.briefingMinute ?? activeAlarms.first.minute;
      var target = DateTime(
        base.year,
        base.month,
        base.day,
        targetHour,
        targetMinute,
      );
      if (target.isBefore(base)) {
        target = target.add(const Duration(days: 1));
      }
      final allowedDays = cfg?.daysOfOperation ?? const [1, 2, 3, 4, 5, 6, 7];
      for (var i = 0; i < 7; i++) {
        if (allowedDays.contains(target.weekday)) break;
        target = target.add(const Duration(days: 1));
      }
      final todayEvts = events
          .where((e) =>
              e.startTime.year == base.year &&
              e.startTime.month == base.month &&
              e.startTime.day == base.day)
          .toList();
      final body = weather != null
          ? MorningBriefingService.buildNotificationSummary(
              weather: weather,
              useFahrenheit: useFahrenheit,
              todayEvents: todayEvts,
              allTodos: todos,
              now: base,
            )
          : 'Live weather and today\'s to-do list';
      updated.add(
        ReminderItem(
          id: _uuid.v4(),
          title: 'Morning Briefing Ready',
          body: body,
          type: ReminderType.morningBriefing,
          scheduledAt: smartScheduleTime(
            proposed: target,
            type: ReminderType.morningBriefing,
            quietHours: quietHours,
          ),
          linkedEntityId: briefKey,
        ),
      );
      linkedIds.add(briefKey);
    }

    // 5. Daily Planning Reminder (when user has pending tasks or events)
    final planKey = 'daily_planning_${base.year}_${base.month}_${base.day}';
    if ((todos.isNotEmpty || events.isNotEmpty) && !linkedIds.contains(planKey)) {
      final planTime = DateTime(base.year, base.month, base.day, 20, 0);
      if (planTime.isAfter(base)) {
        updated.add(
          ReminderItem(
            id: _uuid.v4(),
            title: 'Daily Planning Check-In',
            body: 'Review tomorrow\'s schedule, overdue tasks, and set top 3 priorities.',
            type: ReminderType.dailyPlanning,
            scheduledAt: smartScheduleTime(
              proposed: planTime,
              type: ReminderType.dailyPlanning,
              quietHours: quietHours,
            ),
            linkedEntityId: planKey,
          ),
        );
      }
    }

    // 6. Optional Opt-In Nepali Festival Reminders (only for user-selected festivals)
    if (nepaliCalendarPrefs != null && enabledFestIds.isNotEmpty) {
      final leadDays =
          nepaliCalendarPrefs.festivalReminderDaysBefore.clamp(0, 7);
      for (final festId in enabledFestIds) {
        final fest = NepaliFestivalsDatabase.festivalById(festId);
        if (fest == null) continue;
        final key = 'np_fest_${fest.id}';
        if (linkedIds.contains(key)) continue;
        final remindDate = fest.adDate.subtract(Duration(days: leadDays));
        final remindAt = DateTime(
          remindDate.year,
          remindDate.month,
          remindDate.day,
          9,
          0,
        );
        if (remindAt.isAfter(base.subtract(const Duration(hours: 12)))) {
          final whenNote = leadDays == 0
              ? 'Today'
              : (leadDays == 1 ? 'Tomorrow' : 'In $leadDays days');
          updated.add(
            ReminderItem(
              id: _uuid.v4(),
              title: '${fest.name} (${fest.nepaliName})',
              body:
                  '$whenNote · ${fest.formattedBsDate(useNepaliNumerals: nepaliCalendarPrefs.useNepaliNumerals)} · ${fest.category.label}',
              type: ReminderType.task,
              scheduledAt: smartScheduleTime(
                proposed: remindAt,
                type: ReminderType.task,
                quietHours: quietHours,
              ),
              linkedEntityId: key,
            ),
          );
          linkedIds.add(key);
        }
      }
    }

    updated.sort((a, b) => a.scheduledAt.compareTo(b.scheduledAt));
    return updated;
  }

  static Future<void> notifyOsIfAllowed({
    required ReminderItem reminder,
    required QuietHoursConfig quietHours,
  }) async {
    if (reminder.type != ReminderType.morningBriefing &&
        quietHours.isQuietAt(DateTime.now())) {
      return;
    }
    await dispatchOsNotification(title: reminder.title, body: reminder.body);
  }
}
