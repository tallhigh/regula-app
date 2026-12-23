import 'package:flutter_test/flutter_test.dart';
import 'package:regula/domain/cycle.dart';
import 'package:regula/domain/day.dart';

import 'periods.dart';

void main() {
  List<int> lengths(List<Day> starts) =>
      completedCycles(periodsFrom(starts)).map((c) => c.length).toList();

  test('a cycle runs from one first day to the next first day', () {
    // First days as drawn on the patterns screen.
    expect(
      lengths([
        Day(2026, 4, 13),
        Day(2026, 5, 17),
        Day(2026, 6, 27),
        Day(2026, 7, 26),
        Day(2026, 9, 11),
        Day(2026, 10, 17),
        Day(2026, 11, 24),
      ]),
      [34, 41, 29, 47, 36, 38],
    );
  });

  test('the period that is running does not complete a cycle', () {
    expect(lengths([]), isEmpty);
    expect(lengths([Day(2026, 11, 24)]), isEmpty);
    expect(lengths([Day(2026, 10, 17), Day(2026, 11, 24)]), [38]);
  });

  test('the order of the input does not matter and is left alone', () {
    final periods = periodsFrom([
      Day(2026, 11, 24),
      Day(2026, 9, 11),
      Day(2026, 10, 17),
    ]);
    expect(completedCycles(periods).map((c) => c.length), [36, 38]);
    expect(periods.first.start, Day(2026, 11, 24));
  });

  test('clock changes do not add or lose a day', () {
    // Across the changes in the EU, the US and (until 2016) Turkey.
    expect(lengths([Day(2026, 3, 15), Day(2026, 4, 14)]), [30]);
    expect(lengths([Day(2026, 3, 1), Day(2026, 3, 31)]), [30]);
    expect(lengths([Day(2026, 10, 10), Day(2026, 11, 9)]), [30]);
    expect(lengths([Day(2016, 3, 13), Day(2016, 4, 12)]), [30]);
  });

  test('leap years', () {
    expect(lengths([Day(2028, 2, 10), Day(2028, 3, 11)]), [30]);
    expect(lengths([Day(2027, 2, 10), Day(2027, 3, 11)]), [29]);
    expect(lengths([Day(2028, 1, 31), Day(2028, 2, 29)]), [29]);
    expect(lengths([Day(2100, 2, 10), Day(2100, 3, 11)]), [29]);
  });

  test('year change', () {
    expect(lengths([Day(2026, 12, 10), Day(2027, 1, 14)]), [35]);
  });

  test('a marked period excludes only the cycle it starts', () {
    final cycles = completedCycles(
      periodsFrom(
        [
          Day(2026, 1, 1),
          Day(2026, 2, 1),
          Day(2026, 3, 1),
          Day(2026, 4, 1),
          Day(2026, 5, 1),
        ],
        excluded: {2},
      ),
    );
    expect(cycles.map((c) => c.excludedFromPrediction), [
      false,
      false,
      true,
      false,
    ]);
  });

  test('marks on the first, on the last and on two periods in a row', () {
    List<bool> excluded(Set<int> marked) => [
      for (final cycle in completedCycles(
        periodsFrom([
          Day(2026, 1, 1),
          Day(2026, 2, 1),
          Day(2026, 3, 1),
          Day(2026, 4, 1),
        ], excluded: marked),
      ))
        cycle.excludedFromPrediction,
    ];
    expect(excluded({0}), [true, false, false]);
    // The cycle that the last period starts is still running.
    expect(excluded({3}), [false, false, false]);
    expect(excluded({1, 2}), [false, true, true]);
  });

  group('cycle day', () {
    final periods = periodsFrom([Day(2026, 11, 24), Day(2026, 10, 17)]);

    test('the first day of the last period is day 1', () {
      expect(cycleDay(periods, Day(2026, 11, 24)), 1);
      expect(cycleDay(periods, Day(2026, 12, 22)), 29);
      expect(cycleDay(periods, Day(2027, 1, 1)), 39);
    });

    test('periods after today are ignored', () {
      expect(cycleDay(periods, Day(2026, 11, 23)), 38);
    });

    test('there is none before the first period', () {
      expect(cycleDay(periods, Day(2026, 10, 16)), isNull);
      expect(cycleDay([], Day(2026, 10, 16)), isNull);
    });
  });
}
