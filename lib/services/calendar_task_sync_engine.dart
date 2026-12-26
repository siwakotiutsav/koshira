import 'dart:convert';
import 'package:crypto/crypto.dart';
import '../models/models.dart';

/// Deterministic, deduplicating reconciler that projects connected calendar
/// events (Google Calendar, Microsoft Outlook, Phone Calendar, and `.ics`
/// feeds) into Koshira's existing Task List as linked [TodoItem]s.
///
/// Guarantees:
/// 1. Ordinary Koshira tasks are NEVER altered or removed.
/// 2. Repeated synchronization never produces duplicate tasks.
/// 3. Same underlying event appearing in both Phone Calendar and a connected
///    cloud account (Google / Outlook) is deduplicated ONLY when reliable
///    identifiers or matching provider+exact time+title+location prove identity —
///    distinct unrelated events are never incorrectly merged.
/// 4. Local task state (`isCompleted`, `completedAt`, `isImportant`, `priority`,
///    `subTasks`, and personal `notes`) is strictly preserved across syncs.
/// 5. Canceled/deleted external events cleanly remove their linked task item;
///    rescheduled/updated events update time, title, and location in place.
/// 6. Completing a linked task in Koshira NEVER modifies or cancels the source
///    calendar event.
class CalendarTaskSyncEngine {
  static String providerKeyForEvent(CalendarEvent event) {
    if (event.isDeviceCalendar) {
      if (event.source == TaskSource.google) return 'phone_google';
      if (event.source == TaskSource.outlook) return 'phone_outlook';
      return 'phone';
    }
    if (event.source == TaskSource.google) return 'google';
    if (event.source == TaskSource.outlook) return 'outlook';
    if (event.isReadOnly && (event.feedUrl ?? '').isNotEmpty) return 'ics';
    return 'local';
  }

  /// Display provider stored on [CalendarTaskLink.provider]:
  /// `'google'`, `'outlook'`, `'phone'`, or `'ics'`.
  static String linkProviderForEvent(CalendarEvent event) {
    if (event.isDeviceCalendar) {
      // Distinguish pure Phone Calendar vs phone-synced Google/Outlook while
      // letting Phone Calendar filter match all device-synced items too.
      return 'phone';
    }
    if (event.source == TaskSource.google) return 'google';
    if (event.source == TaskSource.outlook) return 'outlook';
    if (event.isReadOnly && (event.feedUrl ?? '').isNotEmpty) return 'ics';
    return 'local';
  }

  /// Extracts a stable recurrence-instance identifier for any [CalendarEvent].
  static String recurrenceInstanceIdFor(CalendarEvent event) {
    final startUtcMin = event.startTime.toUtc().millisecondsSinceEpoch ~/ 60000;
    return '${event.id}@$startUtcMin';
  }

  /// Builds a deterministic linked [TodoItem.id] from the event's canonical ID
  /// so repeated syncs always map to the exact same task ID.
  static String linkedTodoIdFor(CalendarEvent event) {
    final norm = '${linkProviderForEvent(event)}|${recurrenceInstanceIdFor(event)}';
    final hash = sha256.convert(utf8.encode(norm)).toString().substring(0, 16);
    return 'caltask_$hash';
  }

  /// Reliable cross-source deduplication key used ONLY when the same cloud
  /// provider (Google or Outlook) is present via BOTH direct cloud sync AND
  /// Android Phone Calendar (CalendarContract): requires matching cloud
  /// source (`google`/`outlook`), exact UTC start & end minute, normalized
  /// title, AND matching location (when either specifies one).
  static String? crossSourceDedupeKey(CalendarEvent event) {
    if (event.source == TaskSource.local) return null;
    final cleanTitle = event.title.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
    if (cleanTitle.isEmpty) return null;
    final startMin = event.startTime.toUtc().millisecondsSinceEpoch ~/ 60000;
    final endMin = event.endTime.toUtc().millisecondsSinceEpoch ~/ 60000;
    final cleanLoc = event.location.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
    return '${event.source.name}|$cleanTitle|$startMin|$endMin|$cleanLoc';
  }

  /// Returns whether a [CalendarEvent] spans [day] (handles single-day,
  /// all-day, and multi-day events accurately).
  static bool eventSpansDay(CalendarEvent event, DateTime day) {
    final dayStart = DateTime(day.year, day.month, day.day);
    final dayEnd = dayStart.add(const Duration(days: 1));
    if (event.isAllDay) {
      final evtStartDay = DateTime(
        event.startTime.year,
        event.startTime.month,
        event.startTime.day,
      );
      final evtEnd = event.endTime.isAfter(evtStartDay)
          ? event.endTime
          : evtStartDay.add(const Duration(days: 1));
      return !evtStartDay.isAfter(dayEnd.subtract(const Duration(milliseconds: 1))) &&
          evtEnd.isAfter(dayStart);
    }
    return event.startTime.isBefore(dayEnd) && event.endTime.isAfter(dayStart);
  }

