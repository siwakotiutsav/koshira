import 'dart:convert';
import 'recurrence.dart';
export 'local_sync_models.dart';
export 'recurrence.dart';
export 'vnext_models.dart';

enum TaskPriority { low, medium, high, urgent }

enum TaskSource { local, outlook, google }

enum RecurrenceRule { none, daily, weekdays, weekly, monthly }

enum WakeChallengeType { none, mathPuzzle, tapSequence }

extension TaskPriorityX on TaskPriority {
  String get label {
    switch (this) {
      case TaskPriority.low:
        return 'Low';
      case TaskPriority.medium:
        return 'Medium';
      case TaskPriority.high:
        return 'High';
      case TaskPriority.urgent:
        return 'Urgent';
    }
  }
}

extension TaskSourceX on TaskSource {
  String get label {
    switch (this) {
      case TaskSource.local:
        return 'Koshira';
      case TaskSource.outlook:
        return 'Outlook';
      case TaskSource.google:
        return 'Google';
    }
  }
}

extension RecurrenceRuleX on RecurrenceRule {
  String get label {
    switch (this) {
      case RecurrenceRule.none:
        return 'Does not repeat';
      case RecurrenceRule.daily:
        return 'Daily';
      case RecurrenceRule.weekdays:
        return 'Weekdays';
      case RecurrenceRule.weekly:
        return 'Weekly';
      case RecurrenceRule.monthly:
        return 'Monthly';
    }
  }
}

extension WakeChallengeTypeX on WakeChallengeType {
  String get label {
    switch (this) {
      case WakeChallengeType.none:
        return 'Direct Dismiss';
      case WakeChallengeType.mathPuzzle:
        return 'Math Challenge';
      case WakeChallengeType.tapSequence:
        return 'Purple Sequence Tap';
    }
  }
}

class SubTask {
  final String id;
  final String title;
  final bool isCompleted;

  const SubTask({
    required this.id,
    required this.title,
    this.isCompleted = false,
  });

  SubTask copyWith({String? id, String? title, bool? isCompleted}) {
    return SubTask(
      id: id ?? this.id,
      title: title ?? this.title,
      isCompleted: isCompleted ?? this.isCompleted,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'isCompleted': isCompleted,
      };

  factory SubTask.fromJson(Map<String, dynamic> json) => SubTask(
        id: json['id'] as String,
        title: json['title'] as String,
        isCompleted: json['isCompleted'] as bool? ?? false,
      );
}

/// Stable link metadata tying a calendar-derived [TodoItem] back to its
/// source calendar event (Google Calendar, Outlook, Phone Calendar, or `.ics`)
/// so repeated syncs never create duplicates and local completion stays
/// preserved without modifying or deleting the external event.
class CalendarTaskLink {
  final String provider; // 'google', 'outlook', 'phone', 'ics', 'local'
  final String accountId;
  final String calendarId;
  final String calendarName;
  final String originalEventId;
  final String recurrenceInstanceId;
  final DateTime eventStartTime;
  final DateTime eventEndTime;
  final bool isAllDay;
  final String location;
  final bool isReadOnly;
  final bool hasExternalReminder;
  final DateTime lastSyncedAt;

  const CalendarTaskLink({
    required this.provider,
    this.accountId = '',
    this.calendarId = '',
    this.calendarName = '',
    required this.originalEventId,
    required this.recurrenceInstanceId,
    required this.eventStartTime,
    required this.eventEndTime,
    this.isAllDay = false,
    this.location = '',
    this.isReadOnly = true,
    this.hasExternalReminder = true,
    required this.lastSyncedAt,
  });

  String get providerDisplayName => switch (provider) {
        'google' => 'Google Calendar',
        'outlook' => 'Outlook',
        'phone' => 'Phone Calendar',
        'ics' => 'Calendar Feed',
        _ => 'Koshira Calendar',
      };

  CalendarTaskLink copyWith({
    String? provider,
    String? accountId,
    String? calendarId,
    String? calendarName,
    String? originalEventId,
    String? recurrenceInstanceId,
    DateTime? eventStartTime,
    DateTime? eventEndTime,
    bool? isAllDay,
    String? location,
    bool? isReadOnly,
    bool? hasExternalReminder,
    DateTime? lastSyncedAt,
  }) =>
      CalendarTaskLink(
        provider: provider ?? this.provider,
        accountId: accountId ?? this.accountId,
        calendarId: calendarId ?? this.calendarId,
        calendarName: calendarName ?? this.calendarName,
        originalEventId: originalEventId ?? this.originalEventId,
        recurrenceInstanceId:
            recurrenceInstanceId ?? this.recurrenceInstanceId,
        eventStartTime: eventStartTime ?? this.eventStartTime,
        eventEndTime: eventEndTime ?? this.eventEndTime,
        isAllDay: isAllDay ?? this.isAllDay,
        location: location ?? this.location,
        isReadOnly: isReadOnly ?? this.isReadOnly,
        hasExternalReminder: hasExternalReminder ?? this.hasExternalReminder,
        lastSyncedAt: lastSyncedAt ?? this.lastSyncedAt,
      );

