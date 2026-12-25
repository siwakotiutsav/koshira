import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import '../models/models.dart';

class WidgetActionEvent {
  final String type;
  final String value;

  const WidgetActionEvent({required this.type, this.value = ''});
}

/// Bridge syncing Koshira's live local state (Today's Tasks, Upcoming Calendar,
/// Research/Focus timer, and Hard Lock Detox status) to native Android
/// home-screen widgets (`com.koshira.app/widgets`).
class HomeWidgetBridge {
  static const MethodChannel _channel = MethodChannel('com.koshira.app/widgets');

  static void Function(WidgetActionEvent event)? _onWidgetAction;
  static void Function(String deepAction)? _onWidgetDeepAction;

  static bool get _isAndroid =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  static void setHandlers({
    void Function(WidgetActionEvent event)? onWidgetAction,
    void Function(String deepAction)? onWidgetDeepAction,
  }) {
    _onWidgetAction = onWidgetAction;
    _onWidgetDeepAction = onWidgetDeepAction;
    if (!_isAndroid) return;
    if (_onWidgetAction == null && _onWidgetDeepAction == null) {
      _channel.setMethodCallHandler(null);
      return;
    }
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'onWidgetAction' && call.arguments is Map) {
        final m = call.arguments as Map;
        _onWidgetAction?.call(
          WidgetActionEvent(
            type: (m['type'] ?? '').toString(),
            value: (m['value'] ?? '').toString(),
          ),
        );
      } else if (call.method == 'onWidgetDeepAction' && call.arguments is String) {
        _onWidgetDeepAction?.call(call.arguments as String);
      }
    });
  }

  static Future<void> syncState({
    required List<TodoItem> myDayTodos,
    required List<CalendarEvent> todayEvents,
    required String focusLabel,
    required String focusTimeText,
    required bool focusRunning,
    required DetoxModeState detox,
    required bool isHardLocked,
    DateTime? lastCalendarSyncAt,
  }) async {
    if (!_isAndroid) return;

    final openTodos = myDayTodos
        .where((t) => !t.isCompleted)
        .take(4)
        .map((t) => {'id': t.id, 'title': t.title})
        .toList();

    final now = DateTime.now();
    final upcomingEvents = todayEvents
        .where((e) => !e.isCompleted && e.endTime.isAfter(now.subtract(const Duration(minutes: 15))))
        .take(3)
        .map(
          (e) => {
            'time': DateFormat('h:mm a').format(e.startTime),
            'title': e.title,
            'source': e.source.label,
          },
        )
        .toList();

    final detoxStatus = isHardLocked
        ? 'Hard Lock · Scheduled Lock'
        : (detox.status == DetoxStatus.active
            ? 'Hard Lock · Active'
            : (detox.scheduleEnabled ? 'Hard Lock · Armed' : 'Hard Lock · Ready'));
    final detoxTime = detox.status == DetoxStatus.inactive
        ? '${detox.configuredMinutes}:00'
        : detox.formattedRemaining;

    final syncedLabel = lastCalendarSyncAt != null
        ? 'Device + .ics · Synced ${DateFormat('h:mm a').format(lastCalendarSyncAt)}'
        : 'Device + .ics · Local';

    try {
      await _channel.invokeMethod<bool>('syncWidgetState', {
        'todosJson': jsonEncode(openTodos),
        'calendarJson': jsonEncode(upcomingEvents),
        'calendarLastSynced': syncedLabel,
        'focusJson': jsonEncode({
          'label': focusLabel,
          'timeText': focusTimeText,
          'running': focusRunning,
        }),
        'detoxJson': jsonEncode({
          'status': detoxStatus,
          'timeText': detoxTime,
          'active': detox.status == DetoxStatus.active,
          'hardLocked': isHardLocked,
        }),
      });
    } catch (_) {}
  }

  static Future<List<WidgetActionEvent>> consumePendingActions() async {
    if (!_isAndroid) return const [];
    try {
      final raw = await _channel.invokeMethod<String>('consumePendingWidgetActions');
      if (raw == null || raw.isEmpty) return const [];
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      return decoded
          .whereType<Map>()
          .map(
            (m) => WidgetActionEvent(
              type: (m['type'] ?? '').toString(),
              value: (m['value'] ?? '').toString(),
            ),
          )
          .where((e) => e.type.isNotEmpty)
          .toList();
    } catch (_) {
      return const [];
    }
  }

  static Future<String?> consumeInitialDeepAction() async {
    if (!_isAndroid) return null;
    try {
      return await _channel.invokeMethod<String>('consumeInitialDeepAction');
    } catch (_) {
      return null;
    }
  }
}
