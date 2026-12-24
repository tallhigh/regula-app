import 'package:regula/core/regional_format.dart';
import 'package:regula/domain/day.dart';
import 'package:regula/domain/records.dart';
import 'package:regula/features/calendar/calendar_data.dart';
import 'package:regula/l10n/generated/app_localizations.dart';
import 'package:regula/ui/components/flow_bar.dart';

/// What the screen reader says about [day]: its date and everything the
/// drawing shows. [record] is null while the month is being read.
///
/// After its last day the [expected] range is no longer spoken of, as on Today.
String spokenDay(
  AppLocalizations l10n,
  RegionalFormat format,
  Day day,
  CalendarDay? record, {
  required Day today,
  required DayRange? expected,
}) => [
  format.weekdayDate(day.year, day.month, day.day),
  if (day == today) l10n.calendarDayToday,
  if (record != null) ..._status(l10n, record, isPast: day <= today),
  if (expected != null && expected.contains(day) && today <= expected.end)
    l10n.calendarDayExpected,
].reduce(l10n.calendarDayParts);

List<String> _status(
  AppLocalizations l10n,
  CalendarDay record, {
  required bool isPast,
}) {
  final parts = [
    switch (record.level) {
      null => record.isMarked ? l10n.calendarDayBleedingNoLevel : null,
      Bleeding.none => l10n.calendarDayNoBleeding,
      final level => l10n.calendarDayBleeding(flowLabels(l10n)[level.index]),
    },
    switch (record.symptom) {
      null => null,
      1 => l10n.calendarDaySymptom(l10n.severityMild),
      2 => l10n.calendarDaySymptom(l10n.severityModerate),
      3 => l10n.calendarDaySymptom(l10n.severityStrong),
      _ => l10n.calendarDaySymptomNoLevel,
    },
  ].nonNulls.toList();
  if (parts.isNotEmpty) return parts;
  if (record.hasRecord) return [l10n.calendarDayRecorded];
  // Nobody expects a record on a day that has not come.
  return isPast ? [l10n.calendarDayNotRecorded] : const [];
}
