import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import '../models/models.dart';
import '../services/nepali_calendar_service.dart';
import '../theme/aura_theme.dart';

/// Dual Gregorian (AD) / Nepali Bikram Sambat (BS) date picker dialog.
///
/// Users can pick a date in either Gregorian (AD) or Bikram Sambat (BS) —
/// Koshira converts BS dates accurately into standard Gregorian [DateTime]
/// for seamless compatibility with Google Calendar, Outlook, Phone Calendar,
/// and existing Koshira reminders.
Future<DateTime?> showKoshiraDatePicker({
  required BuildContext context,
  required DateTime initialDate,
  required NepaliCalendarPrefs prefs,
  bool startInNepali = false,
}) async {
  bool useBs = startInNepali || prefs.displayMode == CalendarDisplayMode.nepaliOnly;
  DateTime selectedAd = DateTime(
    initialDate.year,
    initialDate.month,
    initialDate.day,
  );
  final initBs = NepaliCalendarService.tryAdToBs(selectedAd).value ??
      NepaliCalendarService.tryAdToBs(DateTime.now()).value ??
      const BsDate(year: 2083, month: 1, day: 1, dartWeekday: DateTime.tuesday);
  int bsYear = initBs.year;
  int bsMonth = initBs.month;
  int bsDay = initBs.day;
  String? validationError;

  return showDialog<DateTime>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) {
        final aura = ctx.aura;
        final maxDaysInBs = NepaliCalendarService.daysInBsMonth(bsYear, bsMonth);
        if (bsDay > maxDaysInBs && maxDaysInBs > 0) {
          bsDay = maxDaysInBs;
        }
        final convertedAdRes =
            NepaliCalendarService.tryBsToAd(bsYear, bsMonth, bsDay);
        final convertedBsRes = NepaliCalendarService.tryAdToBs(selectedAd);

        return AlertDialog(
          title: const Text('Choose Date (AD / BS)'),
          content: SizedBox(
            width: 380,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SegmentedButton<bool>(
                    segments: const [
                      ButtonSegment(
                        value: false,
                        icon: Icon(Icons.calendar_today_rounded, size: 16),
                        label: Text('Gregorian (AD)'),
                      ),
                      ButtonSegment(
                        value: true,
                        icon: Icon(Icons.event_note_rounded, size: 16),
                        label: Text('Nepali (BS)'),
                      ),
                    ],
                    selected: {useBs},
                    onSelectionChanged: (sel) {
                      setState(() {
                        useBs = sel.first;
                        validationError = null;
                        if (useBs) {
                          final bs = NepaliCalendarService.tryAdToBs(selectedAd).value;
                          if (bs != null) {
                            bsYear = bs.year;
                            bsMonth = bs.month;
                            bsDay = bs.day;
                          }
                        } else if (convertedAdRes.isSupported) {
                          selectedAd = convertedAdRes.value!;
                        }
                      });
                    },
                  ),
                  const SizedBox(height: 14),
                  if (!useBs) ...[
                    CalendarDatePicker(
                      initialDate: selectedAd,
                      firstDate: DateTime(1950, 1, 1),
                      lastDate: DateTime(2042, 12, 31),
                      onDateChanged: (d) {
                        setState(() {
                          selectedAd = d;
                          final bs = NepaliCalendarService.tryAdToBs(d).value;
                          if (bs != null) {
                            bsYear = bs.year;
                            bsMonth = bs.month;
                            bsDay = bs.day;
                          }
                        });
                      },
                    ),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: aura.primaryAccent.withValues(alpha: 0.10),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        convertedBsRes.isSupported
                            ? 'BS Equivalent: ${NepaliCalendarService.formatBsFull(convertedBsRes.value!, useNepaliNumerals: prefs.useNepaliNumerals)} BS'
                            : (convertedBsRes.error ?? 'BS date unavailable'),
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ] else ...[
                    Text(
                      'Select Bikram Sambat Date (${NepaliCalendarService.minSupportedBsYear}–${NepaliCalendarService.maxSupportedBsYear} BS)',
                      style: Theme.of(ctx).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: DropdownButtonFormField<int>(
                            key: const ValueKey('bs_year_dropdown'),
                            initialValue: bsYear,
                            isExpanded: true,
                            decoration: const InputDecoration(
                              labelText: 'BS Year',
                              isDense: true,
                            ),
                            items: List.generate(
                              NepaliCalendarService.maxSupportedBsYear -
                                  NepaliCalendarService.minSupportedBsYear +
                                  1,
                              (i) {
                                final y =
                                    NepaliCalendarService.minSupportedBsYear +
                                        i;
                                return DropdownMenuItem(
                                  value: y,
                                  child: Text(
                                    NepaliCalendarService.formatNumber(
                                      y,
                                      useNepaliNumerals: prefs.useNepaliNumerals,
                                    ),
                                  ),
                                );
                              },
                            ),
                            onChanged: (v) {
                              if (v == null) return;
                              setState(() {
                                bsYear = v;
                                final maxD = NepaliCalendarService.daysInBsMonth(
                                  bsYear,
                                  bsMonth,
                                );
                                if (bsDay > maxD) bsDay = maxD;
                                final ad = NepaliCalendarService.tryBsToAd(
                                  bsYear,
                                  bsMonth,
                                  bsDay,
                                );
                                if (ad.isSupported) selectedAd = ad.value!;
                              });
                            },
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          flex: 2,
                          child: DropdownButtonFormField<int>(
                            key: const ValueKey('bs_month_dropdown'),
                            initialValue: bsMonth,
                            isExpanded: true,
                            decoration: const InputDecoration(
                              labelText: 'Month',
                              isDense: true,
                            ),
                            items: List.generate(12, (idx) {
                              final m = idx + 1;
                              return DropdownMenuItem(
                                value: m,
                                child: Text(
                                  '${NepaliCalendarService.nepaliMonthNames[idx]} (${NepaliCalendarService.romanMonthNames[idx]})',
                                  overflow: TextOverflow.ellipsis,
                                ),
                              );
                            }),
                            onChanged: (v) {
                              if (v == null) return;
                              setState(() {
                                bsMonth = v;
                                final maxD = NepaliCalendarService.daysInBsMonth(
                                  bsYear,
                                  bsMonth,
                                );
                                if (bsDay > maxD) bsDay = maxD;
                                final ad = NepaliCalendarService.tryBsToAd(
                                  bsYear,
                                  bsMonth,
                                  bsDay,
                                );
                                if (ad.isSupported) selectedAd = ad.value!;
                              });
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    DropdownButtonFormField<int>(
                      key: const ValueKey('bs_day_dropdown'),
                      initialValue: bsDay,
                      isExpanded: true,
                      decoration: InputDecoration(
                        labelText: 'Day (1–$maxDaysInBs)',
                        isDense: true,
                      ),
                      items: List.generate(maxDaysInBs, (idx) {
                        final d = idx + 1;
                        return DropdownMenuItem(
                          value: d,
                          child: Text(
                            NepaliCalendarService.formatNumber(
                              d,
                              useNepaliNumerals: prefs.useNepaliNumerals,
                            ),
                          ),
                        );
                      }),
                      onChanged: (v) {
                        if (v == null) return;
                        setState(() {
                          bsDay = v;
                          final ad = NepaliCalendarService.tryBsToAd(
                            bsYear,
                            bsMonth,
                            bsDay,
                          );
                          if (ad.isSupported) selectedAd = ad.value!;
                        });
                      },
                    ),
                    const SizedBox(height: 12),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: aura.primaryAccent.withValues(alpha: 0.10),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        convertedAdRes.isSupported
                            ? 'Gregorian Equivalent: ${DateFormat('EEEE, MMMM d, yyyy').format(convertedAdRes.value!)}'
                            : (convertedAdRes.error ?? 'Invalid BS date'),
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                  if (validationError != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      validationError!,
                      style: const TextStyle(
                        color: Colors.redAccent,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            FilledButton(
              key: const ValueKey('koshira_date_picker_confirm'),
              onPressed: () {
                if (useBs) {
                  final ad = NepaliCalendarService.tryBsToAd(
                    bsYear,
                    bsMonth,
                    bsDay,
                  );
                  if (!ad.isSupported) {
                    setState(() => validationError = ad.error);
                    return;
                  }
                  Navigator.pop(ctx, ad.value);
                } else {
                  Navigator.pop(ctx, selectedAd);
                }
              },
              child: const Text('Use Date'),
            ),
          ],
        );
      },
    ),
  );
}
