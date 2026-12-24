import 'package:regula/core/regional_format.dart';
import 'package:regula/domain/day.dart';
import 'package:regula/features/today/today_texts.dart';
import 'package:regula/l10n/generated/app_localizations.dart';

/// For example `24 Kasım`, with the year if it is not the one of [today].
String dateText(RegionalFormat format, Day day, Day today) =>
    day.year == today.year
    ? dayText(format, day)
    : format.date(day.year, day.month, day.day);

/// For example `24-28 Kasım`, with the years if one is not the one of [today].
String datesText(
  AppLocalizations l10n,
  RegionalFormat format,
  DayRange range,
  Day today,
) {
  if (range.start.year == today.year && range.end.year == today.year) {
    return daysText(l10n, format, range);
  }
  String full(Day day) => format.date(day.year, day.month, day.day);
  return range.start == range.end
      ? full(range.start)
      : l10n.dateSpan(full(range.start), full(range.end));
}

/// Some days or periods in one sentence. Days in a row become one range.
String dateListText(
  AppLocalizations l10n,
  RegionalFormat format,
  Iterable<DayRange> ranges,
  Day today,
) {
  final joined = <DayRange>[];
  for (final range
      in ranges.toList()..sort((a, b) => a.start.compareTo(b.start))) {
    if (joined.isNotEmpty && range.start.difference(joined.last.end) <= 1) {
      joined.last = joined.last.span(range);
    } else {
      joined.add(range);
    }
  }
  return [for (final range in joined) datesText(l10n, format, range, today)]
      .reduce(l10n.calendarDayParts);
}