  Map<String, dynamic> toJson() => {
        'provider': provider,
        'accountId': accountId,
        'calendarId': calendarId,
        'calendarName': calendarName,
        'originalEventId': originalEventId,
        'recurrenceInstanceId': recurrenceInstanceId,
        'eventStartTime': eventStartTime.toIso8601String(),
        'eventEndTime': eventEndTime.toIso8601String(),
        'isAllDay': isAllDay,
        'location': location,
        'isReadOnly': isReadOnly,
        'hasExternalReminder': hasExternalReminder,
        'lastSyncedAt': lastSyncedAt.toIso8601String(),
      };

  factory CalendarTaskLink.fromJson(Map<String, dynamic> json) =>
      CalendarTaskLink(
        provider: json['provider'] as String? ?? 'local',
        accountId: json['accountId'] as String? ?? '',
        calendarId: json['calendarId'] as String? ?? '',
        calendarName: json['calendarName'] as String? ?? '',
        originalEventId: json['originalEventId'] as String? ?? '',
        recurrenceInstanceId: json['recurrenceInstanceId'] as String? ?? '',
        eventStartTime: DateTime.parse(json['eventStartTime'] as String),
        eventEndTime: DateTime.parse(json['eventEndTime'] as String),
        isAllDay: json['isAllDay'] as bool? ?? false,
        location: json['location'] as String? ?? '',
        isReadOnly: json['isReadOnly'] as bool? ?? true,
        hasExternalReminder: json['hasExternalReminder'] as bool? ?? true,
        lastSyncedAt: json['lastSyncedAt'] != null
            ? DateTime.parse(json['lastSyncedAt'] as String)
            : DateTime.now(),
      );
}

class TodoItem {
  final String id;
  final String title;
  final String notes;
  final String listId;
  final bool isCompleted;
  final bool isImportant;
  final bool inMyDay;
  final DateTime? dueDate;
  final DateTime? reminderAt;
  final TaskPriority priority;
  final RecurrenceRule recurrence;
  final RecurrenceConfig recurrenceConfig;
  final List<SubTask> subTasks;
  final TaskSource source;
  final String? externalId;
  final CalendarTaskLink? calendarLink;
  final int estimatedMinutes;
  final DateTime createdAt;
  final DateTime? completedAt;

  const TodoItem({
    required this.id,
    required this.title,
    this.notes = '',
    this.listId = 'personal',
    this.isCompleted = false,
    this.isImportant = false,
    this.inMyDay = true,
    this.dueDate,
    this.reminderAt,
    this.priority = TaskPriority.medium,
    this.recurrence = RecurrenceRule.none,
    this.recurrenceConfig = const RecurrenceConfig(),
    this.subTasks = const [],
    this.source = TaskSource.local,
    this.externalId,
    this.calendarLink,
    this.estimatedMinutes = 25,
    required this.createdAt,
    this.completedAt,
  });

  bool get isCalendarDerived => calendarLink != null;

  String get calendarProviderLabel =>
      calendarLink?.providerDisplayName ?? source.label;

  int get completedSubTaskCount =>
      subTasks.where((s) => s.isCompleted).length;

  double get progress => subTasks.isEmpty
      ? (isCompleted ? 1.0 : 0.0)
      : completedSubTaskCount / subTasks.length;

  bool get isRecurring =>
      recurrenceConfig.isRecurring || recurrence != RecurrenceRule.none;

  String get recurrenceSummary => recurrenceConfig.isRecurring
      ? recurrenceConfig.humanSummary
      : recurrence.label;

