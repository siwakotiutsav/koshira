import 'package:intl/intl.dart';
import 'package:nepali_utils/nepali_utils.dart';
import '../models/models.dart';

class BsDate {
  final int year;
  final int month; // 1..12
  final int day; // 1..32
  final int dartWeekday; // DateTime.monday (1) .. DateTime.sunday (7)

  const BsDate({
    required this.year,
    required this.month,
    required this.day,
    required this.dartWeekday,
  });

  String get monthNepali => NepaliCalendarService.nepaliMonthNames[month - 1];
  String get monthRoman => NepaliCalendarService.romanMonthNames[month - 1];
  String get weekdayNepali =>
      NepaliCalendarService.nepaliWeekdayForDart(dartWeekday);

  @override
  bool operator ==(Object other) =>
      other is BsDate &&
      other.year == year &&
      other.month == month &&
      other.day == day;

  @override
  int get hashCode => Object.hash(year, month, day);

  @override
  String toString() =>
      '$year-${month.toString().padLeft(2, '0')}-${day.toString().padLeft(2, '0')} BS';
}

class NepaliConversionResult<T> {
  final T? value;
  final String? error;

  const NepaliConversionResult.ok(this.value) : error = null;
  const NepaliConversionResult.outOfRange(this.error) : value = null;

  bool get isSupported => value != null && error == null;
}

/// Verified offline bidirectional Gregorian (AD) ↔ Bikram Sambat (BS) calendar
/// conversion engine backed by `nepali_utils` (`^4.0.0`, MIT License) using
/// official Nepal Panchanga month-length lookup tables (never approximated).
class NepaliCalendarService {
  static const String conversionSource =
      'nepali_utils ^4.0.0 (MIT License · Verified Nepal Panchanga BS lookup table)';

  static int get minSupportedBsYear => NepaliDateTime.minYear;
  static int get maxSupportedBsYear => NepaliDateTime.maxYear;

  static DateTime get minSupportedAdDate =>
      NepaliDateTime(minSupportedBsYear, 1, 1).toDateTime();

  static DateTime get maxSupportedAdDate {
    final lastDay = daysInBsMonth(maxSupportedBsYear, 12);
    return NepaliDateTime(maxSupportedBsYear, 12, lastDay).toDateTime();
  }

  static const List<String> nepaliMonthNames = [
    'बैशाख',
    'जेठ',
    'असार',
    'साउन',
    'भदौ',
    'असोज',
    'कार्तिक',
    'मंसिर',
    'पुस',
    'माघ',
    'फागुन',
    'चैत',
  ];

  static const List<String> romanMonthNames = [
    'Baisakh',
    'Jestha',
    'Asar',
    'Saun',
    'Bhadra',
    'Asoj',
    'Kartik',
    'Mangsir',
    'Poush',
    'Magh',
    'Falgun',
    'Chaitra',
  ];

  /// Sunday-first Nepali weekday names matching calendar header order (SUN..SAT).
  static const List<String> nepaliWeekdaysSunFirst = [
    'आइतबार',
    'सोमबार',
    'मंगलबार',
    'बुधबार',
    'बिहिबार',
    'शुक्रबार',
    'शनिबार',
  ];

  static const List<String> nepaliWeekdaysShortSunFirst = [
    'आइत',
    'सोम',
    'मंगल',
    'बुध',
    'बिहि',
    'शुक्र',
    'शनि',
  ];

  static const _nepaliDigits = [
    '०',
    '१',
    '२',
    '३',
    '४',
    '५',
    '६',
    '७',
    '८',
    '९',
  ];

  static String toNepaliDigits(String input) {
    final buf = StringBuffer();
    for (int i = 0; i < input.length; i++) {
      final code = input.codeUnitAt(i);
      if (code >= 48 && code <= 57) {
        buf.write(_nepaliDigits[code - 48]);
      } else {
        buf.writeCharCode(code);
      }
    }
    return buf.toString();
  }

  static String formatNumber(int value, {required bool useNepaliNumerals}) {
    final s = value.toString();
    return useNepaliNumerals ? toNepaliDigits(s) : s;
  }

  static String nepaliWeekdayForDart(int dartWeekday) {
    // Dart: Mon=1..Sat=6, Sun=7 -> Sun-first index 0..6
    final idx = dartWeekday % 7;
    return nepaliWeekdaysSunFirst[idx];
  }

  /// Exact number of days in the specified Bikram Sambat [bsYear] and
  /// [bsMonth] (`1..12`), accounting for real variable BS month lengths (29–32).
  static int daysInBsMonth(int bsYear, int bsMonth) {
    if (bsYear < minSupportedBsYear ||
        bsYear > maxSupportedBsYear ||
        bsMonth < 1 ||
        bsMonth > 12) {
      return 0;
    }
    return NepaliDateTime(bsYear, bsMonth, 1).totalDays;
  }

  static bool isValidBsDate(int bsYear, int bsMonth, int bsDay) {
    if (bsYear < minSupportedBsYear || bsYear > maxSupportedBsYear) return false;
    if (bsMonth < 1 || bsMonth > 12) return false;
    final maxDay = daysInBsMonth(bsYear, bsMonth);
    return bsDay >= 1 && bsDay <= maxDay;
  }

  static bool isSupportedAdDate(DateTime adDate) {
    final d = DateTime(adDate.year, adDate.month, adDate.day);
    final minD = minSupportedAdDate;
    final maxD = maxSupportedAdDate;
    return !d.isBefore(DateTime(minD.year, minD.month, minD.day)) &&
        !d.isAfter(DateTime(maxD.year, maxD.month, maxD.day));
  }

