import '../models/models.dart';

/// Composes Koshira's clean Morning Briefing — strictly covering ONLY:
/// 1. Today's live weather
/// 2. Today's to-do list / tasks
/// (Zero Focus/Research session suggestions or extra clutter).
class MorningBriefingService {
  static String buildBriefingText({
    required MorningBriefingConfig config,
    required WeatherData weather,
    required bool useFahrenheit,
    List<CalendarEvent> todayEvents = const [],
    required List<TodoItem> todayTodos,
    required List<TodoItem> allTodos,
    List<ReminderItem> highPriorityReminders = const [],
    List<HabitItem> activeHabits = const [],
    FocusSettings focusSettings = const FocusSettings(),
    DateTime? now,
  }) {
    final current = now ?? DateTime.now();
    final buf = StringBuffer();

    final greeting = current.hour < 12
        ? 'Good morning'
        : current.hour < 17
            ? 'Good afternoon'
            : 'Good evening';
    final namePart = config.greetingName.trim().isNotEmpty &&
            config.greetingName.trim().toLowerCase() != 'there'
        ? ', ${config.greetingName.trim()}'
        : '';
    buf.writeln('$greeting$namePart.');

    // 1. Live Weather
    if (config.includeWeather) {
      final temp = weather.displayTemp(useFahrenheit).round();
      final unit = useFahrenheit ? '°F' : '°C';
      buf.writeln();
      buf.writeln('Weather:');
      buf.writeln('$temp$unit and ${weather.condition.toLowerCase()}.');
      if (config.includeWeatherTip) {
        buf.writeln(weather.weatherAwareTip);
      }
    }

    // 2. Today's Tasks ONLY (no focus suggestions, no extra prompts)
    if (config.includeTodos) {
      final pendingToday = todayTodos.where((t) => !t.isCompleted).toList();
      buf.writeln();
      buf.writeln('Today\'s Tasks:');
      if (pendingToday.isEmpty) {
        buf.writeln('- No tasks scheduled for today yet.');
      } else {
        for (final t in pendingToday.take(6)) {
          buf.writeln('- ${t.title}');
        }
      }
    }

    final startOfToday = DateTime(current.year, current.month, current.day);
    final pendingCount = allTodos.where((t) => !t.isCompleted).length;
    final overdueCount = allTodos
        .where(
          (t) =>
              !t.isCompleted &&
              t.dueDate != null &&
              t.dueDate!.isBefore(startOfToday),
        )
        .length;

    buf.writeln();
    final pendingWord = pendingCount == 1 ? 'task' : 'tasks';
    final overdueWord = overdueCount == 1 ? 'task' : 'tasks';
    if (overdueCount > 0) {
      buf.write(
        'You have $pendingCount pending $pendingWord and $overdueCount overdue $overdueWord.',
      );
    } else {
      buf.write('You have $pendingCount pending $pendingWord and 0 overdue tasks.');
    }

    return buf.toString().trim();
  }

  /// Short one-line notification body for OS notification banners (Weather + Tasks only).
  static String buildNotificationSummary({
    required WeatherData weather,
    required bool useFahrenheit,
    List<CalendarEvent> todayEvents = const [],
    required List<TodoItem> allTodos,
    DateTime? now,
  }) {
    final current = now ?? DateTime.now();
    final startOfToday = DateTime(current.year, current.month, current.day);
    final temp = weather.displayTemp(useFahrenheit).round();
    final unit = useFahrenheit ? '°F' : '°C';
    final pendingCount = allTodos.where((t) => !t.isCompleted).length;
    final overdueCount = allTodos
        .where(
          (t) =>
              !t.isCompleted &&
              t.dueDate != null &&
              t.dueDate!.isBefore(startOfToday),
        )
        .length;
    return '$temp$unit ${weather.condition} · '
        '$pendingCount pending${overdueCount > 0 ? ', $overdueCount overdue' : ''}';
  }

  /// Morning Briefing Quiet-Hour & Silent/DND Guard: automatically skips spoken
  /// readout when device is on Silent/DND or outside the configured morning/quiet
  /// window, showing the clean text card instead.
  static ({bool suppress, String reason}) shouldSuppressBriefingAudio({
    required DateTime now,
    required MorningBriefingConfig config,
    required QuietHoursConfig quietHours,
    required bool deviceSilentOrDnd,
    bool userExplicitlyPressedPlay = false,
  }) {
    if (userExplicitlyPressedPlay) {
      return (suppress: false, reason: '');
    }
    if (deviceSilentOrDnd) {
      return (
        suppress: true,
        reason: 'Audio skipped — device is in Silent or Do Not Disturb mode.',
      );
    }
    if (quietHours.isQuietAt(now) && !quietHours.allowMorningBriefing) {
      return (
        suppress: true,
        reason: 'Audio skipped — Quiet Hours are active.',
      );
    }
    final nowMins = now.hour * 60 + now.minute;
    final startWindow =
        ((config.wakeUpHour * 60 + config.wakeUpMinute) - 30).clamp(0, 1439);
    final endWindow =
        ((config.briefingHour * 60 + config.briefingMinute) + 240).clamp(0, 1439);
    if (nowMins < startWindow || nowMins > endWindow) {
      return (
        suppress: true,
        reason:
            'Audio skipped — outside your configured morning briefing window (${config.formattedWakeUpTime}–${config.formattedBriefingTime}).',
      );
    }
    return (suppress: false, reason: '');
  }
}