  TodoItem copyWith({
    String? id,
    String? title,
    String? notes,
    String? listId,
    bool? isCompleted,
    bool? isImportant,
    bool? inMyDay,
    DateTime? dueDate,
    bool clearDueDate = false,
    DateTime? reminderAt,
    bool clearReminderAt = false,
    TaskPriority? priority,
    RecurrenceRule? recurrence,
    RecurrenceConfig? recurrenceConfig,
    List<SubTask>? subTasks,
    TaskSource? source,
    String? externalId,
    CalendarTaskLink? calendarLink,
    int? estimatedMinutes,
    DateTime? createdAt,
    DateTime? completedAt,
    bool clearCompletedAt = false,
  }) {
    return TodoItem(
      id: id ?? this.id,
      title: title ?? this.title,
      notes: notes ?? this.notes,
      listId: listId ?? this.listId,
      isCompleted: isCompleted ?? this.isCompleted,
      isImportant: isImportant ?? this.isImportant,
      inMyDay: inMyDay ?? this.inMyDay,
      dueDate: clearDueDate ? null : (dueDate ?? this.dueDate),
      reminderAt: clearReminderAt ? null : (reminderAt ?? this.reminderAt),
      priority: priority ?? this.priority,
      recurrence: recurrence ?? this.recurrence,
      recurrenceConfig: recurrenceConfig ?? this.recurrenceConfig,
      subTasks: subTasks ?? this.subTasks,
      source: source ?? this.source,
      externalId: externalId ?? this.externalId,
      calendarLink: calendarLink ?? this.calendarLink,
      estimatedMinutes: estimatedMinutes ?? this.estimatedMinutes,
      createdAt: createdAt ?? this.createdAt,
      completedAt:
          clearCompletedAt ? null : (completedAt ?? this.completedAt),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'notes': notes,
        'listId': listId,
        'isCompleted': isCompleted,
        'isImportant': isImportant,
        'inMyDay': inMyDay,
        'dueDate': dueDate?.toIso8601String(),
        'reminderAt': reminderAt?.toIso8601String(),
        'priority': priority.name,
        'recurrence': recurrence.name,
        'recurrenceConfig': recurrenceConfig.toJson(),
        'subTasks': subTasks.map((s) => s.toJson()).toList(),
        'source': source.name,
        'externalId': externalId,
        'calendarLink': calendarLink?.toJson(),
        'estimatedMinutes': estimatedMinutes,
        'createdAt': createdAt.toIso8601String(),
        'completedAt': completedAt?.toIso8601String(),
      };

  factory TodoItem.fromJson(Map<String, dynamic> json) {
    final legacyRule = RecurrenceRule.values.firstWhere(
      (e) => e.name == json['recurrence'],
      orElse: () => RecurrenceRule.none,
    );
    final parsedConfig = json['recurrenceConfig'] != null
        ? RecurrenceConfig.fromJson(
            json['recurrenceConfig'] as Map<String, dynamic>,
          )
        : switch (legacyRule) {
            RecurrenceRule.none => const RecurrenceConfig(),
            RecurrenceRule.daily => const RecurrenceConfig(
                frequency: RecurrenceFrequency.daily,
              ),
            RecurrenceRule.weekdays => const RecurrenceConfig(
                frequency: RecurrenceFrequency.weekdays,
              ),
            RecurrenceRule.weekly => const RecurrenceConfig(
                frequency: RecurrenceFrequency.weekly,
              ),
            RecurrenceRule.monthly => const RecurrenceConfig(
                frequency: RecurrenceFrequency.monthly,
              ),
          };
    return TodoItem(
      id: json['id'] as String,
      title: json['title'] as String,
      notes: json['notes'] as String? ?? '',
      listId: json['listId'] as String? ?? 'personal',
      isCompleted: json['isCompleted'] as bool? ?? false,
      isImportant: json['isImportant'] as bool? ?? false,
      inMyDay: json['inMyDay'] as bool? ?? true,
      dueDate: json['dueDate'] != null
          ? DateTime.tryParse(json['dueDate'] as String)
          : null,
      reminderAt: json['reminderAt'] != null
          ? DateTime.tryParse(json['reminderAt'] as String)
          : null,
      priority: TaskPriority.values.firstWhere(
        (e) => e.name == json['priority'],
        orElse: () => TaskPriority.medium,
      ),
      recurrence: legacyRule,
      recurrenceConfig: parsedConfig,
      subTasks: (json['subTasks'] as List<dynamic>? ?? [])
          .map((e) => SubTask.fromJson(e as Map<String, dynamic>))
          .toList(),
      source: TaskSource.values.firstWhere(
        (e) => e.name == json['source'],
        orElse: () => TaskSource.local,
      ),
      externalId: json['externalId'] as String?,
      calendarLink: json['calendarLink'] is Map<String, dynamic>
          ? CalendarTaskLink.fromJson(
              json['calendarLink'] as Map<String, dynamic>,
            )
          : null,
      estimatedMinutes: json['estimatedMinutes'] as int? ?? 25,
      createdAt: json['createdAt'] != null
          ? DateTime.parse(json['createdAt'] as String)
          : DateTime.now(),
      completedAt: json['completedAt'] != null
          ? DateTime.tryParse(json['completedAt'] as String)
          : null,
    );
  }
}

class TodoListModel {
  final String id;
  final String name;
  final String iconName;
  final int colorValue;
  final bool isBuiltIn;

  const TodoListModel({
    required this.id,
    required this.name,
    required this.iconName,
    required this.colorValue,
    this.isBuiltIn = false,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'iconName': iconName,
        'colorValue': colorValue,
        'isBuiltIn': isBuiltIn,
      };

  factory TodoListModel.fromJson(Map<String, dynamic> json) => TodoListModel(
        id: json['id'] as String,
        name: json['name'] as String,
        iconName: json['iconName'] as String? ?? 'list',
        colorValue: json['colorValue'] as int? ?? 0xFF7C3AED,
        isBuiltIn: json['isBuiltIn'] as bool? ?? false,
      );
}

class CalendarEvent {
  final String id;
  final String title;
  final String description;
  final String location;
  final DateTime startTime;
  final DateTime endTime;
  final bool isAllDay;
  final TaskSource source;
  final bool isCompleted;
  final bool isReadOnly;
  final bool isDeviceCalendar;
  final String calendarName;
  final String? feedUrl;

  const CalendarEvent({
    required this.id,
    required this.title,
    this.description = '',
    this.location = '',
    required this.startTime,
    required this.endTime,
    this.isAllDay = false,
    required this.source,
    this.isCompleted = false,
    this.isReadOnly = false,
    this.isDeviceCalendar = false,
    this.calendarName = '',
    this.feedUrl,
  });

  bool get isKoshiraOwned =>
      source == TaskSource.local && !isReadOnly && !isDeviceCalendar;