  /// Converts a Gregorian [adDate] to Bikram Sambat [BsDate], returning a clear
  /// out-of-range result if outside BS [minSupportedBsYear]–[maxSupportedBsYear].
  static NepaliConversionResult<BsDate> tryAdToBs(DateTime adDate) {
    if (!isSupportedAdDate(adDate)) {
      return NepaliConversionResult.outOfRange(
        'Date outside supported Nepali BS range ($minSupportedBsYear–$maxSupportedBsYear BS).',
      );
    }
    try {
      final localMidnight = DateTime(adDate.year, adDate.month, adDate.day, 12);
      final ndt = localMidnight.toNepaliDateTime();
      return NepaliConversionResult.ok(
        BsDate(
          year: ndt.year,
          month: ndt.month,
          day: ndt.day,
          dartWeekday: localMidnight.weekday,
        ),
      );
    } catch (_) {
      return NepaliConversionResult.outOfRange(
        'Date outside supported Nepali BS range ($minSupportedBsYear–$maxSupportedBsYear BS).',
      );
    }
  }

  /// Converts a validated Bikram Sambat date ([bsYear], [bsMonth], [bsDay])
  /// into local Gregorian [DateTime] preserving optional [hour] & [minute].
  static NepaliConversionResult<DateTime> tryBsToAd(
    int bsYear,
    int bsMonth,
    int bsDay, {
    int hour = 0,
    int minute = 0,
  }) {
    if (bsYear < minSupportedBsYear || bsYear > maxSupportedBsYear) {
      return NepaliConversionResult.outOfRange(
        'BS year $bsYear is outside the supported range ($minSupportedBsYear–$maxSupportedBsYear BS).',
      );
    }
    if (bsMonth < 1 || bsMonth > 12) {
      return NepaliConversionResult.outOfRange('Invalid BS month: $bsMonth (must be 1–12).');
    }
    final maxDays = daysInBsMonth(bsYear, bsMonth);
    if (bsDay < 1 || bsDay > maxDays) {
      return NepaliConversionResult.outOfRange(
        'Invalid BS day $bsDay for ${romanMonthNames[bsMonth - 1]} $bsYear BS (has $maxDays days).',
      );
    }
    final ad = NepaliDateTime(bsYear, bsMonth, bsDay, 12).toDateTime();
    return NepaliConversionResult.ok(
      DateTime(ad.year, ad.month, ad.day, hour, minute),
    );
  }

  static String formatBsFull(
    BsDate bs, {
    bool useNepaliNumerals = false,
    bool includeNepaliMonthName = true,
  }) {
    final month = includeNepaliMonthName ? bs.monthNepali : bs.monthRoman;
    final day = formatNumber(bs.day, useNepaliNumerals: useNepaliNumerals);
    final year = formatNumber(bs.year, useNepaliNumerals: useNepaliNumerals);
    return '$day $month $year';
  }

  static String formatBsCompact(
    BsDate bs, {
    bool useNepaliNumerals = false,
  }) {
    final day = formatNumber(bs.day, useNepaliNumerals: useNepaliNumerals);
    return '${bs.monthNepali} $day';
  }

  /// Formats a Gregorian month header along with its overlapping BS month(s),
  /// e.g. `"पुस / माघ २०८३"` or `"Poush / Magh 2083"`.
  static String formatBsSpanForAdMonth(
    DateTime adMonth, {
    required bool useNepaliNumerals,
  }) {
    final firstDay = DateTime(adMonth.year, adMonth.month, 1);
    final lastDay = DateTime(adMonth.year, adMonth.month + 1, 0);
    final startBs = tryAdToBs(firstDay).value;
    final endBs = tryAdToBs(lastDay).value;
    if (startBs == null || endBs == null) {
      return 'BS date outside supported range ($minSupportedBsYear–$maxSupportedBsYear BS)';
    }
    final y1 = formatNumber(startBs.year, useNepaliNumerals: useNepaliNumerals);
    final y2 = formatNumber(endBs.year, useNepaliNumerals: useNepaliNumerals);
    if (startBs.year == endBs.year) {
      if (startBs.month == endBs.month) {
        return '${startBs.monthNepali} $y1 BS';
      }
      return '${startBs.monthNepali} / ${endBs.monthNepali} $y1 BS';
    }
    return '${startBs.monthNepali} $y1 / ${endBs.monthNepali} $y2 BS';
  }

  /// Formats a single date according to the user's [NepaliCalendarPrefs]
  /// (`gregorianOnly`, `nepaliOnly`, or `dual`).
  static String formatDateForPrefs(
    DateTime adDate,
    NepaliCalendarPrefs prefs, {
    bool includeTime = false,
  }) {
    final adStr = includeTime
        ? DateFormat('MMM d · h:mm a').format(adDate)
        : DateFormat('EEE, MMM d, yyyy').format(adDate);
    if (prefs.displayMode == CalendarDisplayMode.gregorianOnly) {
      return adStr;
    }
    final bsRes = tryAdToBs(adDate);
    if (!bsRes.isSupported) return adStr;
    final bsStr = includeTime
        ? '${formatBsCompact(bsRes.value!, useNepaliNumerals: prefs.useNepaliNumerals)} · ${DateFormat('h:mm a').format(adDate)}'
        : formatBsFull(
            bsRes.value!,
            useNepaliNumerals: prefs.useNepaliNumerals,
          );
    if (prefs.displayMode == CalendarDisplayMode.nepaliOnly) {
      return bsStr;
    }
    return '$adStr · ${formatBsCompact(bsRes.value!, useNepaliNumerals: prefs.useNepaliNumerals)}';
  }
}
