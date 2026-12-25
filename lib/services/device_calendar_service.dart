import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import '../models/models.dart';

/// Zero-login native OS Device Calendar sync (Android `CalendarContract`),
/// with clean platform guards so Windows/Linux/macOS/iOS stay clean and
/// continue using Private `.ics` URL import alongside Koshira-owned events.
class DeviceCalendarService {
  static const MethodChannel _channel =
      MethodChannel('com.koshira.app/device_calendar');

  static bool get isSupportedPlatform =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  static Future<bool> hasPermission() async {
    if (!isSupportedPlatform) return false;
    try {
      return await _channel.invokeMethod<bool>('hasPermission') ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> requestPermission() async {
    if (!isSupportedPlatform) return false;
    try {
      return await _channel.invokeMethod<bool>('requestPermission') ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<List<DeviceCalendarAccount>> listCalendars() async {
    if (!isSupportedPlatform) return const [];
    try {
      final raw = await _channel.invokeMethod<List<dynamic>>('listCalendars');
      if (raw == null) return const [];
      return raw
          .whereType<Map>()
          .map((m) => DeviceCalendarAccount.fromJson(
                m.map((k, v) => MapEntry(k.toString(), v)),
              ))
          .where((c) => c.id.isNotEmpty)
          .toList();
    } catch (_) {
      return const [];
    }
  }

  static Future<List<CalendarEvent>> fetchEvents({
    required List<String> calendarIds,
    DateTime? start,
    DateTime? end,
  }) async {
    if (!isSupportedPlatform || calendarIds.isEmpty) return const [];
    final now = DateTime.now();
    final windowStart = start ?? now.subtract(const Duration(days: 7));
    final windowEnd = end ?? now.add(const Duration(days: 60));
    try {
      final raw = await _channel.invokeMethod<List<dynamic>>('listEvents', {
        'calendarIds': calendarIds,
        'startMs': windowStart.millisecondsSinceEpoch,
        'endMs': windowEnd.millisecondsSinceEpoch,
      });
      if (raw == null) return const [];
      return raw
          .whereType<Map>()
          .map((m) => mapRawEventToCalendarEvent(
                m.map((k, v) => MapEntry(k.toString(), v)),
              ))
          .where((e) => e.title.isNotEmpty)
          .toList();
    } catch (_) {
      return const [];
    }
  }

  /// Infers the appropriate visual badge source from an OS calendar's account
  /// type or calendar name (Google vs Outlook/Exchange vs local Device).
  static TaskSource inferSourceFromAccount({
    required String accountType,
    String calendarName = '',
  }) {
    final lower = '$accountType $calendarName'.toLowerCase();
    if (lower.contains('google') || lower.contains('gmail')) {
      return TaskSource.google;
    }
    if (lower.contains('outlook') ||
        lower.contains('microsoft') ||
        lower.contains('exchange') ||
        lower.contains('office365') ||
        lower.contains('hotmail') ||
        lower.contains('live.com')) {
      return TaskSource.outlook;
    }
    return TaskSource.local;
  }

  /// Pure deterministic mapper from native `CalendarContract.Instances` maps
  /// into Koshira's [CalendarEvent] model (`isDeviceCalendar: true`,
  /// `isReadOnly: true`, stable `devcal_<id>` ID so `.ics` and Koshira-owned
  /// events coexist cleanly without collisions).
  static CalendarEvent mapRawEventToCalendarEvent(Map<String, dynamic> raw) {
    final rawId = (raw['id'] ?? '').toString().trim();
    final calName = (raw['calendarName'] ?? 'Device Calendar').toString().trim();
    final accountType = (raw['accountType'] ?? '').toString();
    final title = (raw['title'] ?? '').toString().trim();
    final description = (raw['description'] ?? '').toString().trim();
    final location = (raw['location'] ?? '').toString().trim();
    final startMs = (raw['startMs'] as num?)?.toInt() ??
        DateTime.now().millisecondsSinceEpoch;
    final endMs = (raw['endMs'] as num?)?.toInt() ?? (startMs + 3600000);
    final allDay = raw['allDay'] == true;

    return CalendarEvent(
      id: 'devcal_$rawId',
      title: title,
      description: description,
      location: location,
      startTime: DateTime.fromMillisecondsSinceEpoch(startMs),
      endTime: DateTime.fromMillisecondsSinceEpoch(
        endMs >= startMs ? endMs : startMs + 1800000,
      ),
      isAllDay: allDay,
      source: inferSourceFromAccount(
        accountType: accountType,
        calendarName: calName,
      ),
      isReadOnly: true,
      isDeviceCalendar: true,
      calendarName: calName,
    );
  }

  /// Merges freshly synced device calendar events with existing events,
  /// strictly preserving ALL Koshira-owned local events and `.ics` feed events.
  static List<CalendarEvent> mergeWithExisting({
    required List<CalendarEvent> existing,
    required List<CalendarEvent> incomingDeviceEvents,
  }) {
    final preserved = existing.where((e) => !e.isDeviceCalendar).toList();
    final byId = <String, CalendarEvent>{
      for (final e in preserved) e.id: e,
      for (final e in incomingDeviceEvents) e.id: e,
    };
    return byId.values.toList()
      ..sort((a, b) => a.startTime.compareTo(b.startTime));
  }
}