  CalendarEvent copyWith({
    String? id,
    String? title,
    String? description,
    String? location,
    DateTime? startTime,
    DateTime? endTime,
    bool? isAllDay,
    TaskSource? source,
    bool? isCompleted,
    bool? isReadOnly,
    bool? isDeviceCalendar,
    String? calendarName,
    String? feedUrl,
  }) {
    return CalendarEvent(
      id: id ?? this.id,
      title: title ?? this.title,
      description: description ?? this.description,
      location: location ?? this.location,
      startTime: startTime ?? this.startTime,
      endTime: endTime ?? this.endTime,
      isAllDay: isAllDay ?? this.isAllDay,
      source: source ?? this.source,
      isCompleted: isCompleted ?? this.isCompleted,
      isReadOnly: isReadOnly ?? this.isReadOnly,
      isDeviceCalendar: isDeviceCalendar ?? this.isDeviceCalendar,
      calendarName: calendarName ?? this.calendarName,
      feedUrl: feedUrl ?? this.feedUrl,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'description': description,
        'location': location,
        'startTime': startTime.toIso8601String(),
        'endTime': endTime.toIso8601String(),
        'isAllDay': isAllDay,
        'source': source.name,
        'isCompleted': isCompleted,
        'isReadOnly': isReadOnly,
        'isDeviceCalendar': isDeviceCalendar,
        'calendarName': calendarName,
        'feedUrl': feedUrl,
      };

  factory CalendarEvent.fromJson(Map<String, dynamic> json) => CalendarEvent(
        id: json['id'] as String,
        title: json['title'] as String,
        description: json['description'] as String? ?? '',
        location: json['location'] as String? ?? '',
        startTime: DateTime.parse(json['startTime'] as String),
        endTime: DateTime.parse(json['endTime'] as String),
        isAllDay: json['isAllDay'] as bool? ?? false,
        source: TaskSource.values.firstWhere(
          (e) => e.name == json['source'],
          orElse: () => TaskSource.local,
        ),
        isCompleted: json['isCompleted'] as bool? ?? false,
        isReadOnly: json['isReadOnly'] as bool? ?? false,
        isDeviceCalendar: json['isDeviceCalendar'] as bool? ?? false,
        calendarName: json['calendarName'] as String? ?? '',
        feedUrl: json['feedUrl'] as String?,
      );
}

class HourlyWeather {
  final int hour;
  final double tempC;
  final int precipProbability;
  final int weatherCode;

  const HourlyWeather({
    required this.hour,
    required this.tempC,
    required this.precipProbability,
    required this.weatherCode,
  });

  Map<String, dynamic> toJson() => {
        'hour': hour,
        'tempC': tempC,
        'precipProbability': precipProbability,
        'weatherCode': weatherCode,
      };

  factory HourlyWeather.fromJson(Map<String, dynamic> json) => HourlyWeather(
        hour: json['hour'] as int,
        tempC: (json['tempC'] as num).toDouble(),
        precipProbability: json['precipProbability'] as int? ?? 0,
        weatherCode: json['weatherCode'] as int? ?? 0,
      );
}

class WeatherData {
  final String city;
  final double latitude;
  final double longitude;
  final double temperatureC;
  final double feelsLikeC;
  final double highC;
  final double lowC;
  final String condition;
  final int weatherCode;
  final int humidity;
  final double windKmh;
  final int precipProbability;
  final double uvIndex;
  final List<HourlyWeather> hourly;
  final DateTime fetchedAt;
  final bool isLive;

  const WeatherData({
    required this.city,
    required this.latitude,
    required this.longitude,
    required this.temperatureC,
    required this.feelsLikeC,
    required this.highC,
    required this.lowC,
    required this.condition,
    required this.weatherCode,
    required this.humidity,
    required this.windKmh,
    required this.precipProbability,
    required this.uvIndex,
    this.hourly = const [],
    required this.fetchedAt,
    this.isLive = false,
  });

  String get weatherAwareTip {
    if (precipProbability >= 45 || (weatherCode >= 51 && weatherCode <= 99)) {
      return 'Rain is likely today ($precipProbability% chance) — pack an umbrella and waterproof layer.';
    }
    if (temperatureC <= 8) {
      return 'Chilly day ahead — wear a warm coat and scarf before heading out.';
    }
    if (temperatureC >= 29 || uvIndex >= 7) {
      return 'Warm and bright today — stay hydrated and grab sunglasses or sunscreen.';
    }
    if (windKmh >= 28) {
      return 'Breezy conditions at ${windKmh.round()} km/h — a light windbreaker will help.';
    }
    return 'Comfortable weather ahead — great day for a quick walk between tasks.';
  }

  double displayTemp(bool useFahrenheit) =>
      useFahrenheit ? (temperatureC * 9 / 5) + 32 : temperatureC;

  double displayHigh(bool useFahrenheit) =>
      useFahrenheit ? (highC * 9 / 5) + 32 : highC;

  double displayLow(bool useFahrenheit) =>
      useFahrenheit ? (lowC * 9 / 5) + 32 : lowC;

  Map<String, dynamic> toJson() => {
        'city': city,
        'latitude': latitude,
        'longitude': longitude,
        'temperatureC': temperatureC,
        'feelsLikeC': feelsLikeC,
        'highC': highC,
        'lowC': lowC,
        'condition': condition,
        'weatherCode': weatherCode,
        'humidity': humidity,
        'windKmh': windKmh,
        'precipProbability': precipProbability,
        'uvIndex': uvIndex,
        'hourly': hourly.map((h) => h.toJson()).toList(),
        'fetchedAt': fetchedAt.toIso8601String(),
        'isLive': isLive,
      };

