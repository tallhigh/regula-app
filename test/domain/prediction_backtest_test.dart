import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../tool/prediction_backtest.dart';

void main() {
  test('docs/prediction.md holds the current measurement', () {
    final document = File(backtestDocument).readAsStringSync();
    expect(
      withSection(document, backtestSection()),
      document,
      reason: 'Run: dart tool/prediction_backtest.dart',
    );
  });

  test('counts steps inside, before and after the range', () {
    // The ranges are 29 to 31, 30 to 32 and 29 to 31 days.
    final result = backtest([
      [30, 30, 30, 33, 28, 30],
    ], longCycles: null);
    expect(result.steps, 6);
    expect(result.withoutRange, 3);
    expect((result.before, result.inside, result.after), (1, 1, 1));
    expect(result.rangeDays, 9);
  });

  test('the profiles differ as intended', () {
    final [regular, irregular, growing] = [
      for (final p in profiles) p.generate(),
    ];
    int spread(List<List<int>> people) {
      final all = people.expand((l) => l).toList()..sort();
      return all.last - all.first;
    }

    expect(spread(regular), lessThan(15));
    expect(spread(irregular), greaterThan(60));
    for (final lengths in growing) {
      expect(lengths.last - lengths.first, greaterThan(10));
    }
  });
}
