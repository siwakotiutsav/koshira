import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;
import '../models/models.dart';

class IcsFeedFetchResult {
  final bool ok;
  final List<CalendarEvent> events;
  final String message;

  const IcsFeedFetchResult({
    required this.ok,
    this.events = const [],
    this.message = '',
  });
}

/// Pure-Dart RFC 5545 `.ics` (iCalendar) parser & zero-login private feed
/// fetcher for Google Calendar (*Secret address in iCal format*) and Outlook
/// (*Publish ICS*). Imported events are tagged read-only (`isReadOnly: true`)
/// so Koshira-owned local events remain clearly separated and editable.
class IcsImportService {
  static String normalizeFeedUrl(String rawUrl) {
    final trimmed = rawUrl.trim();
    if (trimmed.isEmpty) return '';
    if (trimmed.toLowerCase().startsWith('webcal://')) {
      return 'https://${trimmed.substring(9)}';
    }
    return trimmed;
  }

  /// Fetches and parses a private `.ics` feed URL with zero OAuth login.
  static Future<IcsFeedFetchResult> fetchFeedFromUrl(
    String rawUrl, {
    required TaskSource source,
    http.Client? client,
  }) async {
    final normalized = normalizeFeedUrl(rawUrl);
    if (normalized.isEmpty) {
      return const IcsFeedFetchResult(ok: true, events: [], message: 'No URL set');
    }
    final uri = Uri.tryParse(normalized);
    if (uri == null || (!uri.isScheme('https') && !uri.isScheme('http'))) {
      return const IcsFeedFetchResult(
        ok: false,
        message: 'Invalid .ics URL — must start with https:// or webcal://',
      );
    }

    final httpClient = client ?? http.Client();
    try {
      final resp = await httpClient
          .get(uri, headers: {'Accept': 'text/calendar, text/plain, */*'})
          .timeout(const Duration(seconds: 15));
      if (resp.statusCode != 200) {
        return IcsFeedFetchResult(
          ok: false,
          message: 'HTTP ${resp.statusCode} fetching ${source.label} .ics feed',
        );
      }
      final body = utf8.decode(resp.bodyBytes, allowMalformed: true);
      if (!body.contains('BEGIN:VCALENDAR')) {
        return IcsFeedFetchResult(
          ok: false,
          message:
              'The ${source.label} link did not return valid iCalendar (.ics) data.',
        );
      }
      final parsed = parseIcs(
        body,
        source: source,
        isReadOnly: true,
        feedUrl: normalized,
      );
      return IcsFeedFetchResult(
        ok: true,
        events: parsed,
        message: 'Synced ${parsed.length} ${source.label} events (read-only .ics)',
      );
    } catch (e) {
      return IcsFeedFetchResult(
        ok: false,
        message: 'Could not fetch ${source.label} .ics feed: $e',
      );
    } finally {
      if (client == null) httpClient.close();
    }
  }

  static List<CalendarEvent> parseIcs(
    String icsContent, {
    TaskSource source = TaskSource.local,
    bool isReadOnly = true,
    String? feedUrl,
  }) {
    final unfolded = icsContent
        .replaceAll('\r\n ', '')
        .replaceAll('\r\n\t', '')
        .replaceAll('\n ', '')
        .replaceAll('\n\t', '');
    final lines = unfolded.split(RegExp(r'\r?\n'));

    final events = <CalendarEvent>[];
    bool inEvent = false;
    String? uid;
    String? summary;
    String description = '';
    String location = '';
    DateTime? dtStart;
    DateTime? dtEnd;
    bool allDay = false;

    for (final rawLine in lines) {
      final line = rawLine.trim();
      if (line == 'BEGIN:VEVENT') {
        inEvent = true;
        uid = null;
        summary = null;
        description = '';
        location = '';
        dtStart = null;
        dtEnd = null;
        allDay = false;
        continue;
      }
      if (line == 'END:VEVENT') {
        if (inEvent && summary != null && dtStart != null) {
          final seed = '${source.name}|${uid ?? ''}|$summary|${dtStart.toIso8601String()}';
          final stableHash =
              sha256.convert(utf8.encode(seed)).toString().substring(0, 16);
          events.add(
            CalendarEvent(
              id: 'ics_${source.name}_$stableHash',
              title: summary,
              description: description,
              location: location,
              startTime: dtStart,
              endTime: dtEnd ?? dtStart.add(const Duration(hours: 1)),
              isAllDay: allDay,
              source: source,
              isReadOnly: isReadOnly,
              feedUrl: feedUrl,
            ),
          );
        }
        inEvent = false;
        continue;
      }
      if (!inEvent) continue;

      final colonIdx = line.indexOf(':');
      if (colonIdx <= 0) continue;
      final keyPart = line.substring(0, colonIdx).toUpperCase();
      final val = line
          .substring(colonIdx + 1)
          .replaceAll(r'\n', '\n')
          .replaceAll(r'\,', ',')
          .replaceAll(r'\;', ';')
          .trim();

      if (keyPart == 'UID' || keyPart.startsWith('UID;')) {
        uid = val;
      } else if (keyPart == 'SUMMARY' || keyPart.startsWith('SUMMARY;')) {
        summary = val;
      } else if (keyPart == 'DESCRIPTION' || keyPart.startsWith('DESCRIPTION;')) {
        description = val;
      } else if (keyPart == 'LOCATION' || keyPart.startsWith('LOCATION;')) {
        location = val;
      } else if (keyPart == 'DTSTART' || keyPart.startsWith('DTSTART;')) {
        final parsed = _parseIcsDate(val);
        dtStart = parsed.date;
        allDay = parsed.isAllDay;
      } else if (keyPart == 'DTEND' || keyPart.startsWith('DTEND;')) {
        dtEnd = _parseIcsDate(val).date;
      }
    }
    return events;
  }

  static ({DateTime? date, bool isAllDay}) _parseIcsDate(String raw) {
    final cleaned = raw.trim();
    // YYYYMMDD (all-day)
    if (RegExp(r'^\d{8}$').hasMatch(cleaned)) {
      final y = int.parse(cleaned.substring(0, 4));
      final m = int.parse(cleaned.substring(4, 6));
      final d = int.parse(cleaned.substring(6, 8));
      return (date: DateTime(y, m, d, 9, 0), isAllDay: true);
    }
    // YYYYMMDDTHHMMSS(Z)
    final match = RegExp(r'^(\d{4})(\d{2})(\d{2})T(\d{2})(\d{2})(\d{2})(Z?)$')
        .firstMatch(cleaned);
    if (match != null) {
      final y = int.parse(match.group(1)!);
      final mo = int.parse(match.group(2)!);
      final d = int.parse(match.group(3)!);
      final h = int.parse(match.group(4)!);
      final mi = int.parse(match.group(5)!);
      final s = int.parse(match.group(6)!);
      final isUtc = match.group(7) == 'Z';
      final dt = isUtc
          ? DateTime.utc(y, mo, d, h, mi, s).toLocal()
          : DateTime(y, mo, d, h, mi, s);
      return (date: dt, isAllDay: false);
    }
    return (date: DateTime.tryParse(cleaned), isAllDay: false);
  }
}