  factory WeatherData.fromJson(Map<String, dynamic> json) => WeatherData(
        city: json['city'] as String,
        latitude: (json['latitude'] as num).toDouble(),
        longitude: (json['longitude'] as num).toDouble(),
        temperatureC: (json['temperatureC'] as num).toDouble(),
        feelsLikeC: (json['feelsLikeC'] as num).toDouble(),
        highC: (json['highC'] as num).toDouble(),
        lowC: (json['lowC'] as num).toDouble(),
        condition: json['condition'] as String,
        weatherCode: json['weatherCode'] as int? ?? 0,
        humidity: json['humidity'] as int? ?? 50,
        windKmh: (json['windKmh'] as num?)?.toDouble() ?? 10,
        precipProbability: json['precipProbability'] as int? ?? 10,
        uvIndex: (json['uvIndex'] as num?)?.toDouble() ?? 3,
        hourly: (json['hourly'] as List<dynamic>? ?? [])
            .map((e) => HourlyWeather.fromJson(e as Map<String, dynamic>))
            .toList(),
        fetchedAt: DateTime.parse(json['fetchedAt'] as String),
        isLive: json['isLive'] as bool? ?? false,
      );
}

class AlarmModel {
  final String id;
  final String label;
  final int hour;
  final int minute;
  final bool enabled;
  final List<int> weekdays; // 1=Mon ... 7=Sun
  final bool showMorningBriefing;
  final bool gradualFadeIn;
  final WakeChallengeType challengeType;

  const AlarmModel({
    required this.id,
    required this.label,
    required this.hour,
    required this.minute,
    this.enabled = true,
    this.weekdays = const [1, 2, 3, 4, 5],
    this.showMorningBriefing = true,
    this.gradualFadeIn = true,
    this.challengeType = WakeChallengeType.mathPuzzle,
  });

  String get formattedTime {
    final h12 = hour % 12 == 0 ? 12 : hour % 12;
    final m = minute.toString().padLeft(2, '0');
    final period = hour >= 12 ? 'PM' : 'AM';
    return '$h12:$m $period';
  }

  AlarmModel copyWith({
    String? id,
    String? label,
    int? hour,
    int? minute,
    bool? enabled,
    List<int>? weekdays,
    bool? showMorningBriefing,
    bool? gradualFadeIn,
    WakeChallengeType? challengeType,
  }) {
    return AlarmModel(
      id: id ?? this.id,
      label: label ?? this.label,
      hour: hour ?? this.hour,
      minute: minute ?? this.minute,
      enabled: enabled ?? this.enabled,
      weekdays: weekdays ?? this.weekdays,
      showMorningBriefing: showMorningBriefing ?? this.showMorningBriefing,
      gradualFadeIn: gradualFadeIn ?? this.gradualFadeIn,
      challengeType: challengeType ?? this.challengeType,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'label': label,
        'hour': hour,
        'minute': minute,
        'enabled': enabled,
        'weekdays': weekdays,
        'showMorningBriefing': showMorningBriefing,
        'gradualFadeIn': gradualFadeIn,
        'challengeType': challengeType.name,
      };

  factory AlarmModel.fromJson(Map<String, dynamic> json) => AlarmModel(
        id: json['id'] as String,
        label: json['label'] as String,
        hour: json['hour'] as int,
        minute: json['minute'] as int,
        enabled: json['enabled'] as bool? ?? true,
        weekdays: (json['weekdays'] as List<dynamic>? ?? [1, 2, 3, 4, 5])
            .cast<int>(),
        showMorningBriefing: json['showMorningBriefing'] as bool? ??
            json['speakMorningBriefing'] as bool? ??
            true,
        gradualFadeIn: json['gradualFadeIn'] as bool? ?? true,
        challengeType: WakeChallengeType.values.firstWhere(
          (e) => e.name == json['challengeType'],
          orElse: () => WakeChallengeType.mathPuzzle,
        ),
      );
}

class MorningBriefingConfig {
  final bool enabled;
  final String greetingName;
  final int wakeUpHour;
  final int wakeUpMinute;
  final int briefingHour;
  final int briefingMinute;
  final List<int> daysOfOperation; // 1=Mon ... 7=Sun
  final bool includeWeather;
  final bool includeWeatherTip;
  final bool includeCalendar;
  final bool includeTodos;
  final bool includePriorityReminders;
  final bool includeHabitReminders;
  final bool includeFocusSuggestions;

  const MorningBriefingConfig({
    this.enabled = true,
    this.greetingName = 'there',
    this.wakeUpHour = 7,
    this.wakeUpMinute = 0,
    this.briefingHour = 7,
    this.briefingMinute = 15,
    this.daysOfOperation = const [1, 2, 3, 4, 5],
    this.includeWeather = true,
    this.includeWeatherTip = true,
    this.includeCalendar = false,
    this.includeTodos = true,
    this.includePriorityReminders = false,
    this.includeHabitReminders = false,
    this.includeFocusSuggestions = false,
  });

  static String _fmt(int h, int m) {
    final h12 = h % 12 == 0 ? 12 : h % 12;
    final mm = m.toString().padLeft(2, '0');
    final period = h >= 12 ? 'PM' : 'AM';
    return '$h12:$mm $period';
  }

  String get formattedWakeUpTime => _fmt(wakeUpHour, wakeUpMinute);
  String get formattedBriefingTime => _fmt(briefingHour, briefingMinute);

