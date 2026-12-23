import 'package:regula/domain/cycle.dart';
import 'package:regula/domain/day.dart';
import 'package:regula/domain/records.dart';

// The rules and their reasons are in docs/prediction.md.

/// How many of the latest usable cycles count.
const usedCycleLimit = 12;

/// With fewer usable cycles there is no range.
const requiredCycles = 3;

/// The user is asked about cycles with more days than this.
const longCycleDays = 90;

/// The least number of days in a range, first and last day included.
const minRangeDays = 3;

const _lowerPercent = 20;
const _upperPercent = 80;

/// The user's answer about a cycle of more than [longCycleDays] days. Stored
/// by name. A cycle without an answer has no record.
enum LongCycleAnswer { include, exclude }

/// What the engine can say. Never a single expected day.
///
/// Holds health data and has no `toString` on purpose, see `records.dart`.
sealed class Prediction {
  const Prediction({required this.unansweredLongCycles});

  /// Cycles to ask the user about, oldest first. They do not count until they
  /// have an answer. A cycle that could not change the range is not here.
  final List<Cycle> unansweredLongCycles;
}

/// There is no range yet.
class NotEnoughCycles extends Prediction {
  const NotEnoughCycles({
    required this.available,
    required super.unansweredLongCycles,
  });

  /// Usable cycles so far.
  final int available;

  int get required => requiredCycles;
}

/// The days in which the next period may start.
class ExpectedRange extends Prediction {
  const ExpectedRange({
    required this.lastStart,
    required this.minDays,
    required this.maxDays,
    required this.usedCycles,
    required this.status,
    required super.unansweredLongCycles,
  });

  /// First day of the last period, from which the range is counted.
  final Day lastStart;

  /// Days from [lastStart] to the ends of the range. The cycle day of an end
  /// is one higher, because [lastStart] is day 1.
  final int minDays;
  final int maxDays;

  /// The cycles the range comes from, oldest first.
  final List<Cycle> usedCycles;

  final RangeStatus status;

  DayRange get range =>
      DayRange(lastStart.addDays(minDays), lastStart.addDays(maxDays));
}

/// Where today is relative to the range.
sealed class RangeStatus {
  const RangeStatus();
}

/// The range has not begun.
class RangeAhead extends RangeStatus {
  const RangeAhead({required this.daysUntilStart, required this.daysUntilEnd});

  /// 1 on the day before the first day of the range. A screen always shows it
  /// together with [daysUntilEnd]. Alone it reads like a single expected day.
  final int daysUntilStart;

  /// Days until the last day of the range.
  final int daysUntilEnd;
}

/// Today is in the range, first and last day included.
class RangeOpen extends RangeStatus {
  const RangeOpen();
}

/// The range is over and no new period is recorded.
class RangeEnded extends RangeStatus {
  const RangeEnded(this.daysSinceEnd);

  /// 1 on the day after the last day of the range.
  final int daysSinceEnd;
}

typedef PredictionEngine = Prediction Function({
  required List<Period> periods,
  required Day today,
  Map<Cycle, LongCycleAnswer> longCycleAnswers,
});

/// The entry point for the app. With predictions off it returns `null` and
/// never calls the [engine].
Prediction? predictIfEnabled({
  required bool enabled,
  required List<Period> periods,
  required Day today,
  Map<Cycle, LongCycleAnswer> longCycleAnswers = const {},
  PredictionEngine engine = predict,
}) => enabled
    ? engine(periods: periods, today: today, longCycleAnswers: longCycleAnswers)
    : null;

/// The engine. Only [predictIfEnabled] calls it, because that respects the
/// setting. A test finds other uses in `lib`.
///
/// [periods] can be in any order. Those that start after [today] are ignored.
/// A long cycle that is not in [longCycleAnswers] has no answer yet.
Prediction predict({
  required List<Period> periods,
  required Day today,
  Map<Cycle, LongCycleAnswer> longCycleAnswers = const {},
}) {
  final started = periods.where((p) => p.start <= today).toList();
  final used = <Cycle>[];
  final unanswered = <Cycle>[];
  for (final cycle in completedCycles(started).reversed) {
    if (used.length == usedCycleLimit) break;
    if (cycle.excludedFromPrediction) continue;
    if (cycle.length > longCycleDays) {
      final answer = longCycleAnswers[cycle];
      if (answer == null) unanswered.add(cycle);
      if (answer != LongCycleAnswer.include) continue;
    }
    used.add(cycle);
  }
  final unansweredLongCycles = unanswered.reversed.toList();

  final lastStart = lastPeriodStart(started, today);
  if (lastStart == null || used.length < requiredCycles) {
    return NotEnoughCycles(
      available: used.length,
      unansweredLongCycles: unansweredLongCycles,
    );
  }

  final (:min, :max) = lengthRange([for (final cycle in used) cycle.length]);
  return ExpectedRange(
    lastStart: lastStart,
    minDays: min,
    maxDays: max,
    usedCycles: used.reversed.toList(),
    status: _statusOn(today.difference(lastStart), min, max),
    unansweredLongCycles: unansweredLongCycles,
  );
}

RangeStatus _statusOn(int elapsed, int min, int max) {
  if (elapsed < min) {
    return RangeAhead(
      daysUntilStart: min - elapsed,
      daysUntilEnd: max - elapsed,
    );
  }
  if (elapsed > max) return RangeEnded(elapsed - max);
  return const RangeOpen();
}

/// The 20th percentile rounded down and the 80th rounded up. A range with
/// fewer than [minRangeDays] days grows by one day on both sides.
({int min, int max}) lengthRange(List<int> lengths) {
  final sorted = [...lengths]..sort();
  var min = percentileHundredths(sorted, _lowerPercent) ~/ 100;
  var max = (percentileHundredths(sorted, _upperPercent) + 99) ~/ 100;
  while (max - min + 1 < minRangeDays) {
    min--;
    max++;
  }
  return (min: min, max: max);
}

/// The percentile of [sorted] times 100, linear between the two nearest
/// values. Position `percent / 100 * (n - 1)`, the first value is at 0.
///
/// Whole numbers keep it exact. With doubles, a tiny error could push a bound
/// to the next day when it is rounded.
int percentileHundredths(List<int> sorted, int percent) {
  final position = percent * (sorted.length - 1);
  final index = position ~/ 100;
  final rest = position % 100;
  final value = sorted[index] * 100;
  return rest == 0 ? value : value + rest * (sorted[index + 1] - sorted[index]);
}
