import 'package:regula/domain/day.dart';
import 'package:regula/domain/records.dart';

/// Five-day periods with these first days. [excluded] holds list positions.
List<Period> periodsFrom(List<Day> starts, {Set<int> excluded = const {}}) => [
  for (final (i, start) in starts.indexed)
    Period(
      id: i + 1,
      start: start,
      end: start.addDays(4),
      excludedFromPrediction: excluded.contains(i),
      note: null,
    ),
];

/// First days so that the cycles have these [lengths] and the last period
/// starts on [last].
List<Day> startsBefore(Day last, List<int> lengths) {
  final starts = [last];
  for (final length in lengths.reversed) {
    starts.insert(0, starts.first.addDays(-length));
  }
  return starts;
}