  String get daysSummary {
    final sorted = [...daysOfOperation]..sort();
    if (sorted.length == 7) return 'Every day';
    if (sorted.length == 5 &&
        sorted.first == 1 &&
        sorted.last == 5) {
      return 'Weekdays (Mon–Fri)';
    }
    if (sorted.length == 2 && sorted.contains(6) && sorted.contains(7)) {
      return 'Weekends (Sat–Sun)';
    }
    const labels = ['', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    return sorted.where((d) => d >= 1 && d <= 7).map((d) => labels[d]).join(', ');
  }

  MorningBriefingConfig copyWith({
    bool? enabled,
    String? greetingName,
    int? wakeUpHour,
    int? wakeUpMinute,
    int? briefingHour,
    int? briefingMinute,
    List<int>? daysOfOperation,
    bool? includeWeather,
    bool? includeWeatherTip,
    bool? includeCalendar,
    bool? includeTodos,
    bool? includePriorityReminders,
    bool? includeHabitReminders,
    bool? includeFocusSuggestions,
  }) {
    return MorningBriefingConfig(
      enabled: enabled ?? this.enabled,
      greetingName: greetingName ?? this.greetingName,
      wakeUpHour: wakeUpHour ?? this.wakeUpHour,
      wakeUpMinute: wakeUpMinute ?? this.wakeUpMinute,
      briefingHour: briefingHour ?? this.briefingHour,
      briefingMinute: briefingMinute ?? this.briefingMinute,
      daysOfOperation: daysOfOperation ?? this.daysOfOperation,
      includeWeather: includeWeather ?? this.includeWeather,
      includeWeatherTip: includeWeatherTip ?? this.includeWeatherTip,
      includeCalendar: includeCalendar ?? this.includeCalendar,
      includeTodos: includeTodos ?? this.includeTodos,
      includePriorityReminders:
          includePriorityReminders ?? this.includePriorityReminders,
      includeHabitReminders:
          includeHabitReminders ?? this.includeHabitReminders,
      includeFocusSuggestions:
          includeFocusSuggestions ?? this.includeFocusSuggestions,
    );
  }

  Map<String, dynamic> toJson() => {
        'enabled': enabled,
        'greetingName': greetingName,
        'wakeUpHour': wakeUpHour,
        'wakeUpMinute': wakeUpMinute,
        'briefingHour': briefingHour,
        'briefingMinute': briefingMinute,
        'daysOfOperation': daysOfOperation,
        'includeWeather': includeWeather,
        'includeWeatherTip': includeWeatherTip,
        'includeCalendar': includeCalendar,
        'includeTodos': includeTodos,
        'includePriorityReminders': includePriorityReminders,
        'includeHabitReminders': includeHabitReminders,
        'includeFocusSuggestions': includeFocusSuggestions,
      };

  factory MorningBriefingConfig.fromJson(Map<String, dynamic> json) =>
      MorningBriefingConfig(
        enabled: json['enabled'] as bool? ?? true,
        greetingName: json['greetingName'] as String? ?? 'there',
        wakeUpHour: json['wakeUpHour'] as int? ?? 7,
        wakeUpMinute: json['wakeUpMinute'] as int? ?? 0,
        briefingHour: json['briefingHour'] as int? ?? 7,
        briefingMinute: json['briefingMinute'] as int? ?? 15,
        daysOfOperation:
            (json['daysOfOperation'] as List<dynamic>? ?? [1, 2, 3, 4, 5])
                .cast<int>(),
        includeWeather: json['includeWeather'] as bool? ?? true,
        includeWeatherTip: json['includeWeatherTip'] as bool? ?? true,
        includeCalendar: json['includeCalendar'] as bool? ?? true,
        includeTodos: json['includeTodos'] as bool? ?? true,
        includePriorityReminders:
            json['includePriorityReminders'] as bool? ?? true,
        includeHabitReminders: json['includeHabitReminders'] as bool? ?? true,
        includeFocusSuggestions:
            json['includeFocusSuggestions'] as bool? ?? true,
      );
}

class HabitItem {
  final String id;
  final String title;
  final String iconName;
  final List<String> completedDates; // yyyy-MM-dd
  final bool isPaused;

  const HabitItem({
    required this.id,
    required this.title,
    required this.iconName,
    this.completedDates = const [],
    this.isPaused = false,
  });

  HabitItem copyWith({
    String? id,
    String? title,
    String? iconName,
    List<String>? completedDates,
    bool? isPaused,
  }) =>
      HabitItem(
        id: id ?? this.id,
        title: title ?? this.title,
        iconName: iconName ?? this.iconName,
        completedDates: completedDates ?? this.completedDates,
        isPaused: isPaused ?? this.isPaused,
      );

  bool isDoneOn(DateTime date) => completedDates.contains(_isoDay(date));

  int currentStreak(DateTime now) {
    int streak = 0;
    var cursor = DateTime(now.year, now.month, now.day);
    if (!isDoneOn(cursor)) {
      cursor = cursor.subtract(const Duration(days: 1));
    }
    while (isDoneOn(cursor)) {
      streak++;
      cursor = cursor.subtract(const Duration(days: 1));
    }
    return streak;
  }

