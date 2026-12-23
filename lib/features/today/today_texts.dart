import 'package:regula/core/regional_format.dart';
import 'package:regula/domain/cycle.dart';
import 'package:regula/domain/day.dart';
import 'package:regula/domain/prediction.dart';
import 'package:regula/features/today/today_data.dart';
import 'package:regula/l10n/generated/app_localizations.dart';

/// For so many days after the range the text says when it ended.
const countedDaysAfterRange = 7;

/// The sentence about the range and the smaller lines below it.
class RangeTexts {
  const RangeTexts(this.title, this.details);

  final String title;
  final List<String> details;
}

/// What the screen says about [prediction]. A day in the future is only ever
/// named as one of the two ends of the range.
RangeTexts rangeTexts(
  AppLocalizations l10n,
  RegionalFormat format,
  TodayData data,
  Prediction prediction,
) {
  switch (prediction) {
    case NotEnoughCycles(:final available, :final required):
      return RangeTexts(l10n.todayNotEnough(required), [
        l10n.todayCyclesSoFar(available),
      ]);
    case ExpectedRange(:final range, :final status):
      final start = dayText(format, range.start);
      final end = dayText(format, range.end);
      final reason = _reason(l10n, data, prediction);
      return switch (status) {
        RangeAhead() => RangeTexts(
          data.periodDay == null
              ? l10n.todayRange(start, end)
              : l10n.todayNextRange(start, end),
          [reason],
        ),
        RangeOpen() => RangeTexts(l10n.todayRangeOpen, [
          l10n.todayRange(start, end),
          reason,
        ]),
        RangeEnded(:final daysSinceEnd) => RangeTexts(
          daysSinceEnd > countedDaysAfterRange
              ? l10n.todayRangeEnded
              : l10n.todayRangeEndedAgo(daysSinceEnd),
          [l10n.todayRangeEndedDetail],
        ),
      };
  }
}

String _reason(AppLocalizations l10n, TodayData data, ExpectedRange range) {
  final used = range.usedCycles;
  final lengths = [for (final cycle in used) cycle.length]..sort();
  final (min, max) = (lengths.first, lengths.last);
  if (min == max) return l10n.todayReasonSame(used.length, min);
  // "Your last 6 cycles" is wrong if one of them does not count.
  final completed = completedCycles([
    for (final period in data.periods)
      if (period.start <= data.day) period,
  ]);
  final areLast = completed[completed.length - used.length] == used.first;
  return areLast
      ? l10n.todayReason(used.length, min, max)
      : l10n.todayReasonCounted(used.length, min, max);
}

/// For example `24 Kasım`.
String dayText(RegionalFormat format, Day day) =>
    format.dayMonthLong(day.month, day.day);

/// For example `24-28 Kasım`, or `28 Kasım - 2 Aralık` across two months.
String daysText(AppLocalizations l10n, RegionalFormat format, DayRange range) {
  final start = dayText(format, range.start);
  final end = dayText(format, range.end);
  if (range.start == range.end) return start;
  if (range.start.month == range.end.month &&
      range.start.year == range.end.year) {
    if (_joined(start, end) case final joined?) return joined;
  }
  return l10n.dateSpan(start, end);
}

final _digit = RegExp(r'\p{Nd}', unicode: true);
final _number = RegExp(r'^\p{Nd}+$', unicode: true);

/// Two days of one month as one text, wherever the language puts the number.
/// Null if they differ in more than that.
String? _joined(String a, String b) {
  final shorter = a.length < b.length ? a.length : b.length;
  var head = 0;
  while (head < shorter && a[head] == b[head]) {
    head++;
  }
  while (head > 0 && _digit.hasMatch(a[head - 1])) {
    head--;
  }
  var tail = 0;
  while (tail < shorter - head &&
      a[a.length - 1 - tail] == b[b.length - 1 - tail]) {
    tail++;
  }
  while (tail > 0 && _digit.hasMatch(a[a.length - tail])) {
    tail--;
  }
  final first = a.substring(head, a.length - tail);
  final last = b.substring(head, b.length - tail);
  if (!_number.hasMatch(first) || !_number.hasMatch(last)) return null;
  return '${a.substring(0, head)}$first-$last${a.substring(a.length - tail)}';
}
