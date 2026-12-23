import 'package:regula/domain/day.dart';
import 'package:regula/domain/records.dart';

/// The days from the first day of one period to the first day of the next.
///
/// Two cycles are equal if their dates are. After a date changes it is another
/// cycle, so an answer the user gave about the old one does not carry over.
///
/// Holds health data and has no `toString` on purpose, see `records.dart`.
class Cycle {
  const Cycle({
    required this.start,
    required this.nextStart,
    required this.excludedFromPrediction,
  });

  final Day start;

  /// First day of the next period. It is not part of this cycle.
  final Day nextStart;

  /// Follows from the marks on the periods at both ends.
  final bool excludedFromPrediction;

  /// Days from [start] to [nextStart].
  int get length => nextStart.difference(start);

  @override
  bool operator ==(Object other) =>
      other is Cycle && other.start == start && other.nextStart == nextStart;

  @override
  int get hashCode => Object.hash(start, nextStart);
}

/// All cycles that have an end, oldest first. The cycle after the last period
/// is still running and is not in the list.
List<Cycle> completedCycles(List<Period> periods) {
  final sorted = [...periods]..sort((a, b) => a.start.compareTo(b.start));
  return [
    for (var i = 1; i < sorted.length; i++)
      Cycle(
        start: sorted[i - 1].start,
        nextStart: sorted[i].start,
        excludedFromPrediction: _isExcluded(sorted[i - 1], sorted[i]),
      ),
  ];
}

/// Whether the cycle from [first] to [next] is excluded. This is the only place
/// that decides it. Whether one mark takes out one cycle or two is still open,
/// see docs/prediction.md.
bool _isExcluded(Period first, Period next) =>
    first.excludedFromPrediction || next.excludedFromPrediction;

/// First day of the last period that has started by [today], or `null`.
Day? lastPeriodStart(List<Period> periods, Day today) {
  Day? last;
  for (final Period(:start) in periods) {
    if (start <= today && (last == null || start > last)) last = start;
  }
  return last;
}

/// Day number of [today] in its cycle, or `null` before the first period. The
/// first day of a period is day 1. It does not depend on predictions.
int? cycleDay(List<Period> periods, Day today) {
  final start = lastPeriodStart(periods, today);
  return start == null ? null : today.difference(start) + 1;
}