  HabitItem toggleDate(DateTime date) {
    final key = _isoDay(date);
    final updated = List<String>.from(completedDates);
    if (updated.contains(key)) {
      updated.remove(key);
    } else {
      updated.add(key);
    }
    return HabitItem(
      id: id,
      title: title,
      iconName: iconName,
      completedDates: updated,
      isPaused: isPaused,
    );
  }

  static String _isoDay(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'iconName': iconName,
        'completedDates': completedDates,
        'isPaused': isPaused,
      };

  factory HabitItem.fromJson(Map<String, dynamic> json) => HabitItem(
        id: json['id'] as String,
        title: json['title'] as String,
        iconName: json['iconName'] as String? ?? 'bolt',
        completedDates: (json['completedDates'] as List<dynamic>? ?? [])
            .cast<String>(),
        isPaused: json['isPaused'] as bool? ?? false,
      );
}

class WizardTemplate {
  final String id;
  final String name;
  final String subtitle;
  final String iconName;
  final String defaultListId;
  final TaskPriority defaultPriority;
  final RecurrenceRule defaultRecurrence;
  final List<String> suggestedSteps;

  const WizardTemplate({
    required this.id,
    required this.name,
    required this.subtitle,
    required this.iconName,
    required this.defaultListId,
    required this.defaultPriority,
    this.defaultRecurrence = RecurrenceRule.none,
    required this.suggestedSteps,
  });
}

class UserProfile {
  final String id;
  final String displayName;
  final String email;
  final String photoUrl;
  final String provider; // 'google' | 'guest'
  final String accessToken;
  final String refreshToken;
  final DateTime? tokenExpiresAt;
  final DateTime? lastCloudSyncAt;

  const UserProfile({
    this.id = '',
    this.displayName = '',
    this.email = '',
    this.photoUrl = '',
    this.provider = 'guest',
    this.accessToken = '',
    this.refreshToken = '',
    this.tokenExpiresAt,
    this.lastCloudSyncAt,
  });

  bool get isSignedIn =>
      provider == 'google' && email.isNotEmpty && accessToken.isNotEmpty;

  String get firstName {
    final trimmed = displayName.trim();
    if (trimmed.isEmpty) return '';
    return trimmed.split(RegExp(r'\s+')).first;
  }

  String get initials {
    final parts = displayName.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.first.isEmpty) {
      return email.isNotEmpty ? email[0].toUpperCase() : 'A';
    }
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  bool get isTokenExpired {
    if (tokenExpiresAt == null) return false;
    return DateTime.now()
        .isAfter(tokenExpiresAt!.subtract(const Duration(minutes: 2)));
  }

  UserProfile copyWith({
    String? id,
    String? displayName,
    String? email,
    String? photoUrl,
    String? provider,
    String? accessToken,
    String? refreshToken,
    DateTime? tokenExpiresAt,
    DateTime? lastCloudSyncAt,
  }) {
    return UserProfile(
      id: id ?? this.id,
      displayName: displayName ?? this.displayName,
      email: email ?? this.email,
      photoUrl: photoUrl ?? this.photoUrl,
      provider: provider ?? this.provider,
      accessToken: accessToken ?? this.accessToken,
      refreshToken: refreshToken ?? this.refreshToken,
      tokenExpiresAt: tokenExpiresAt ?? this.tokenExpiresAt,
      lastCloudSyncAt: lastCloudSyncAt ?? this.lastCloudSyncAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'displayName': displayName,
        'email': email,
        'photoUrl': photoUrl,
        'provider': provider,
        'accessToken': accessToken,
        'refreshToken': refreshToken,
        'tokenExpiresAt': tokenExpiresAt?.toIso8601String(),
        'lastCloudSyncAt': lastCloudSyncAt?.toIso8601String(),
      };

  factory UserProfile.fromJson(Map<String, dynamic> json) => UserProfile(
        id: json['id'] as String? ?? '',
        displayName: json['displayName'] as String? ?? '',
        email: json['email'] as String? ?? '',
        photoUrl: json['photoUrl'] as String? ?? '',
        provider: json['provider'] as String? ?? 'guest',
        accessToken: json['accessToken'] as String? ?? '',
        refreshToken: json['refreshToken'] as String? ?? '',
        tokenExpiresAt: json['tokenExpiresAt'] != null
            ? DateTime.tryParse(json['tokenExpiresAt'] as String)
            : null,
        lastCloudSyncAt: json['lastCloudSyncAt'] != null
            ? DateTime.tryParse(json['lastCloudSyncAt'] as String)
            : null,
      );
}

class CloudSyncSnapshot {
  final int schemaVersion;
  final DateTime updatedAt;
  final List<TodoListModel> lists;
  final List<TodoItem> todos;
  final List<CalendarEvent> localEvents;
  final List<AlarmModel> alarms;
  final List<HabitItem> habits;
  final MorningBriefingConfig briefingConfig;
  final Map<String, dynamic> prefs;
  final Map<String, dynamic>? weatherLocation;

  const CloudSyncSnapshot({
    this.schemaVersion = 1,
    required this.updatedAt,
    required this.lists,
    required this.todos,
    required this.localEvents,
    required this.alarms,
    required this.habits,
    required this.briefingConfig,
    required this.prefs,
    this.weatherLocation,
  });

