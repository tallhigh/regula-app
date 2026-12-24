import 'package:flutter_test/flutter_test.dart';
import 'package:regula/domain/pattern_statistics.dart';

import 'pattern_diaries.dart';

/// The exact p value of two groups, by going through every way to choose the
/// first group.
double exactP(List<int> first, List<int> second) {
  final all = [...first, ...second];
  int spread(int sum) {
    final rest = all.fold(0, (a, b) => a + b) - sum;
    return sum * sum * second.length + rest * rest * first.length;
  }

  final target = spread(first.fold(0, (a, b) => a + b));
  var reached = 0;
  var ways = 0;
  void choose(int from, int open, int sum) {
    if (open == 0) {
      ways++;
      if (spread(sum) >= target) reached++;
      return;
    }
    for (var i = from; i <= all.length - open; i++) {
      choose(i + 1, open - 1, sum + all[i]);
    }
  }

  choose(0, first.length, 0);
  return reached / ways;
}

GroupedDays grouped(List<List<int>> groups) => GroupedDays([
  for (final group in groups)
    [for (var v = 0; v < 6; v++) group.where((x) => x == v).length],
]);

/// The same test by shuffling the days one by one.
double shuffledP(List<List<int>> groups, int repeats, Numbers numbers) {
  final all = [for (final group in groups) ...group];
  double spread(List<int> days) {
    var from = 0;
    var result = 0.0;
    for (final group in groups) {
      final sum = days.skip(from).take(group.length).fold(0, (a, b) => a + b);
      result += sum * sum / group.length;
      from += group.length;
    }
    return result;
  }

  final target = spread(all) - 1e-9;
  var reached = 0;
  for (var i = 0; i < repeats; i++) {
    for (var j = all.length - 1; j > 0; j--) {
      final k = numbers.below(j + 1);
      final value = all[j];
      all[j] = all[k];
      all[k] = value;
    }
    if (spread(all) >= target) reached++;
  }
  return reached / repeats;
}

void main() {
  test('sums and sizes', () {
    final days = grouped([
      [0, 5, 5],
      [1, 2],
    ]);
    expect(days.sizes, [3, 2]);
    expect(days.sums, [10, 3]);
    expect(days.days, 5);
  });

  test('a difference of exactly the limit counts', () {
    // 3.0 - 2.2 is a little less than 0.8 with doubles.
    expect(3.0 - 2.2 >= 0.8, isFalse);
    final days = grouped([
      [3, 3, 3, 3, 3],
      [2, 2, 2, 2, 3],
    ]);
    expect(days.differsBy(8), isTrue);
    expect(days.differsBy(9), isFalse);
  });

  test('the order of the groups does not matter for the difference', () {
    expect(
      grouped([
        [1, 1],
        [2, 2],
      ]).differsBy(8),
      isTrue,
    );
  });

  test('knows whether another spread could reach the limit', () {
    final rare = grouped([
      [0, 0, 0, 0, 0, 0, 0, 0, 0, 0],
      [3, 0, 0, 0, 0, 0, 0, 0, 0, 0],
    ]);
    expect(rare.canDifferBy(3), isTrue);
    expect(rare.canDifferBy(4), isFalse);
    // The groups have the same mean, but they need not.
    final mixed = grouped([
      [0, 3],
      [3, 0],
    ]);
    expect(mixed.differsBy(5), isFalse);
    expect(mixed.canDifferBy(30), isTrue);
  });

  group('permutation test', () {
    test('is close to the exact value', () {
      for (final (a, b) in [
        ([0, 1, 1, 2, 3], [2, 3, 3, 4, 5, 3]),
        ([0, 0, 1, 0, 2, 0, 1], [0, 3, 1, 2, 0, 0, 3, 2]),
        ([1, 2, 3, 4, 5], [1, 2, 3, 4, 5]),
        ([5, 5, 5, 5, 4], [0, 0, 1, 0, 0, 5]),
      ]) {
        final exact = exactP(a, b);
        final test = PermutationTest(20, repeats: 100000);
        expect(test.pValue(grouped([a, b])), closeTo(exact, 0.006));
      }
    });

    test('is close to shuffling the days, with three groups', () {
      final numbers = Numbers(5);
      for (var i = 0; i < 6; i++) {
        final groups = [
          for (final (size, shift) in [(12, 0), (30, i % 2), (9, 0)])
            [
              for (var d = 0; d < size; d++)
                (numbers.below(5) + shift).clamp(0, 5),
            ],
        ];
        expect(
          PermutationTest(60, repeats: 40000).pValue(grouped(groups)),
          closeTo(shuffledP(groups, 40000, numbers), 0.015),
        );
      }
    });

    test('never gives 0, and gives 1 if all values are equal', () {
      final test = PermutationTest(100);
      final clear = grouped([List.filled(40, 0), List.filled(40, 5)]);
      expect(test.pValue(clear), 1 / 2001);
      final flat = grouped([List.filled(5, 2), List.filled(9, 2)]);
      expect(test.pValue(flat), 1);
    });

    test('gives the same value every time', () {
      final days = grouped([
        [0, 1, 1, 2, 3],
        [2, 3, 3, 1, 5, 3],
      ]);
      final first = PermutationTest(11).pValue(days);
      final test = PermutationTest(500)
        ..pValue(
          grouped([
            [1, 2],
            [3, 4],
          ]),
        );
      expect(test.pValue(days), first);
    });

    test('stopping early changes no value at or below the level', () {
      final numbers = Numbers(9);
      var below = 0;
      for (var i = 0; i < 300; i++) {
        final days = grouped([
          [for (var d = 0; d < 15; d++) numbers.below(5)],
          [for (var d = 0; d < 25; d++) numbers.below(5) + i % 2],
        ]);
        final test = PermutationTest(40);
        final full = test.pValue(days);
        final stopped = test.pValue(days, level: 0.05);
        if (full <= 0.05) below++;
        expect(stopped, full <= 0.05 ? full : 1);
      }
      expect(below, greaterThan(30));
    });

    test('works with the days of thirty years', () {
      final days = grouped([
        [for (var d = 0; d < 5000; d++) d % 6],
        [for (var d = 0; d < 6000; d++) d % 6],
      ]);
      expect(PermutationTest(11000).pValue(days), greaterThan(0.5));
    });
  });

  group('Benjamini-Hochberg', () {
    test('known limit: one clear result among more than 100 is lost', () {
      final smallest = 1 / (1 + PermutationTest(1).repeats);
      expect(smallest, 1 / 2001);
      double alone(int others) =>
          adjustedPValues([smallest, ...List.filled(others, 1)]).first;
      expect(alone(99), lessThan(0.05));
      expect(alone(100), greaterThan(0.05));
    });

    test('a known example, in any order', () {
      final adjusted = adjustedPValues([0.04, 0.005, 0.03, 0.8]);
      expect(adjusted[1], closeTo(0.02, 1e-12));
      expect(adjusted[2], closeTo(0.04 * 4 / 3, 1e-12));
      expect(adjusted[0], closeTo(0.04 * 4 / 3, 1e-12));
      expect(adjusted[3], closeTo(0.8, 1e-12));
    });

    test('nothing, one value and equal values', () {
      expect(adjustedPValues([]), isEmpty);
      expect(adjustedPValues([0.03]), [0.03]);
      expect(adjustedPValues([0.02, 0.02]), [0.02, 0.02]);
    });
  });
}
