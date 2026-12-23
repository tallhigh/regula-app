import 'dart:math';

/// The days of a comparison, counted by group and by value.
///
/// `counts[g][v]` is the number of days in group `g` with the value `v`. All
/// sums are whole numbers, so rounding never decides a comparison.
class GroupedDays {
  GroupedDays(this.counts)
    : sizes = [for (final group in counts) group.fold(0, (a, b) => a + b)],
      sums = [
        for (final group in counts)
          group.indexed.fold(0, (sum, entry) => sum + entry.$1 * entry.$2),
      ];

  final List<List<int>> counts;
  final List<int> sizes;
  final List<int> sums;

  int get days => sizes.fold(0, (a, b) => a + b);

  /// Whether the means of two groups are at least [tenths] / 10 apart.
  bool differsBy(int tenths) =>
      _anyPair((a, b) => _apart(sums[a], sizes[a], sums[b], sizes[b], tenths));

  /// Whether [differsBy] could be true if the same values were spread over the
  /// same groups in another way. It does not look at who has which value.
  bool canDifferBy(int tenths) {
    final values = [
      for (var v = 0; v < counts.first.length; v++)
        for (final group in counts)
          for (var i = 0; i < group[v]; i++) v,
    ];
    int sum(Iterable<int> part) => part.fold(0, (a, b) => a + b);
    return _anyPair(
      (a, b) => _apart(
        sum(values.skip(values.length - sizes[a])),
        sizes[a],
        sum(values.take(sizes[b])),
        sizes[b],
        tenths,
      ),
    );
  }

  bool _anyPair(bool Function(int a, int b) test) {
    for (var a = 0; a < sizes.length; a++) {
      for (var b = 0; b < sizes.length; b++) {
        if (a != b && test(a, b)) return true;
      }
    }
    return false;
  }

  static bool _apart(int sumA, int sizeA, int sumB, int sizeB, int tenths) =>
      10 * (sumA * sizeB - sumB * sizeA) >= tenths * sizeA * sizeB;
}

/// Permutation tests with a fixed seed. Every test starts from the same seed,
/// so its result does not depend on which other tests run.
class PermutationTest {
  /// [maxDays] is the largest number of days in one test.
  PermutationTest(int maxDays, {this.repeats = 2000, this.seed = 20261224})
    : _logFactorial = List.filled(maxDays + 1, 0) {
    for (var i = 2; i <= maxDays; i++) {
      _logFactorial[i] = _logFactorial[i - 1] + log(i);
    }
  }

  final int repeats;
  final int seed;
  final List<double> _logFactorial;

  /// How likely group means this far apart are if the groups do not matter:
  /// `(1 + shuffles at least as far apart) / (1 + repeats)`.
  ///
  /// "How far apart" is the sum of squares between the groups. With two groups
  /// this ranks the shuffles like the difference of the means does.
  ///
  /// Stops as soon as the result is sure to be above [level] and returns 1.
  ///
  /// A shuffle of the days is only seen through its counts. They are drawn
  /// directly, with the same probabilities, so the time does not grow with the
  /// number of days.
  double pValue(GroupedDays observed, {double level = 1}) {
    final sizes = observed.sizes;
    final groups = sizes.length;
    final values = observed.counts.first.length;
    final totals = [
      for (var v = 0; v < values; v++)
        observed.counts.fold(0, (sum, group) => sum + group[v]),
    ];
    final days = observed.days;
    final allSums = observed.sums.fold(0, (a, b) => a + b);
    // Sum of squares between groups times the product of all sizes, without
    // the part that is the same in every shuffle.
    final weights = [
      for (var g = 0; g < groups; g++)
        [
          for (var h = 0; h < groups; h++)
            if (h != g) sizes[h],
        ].fold(1, (a, b) => a * b),
    ];
    var target = 0;
    for (var g = 0; g < groups; g++) {
      target += observed.sums[g] * observed.sums[g] * weights[g];
    }

    var state = seed;
    var reached = 0;
    final left = List.filled(values, 0);
    for (var i = 0; i < repeats; i++) {
      left.setAll(0, totals);
      var daysLeft = days;
      var sumLeft = allSums;
      var spread = 0;
      for (var g = 0; g < groups - 1; g++) {
        var open = sizes[g];
        var pool = daysLeft;
        var sum = 0;
        for (var v = 0; v < values && open > 0; v++) {
          final marked = left[v];
          if (marked == 0) continue;
          var drawn = open;
          if (marked < pool) {
            state = state * 48271 % 2147483647;
            drawn = _draw(state / 2147483647, pool, marked, open);
          }
          left[v] -= drawn;
          pool -= marked;
          open -= drawn;
          sum += v * drawn;
        }
        spread += sum * sum * weights[g];
        sumLeft -= sum;
        daysLeft -= sizes[g];
      }
      spread += sumLeft * sumLeft * weights.last;
      if (spread >= target) {
        reached++;
        if ((1 + reached) / (1 + repeats) > level) return 1;
      }
    }
    return (1 + reached) / (1 + repeats);
  }

  /// How many of [marked] days are among [open] days taken from [pool]
  /// (hypergeometric). Walks from the most likely number to both sides until
  /// the probabilities add up to [u].
  int _draw(double u, int pool, int marked, int open) {
    final f = _logFactorial;
    final rest = pool - marked;
    final lowest = max(0, open - rest);
    final highest = min(open, marked);
    final middle = ((open + 1) * (marked + 1)) ~/ (pool + 2);
    final atMiddle = exp(
      f[marked] -
          f[middle] -
          f[marked - middle] +
          f[rest] -
          f[open - middle] -
          f[rest - open + middle] -
          f[pool] +
          f[open] +
          f[pool - open],
    );
    var remaining = u - atMiddle;
    if (remaining < 0) return middle;
    var (up, down) = (middle, middle);
    var (atUp, atDown) = (atMiddle, atMiddle);
    while (up < highest || down > lowest) {
      if (up < highest) {
        atUp *=
            (marked - up) * (open - up) / ((up + 1) * (rest - open + up + 1));
        up++;
        remaining -= atUp;
        if (remaining < 0) return up;
      }
      if (down > lowest) {
        atDown *=
            down *
            (rest - open + down) /
            ((marked - down + 1) * (open - down + 1));
        down--;
        remaining -= atDown;
        if (remaining < 0) return down;
      }
    }
    // Only a rounding error in the last digits leads here.
    return middle;
  }
}

/// Benjamini-Hochberg: the adjusted values of [pValues], in the same order.
List<double> adjustedPValues(List<double> pValues) {
  final order = [for (var i = 0; i < pValues.length; i++) i]
    ..sort((a, b) => pValues[a].compareTo(pValues[b]));
  final adjusted = List.filled(pValues.length, 1.0);
  var smallest = 1.0;
  for (var rank = order.length; rank >= 1; rank--) {
    final i = order[rank - 1];
    smallest = min(smallest, pValues[i] * order.length / rank);
    adjusted[i] = smallest;
  }
  return adjusted;
}