  Map<String, dynamic> toJson() => {
        'schemaVersion': schemaVersion,
        'updatedAt': updatedAt.toUtc().toIso8601String(),
        'lists': lists.map((e) => e.toJson()).toList(),
        'todos': todos.map((e) => e.toJson()).toList(),
        'localEvents': localEvents.map((e) => e.toJson()).toList(),
        'alarms': alarms.map((e) => e.toJson()).toList(),
        'habits': habits.map((e) => e.toJson()).toList(),
        'briefingConfig': briefingConfig.toJson(),
        'prefs': prefs,
        'weatherLocation': weatherLocation,
      };

  factory CloudSyncSnapshot.fromJson(Map<String, dynamic> json) =>
      CloudSyncSnapshot(
        schemaVersion: json['schemaVersion'] as int? ?? 1,
        updatedAt: DateTime.tryParse(json['updatedAt'] as String? ?? '')
                ?.toLocal() ??
            DateTime.now(),
        lists: (json['lists'] as List<dynamic>? ?? [])
            .map((e) => TodoListModel.fromJson(e as Map<String, dynamic>))
            .toList(),
        todos: (json['todos'] as List<dynamic>? ?? [])
            .map((e) => TodoItem.fromJson(e as Map<String, dynamic>))
            .toList(),
        localEvents: (json['localEvents'] as List<dynamic>? ?? [])
            .map((e) => CalendarEvent.fromJson(e as Map<String, dynamic>))
            .toList(),
        alarms: (json['alarms'] as List<dynamic>? ?? [])
            .map((e) => AlarmModel.fromJson(e as Map<String, dynamic>))
            .toList(),
        habits: (json['habits'] as List<dynamic>? ?? [])
            .map((e) => HabitItem.fromJson(e as Map<String, dynamic>))
            .toList(),
        briefingConfig: json['briefingConfig'] != null
            ? MorningBriefingConfig.fromJson(
                json['briefingConfig'] as Map<String, dynamic>,
              )
            : const MorningBriefingConfig(),
        prefs: (json['prefs'] as Map<String, dynamic>?) ?? const {},
        weatherLocation: json['weatherLocation'] as Map<String, dynamic>?,
      );
}

class OAuthIntegrationState {
  final bool demoMode;
  final String googleClientId;
  final String googleAccessToken;
  final String googleEmail;
  final bool googleConnected;
  final String outlookClientId;
  final String outlookAccessToken;
  final String outlookEmail;
  final bool outlookConnected;
  final DateTime? lastSyncedAt;

  const OAuthIntegrationState({
    this.demoMode = false,
    this.googleClientId = '',
    this.googleAccessToken = '',
    this.googleEmail = '',
    this.googleConnected = false,
    this.outlookClientId = '',
    this.outlookAccessToken = '',
    this.outlookEmail = '',
    this.outlookConnected = false,
    this.lastSyncedAt,
  });

  OAuthIntegrationState copyWith({
    bool? demoMode,
    String? googleClientId,
    String? googleAccessToken,
    String? googleEmail,
    bool? googleConnected,
    String? outlookClientId,
    String? outlookAccessToken,
    String? outlookEmail,
    bool? outlookConnected,
    DateTime? lastSyncedAt,
  }) {
    return OAuthIntegrationState(
      demoMode: demoMode ?? this.demoMode,
      googleClientId: googleClientId ?? this.googleClientId,
      googleAccessToken: googleAccessToken ?? this.googleAccessToken,
      googleEmail: googleEmail ?? this.googleEmail,
      googleConnected: googleConnected ?? this.googleConnected,
      outlookClientId: outlookClientId ?? this.outlookClientId,
      outlookAccessToken: outlookAccessToken ?? this.outlookAccessToken,
      outlookEmail: outlookEmail ?? this.outlookEmail,
      outlookConnected: outlookConnected ?? this.outlookConnected,
      lastSyncedAt: lastSyncedAt ?? this.lastSyncedAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'demoMode': demoMode,
        'googleClientId': googleClientId,
        'googleAccessToken': googleAccessToken,
        'googleEmail': googleEmail,
        'googleConnected': googleConnected,
        'outlookClientId': outlookClientId,
        'outlookAccessToken': outlookAccessToken,
        'outlookEmail': outlookEmail,
        'outlookConnected': outlookConnected,
        'lastSyncedAt': lastSyncedAt?.toIso8601String(),
      };

  factory OAuthIntegrationState.fromJson(Map<String, dynamic> json) =>
      OAuthIntegrationState(
        demoMode: json['demoMode'] as bool? ?? false,
        googleClientId: json['googleClientId'] as String? ?? '',
        googleAccessToken: json['googleAccessToken'] as String? ?? '',
        googleEmail: json['googleEmail'] as String? ?? '',
        googleConnected: json['googleConnected'] as bool? ?? false,
        outlookClientId: json['outlookClientId'] as String? ?? '',
        outlookAccessToken: json['outlookAccessToken'] as String? ?? '',
        outlookEmail: json['outlookEmail'] as String? ?? '',
        outlookConnected: json['outlookConnected'] as bool? ?? false,
        lastSyncedAt: json['lastSyncedAt'] != null
            ? DateTime.tryParse(json['lastSyncedAt'] as String)
            : null,
      );

  static String encodeList<T>(List<T> items, Map<String, dynamic> Function(T) toJson) =>
      jsonEncode(items.map(toJson).toList());
}