  /// Reconciles [calendarEvents] into [existingTodos].
  ///
  /// - Only connected / external calendar events (`source != TaskSource.local`
  ///   OR `isDeviceCalendar` OR `isReadOnly`) are projected automatically so
  ///   manually scheduled local Koshira calendar blocks don't double-up with
  ///   user tasks unless explicitly converted.
  /// - Preserves local completion state, subtasks, priority, importance, and
  ///   personal notes on existing linked tasks.
  /// - Removes linked tasks whose source event was canceled/removed.
  static List<TodoItem> reconcile({
    required List<TodoItem> existingTodos,
    required List<CalendarEvent> calendarEvents,
    DateTime? now,
  }) {
    final syncTime = now ?? DateTime.now();

    // 1. Separate ordinary Koshira tasks (untouched!) from existing linked tasks
    final regularTodos = <TodoItem>[];
    final existingByLinkedId = <String, TodoItem>{};
    final existingByOrigEventId = <String, TodoItem>{};
    final existingByDedupeKey = <String, TodoItem>{};

    for (final t in existingTodos) {
      if (t.isCalendarDerived) {
        existingByLinkedId[t.id] = t;
        final link = t.calendarLink!;
        if (link.originalEventId.isNotEmpty) {
          existingByOrigEventId['${link.provider}|${link.originalEventId}'] = t;
          existingByOrigEventId[link.originalEventId] = t;
        }
        final normTitle = t.title.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
        final sMin = link.eventStartTime.toUtc().millisecondsSinceEpoch ~/ 60000;
        final eMin = link.eventEndTime.toUtc().millisecondsSinceEpoch ~/ 60000;
        final loc = link.location.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
        if (t.source != TaskSource.local) {
          existingByDedupeKey['${t.source.name}|$normTitle|$sMin|$eMin|$loc'] = t;
        }
      } else {
        regularTodos.add(t);
      }
    }

    // 2. Deduplicate external events (preferring direct cloud OAuth event over
    //    duplicate Phone Calendar mirror of the same Google/Outlook event).
    final externalEvents = calendarEvents
        .where((e) =>
            e.source != TaskSource.local || e.isDeviceCalendar || e.isReadOnly)
        .toList()
      ..sort((a, b) {
        // Prefer direct cloud events before device-calendar mirrors during dedupe
        if (a.isDeviceCalendar != b.isDeviceCalendar) {
          return a.isDeviceCalendar ? 1 : -1;
        }
        return a.startTime.compareTo(b.startTime);
      });

    final seenEventIds = <String>{};
    final seenCrossSourceKeys = <String>{};
    final dedupedEvents = <CalendarEvent>[];

    for (final evt in externalEvents) {
      final instanceKey = recurrenceInstanceIdFor(evt);
      if (!seenEventIds.add(instanceKey)) continue;

      final crossKey = crossSourceDedupeKey(evt);
      if (crossKey != null) {
        // Only suppress cross-source mirror (e.g. Google OAuth + Phone Google mirror),
        // NEVER merge two distinct events from the SAME provider/calendar!
        final isDuplicateMirror = seenCrossSourceKeys.contains(crossKey) &&
            evt.isDeviceCalendar;
        if (isDuplicateMirror) continue;
        seenCrossSourceKeys.add(crossKey);
      }
      dedupedEvents.add(evt);
    }

    // 3. Project each active calendar event into a linked TodoItem, preserving
    //    local completion, priority, importance, subtasks & personal notes!
    final reconciledCalendarTasks = <TodoItem>[];
    for (final evt in dedupedEvents) {
      final provider = linkProviderForEvent(evt);
      final instanceId = recurrenceInstanceIdFor(evt);
      final stableId = linkedTodoIdFor(evt);
      final crossKey = crossSourceDedupeKey(evt);

      // Match existing linked task by stable ID -> originalEventId (for rescheduled events!) -> cross-source key
      final prev = existingByLinkedId[stableId] ??
          existingByOrigEventId['$provider|${evt.id}'] ??
          existingByOrigEventId[evt.id] ??
          (crossKey != null ? existingByDedupeKey[crossKey] : null);

      final durationMins = evt.isAllDay
          ? 60
          : evt.endTime
              .difference(evt.startTime)
              .inMinutes
              .clamp(15, 480);

      final newLink = CalendarTaskLink(
        provider: provider,
        accountId: evt.calendarName,
        calendarId: evt.feedUrl ?? evt.calendarName,
        calendarName: evt.calendarName,
        originalEventId: evt.id,
        recurrenceInstanceId: instanceId,
        eventStartTime: evt.startTime,
        eventEndTime: evt.endTime,
        isAllDay: evt.isAllDay,
        location: evt.location,
        isReadOnly: evt.isReadOnly || evt.isDeviceCalendar,
        hasExternalReminder: true,
        lastSyncedAt: syncTime,
      );

      final defaultNotes = evt.description.trim();
      final preservedNotes = prev != null && prev.notes.trim().isNotEmpty
          ? prev.notes
          : defaultNotes;

      reconciledCalendarTasks.add(
        TodoItem(
          id: prev?.id ?? stableId,
          title: evt.title,
          notes: preservedNotes,
          listId: 'from_calendars',
          isCompleted: prev?.isCompleted ?? false,
          isImportant: prev?.isImportant ?? false,
          inMyDay: eventSpansDay(evt, syncTime),
          dueDate: evt.startTime,
          reminderAt: prev?.reminderAt,
          priority: prev?.priority ?? TaskPriority.medium,
          recurrence: prev?.recurrence ?? RecurrenceRule.none,
          recurrenceConfig: prev?.recurrenceConfig ?? const RecurrenceConfig(),
          subTasks: prev?.subTasks ?? const [],
          source: evt.source,
          externalId: evt.id,
          calendarLink: newLink,
          estimatedMinutes: durationMins,
          createdAt: prev?.createdAt ?? syncTime,
          completedAt: prev?.completedAt,
        ),
      );
    }

    return [...regularTodos, ...reconciledCalendarTasks];
  }
}
