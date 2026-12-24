import 'package:flutter_test/flutter_test.dart';
import 'package:regula/domain/day.dart';
import 'package:regula/domain/patterns.dart';

import 'pattern_diaries.dart';

/// How many of the diaries have at least one pattern.
({int found, int compared}) measure(
  Iterable<int> seeds, {
  int? length,
  double carryOver = 0,
}) {
  var found = 0;
  var compared = 0;
  for (final seed in seeds) {
    final report = findPatterns(
      unrelatedDiary(seed, length: length, carryOver: carryOver),
      Day(2026, 12, 23),
    );
    compared += report.comparedCount;
    if (report.patterns.isNotEmpty) found++;
  }
  return (found: found, compared: compared);
}

void main() {
  test('200 unrelated diaries: a pattern in fewer than 10 percent', () {
    final watch = Stopwatch()..start();
    final result = measure(Iterable.generate(200, (i) => i + 1));
    report(
      '${result.found} of 200 diaries with a pattern, '
      '${result.compared} comparisons, ${watch.elapsedMilliseconds} ms',
    );
    // Enough was compared to be able to go wrong.
    expect(result.compared, greaterThan(200 * 20));
    expect(result.found, lessThan(20));
  });

  // The rule of the task holds for days that do not depend on each other. Real
  // days do. docs/patterns.md says how fast the share grows.
  test('days that resemble the day before a little: still below', () {
    final result = measure(
      Iterable.generate(200, (i) => i + 1),
      carryOver: 0.3,
    );
    report('${result.found} of 200 diaries, each day 0.3 like the last');
    expect(result.found, lessThan(20));
  });

  // Each rule that counted a symptom as absent because of "no symptoms" found
  // relations that are not there. docs/patterns.md has the numbers.
  test('"no symptoms" adds no pattern between unrelated symptoms', () {
    int found({
      required double form,
      required double chosen,
      int symptoms = 3,
    }) {
      var found = 0;
      for (var seed = 1; seed <= 100; seed++) {
        final result = findPatterns(
          symptomDiary(seed, symptoms: symptoms, form: form, chosen: chosen),
          Day(2026, 12, 23),
        );
        if (result.patterns.isNotEmpty) found++;
      }
      return found;
    }

    for (final (form, choices) in [
      (1.0, [0.5, 1.0]),
      (0.5, [0.5, 1.0]),
      (0.2, [1.0]),
      (0.0, [0.5, 1.0]),
    ]) {
      final never = found(form: form, chosen: 0);
      report('form on $form of the days: $never of 100 diaries');
      expect(never, lessThan(10));
      for (final chosen in choices) {
        expect(
          found(form: form, chosen: chosen),
          lessThanOrEqualTo(never),
          reason: 'form $form, chosen $chosen',
        );
      }
    }
    // Only quick labels, the form was never filled in.
    expect(found(form: 0, chosen: 0, symptoms: 2), 0);
  });
}

/// Shows the measurement in the test output. The diaries are made up.
// ignore: avoid_print
void report(String message) => print(message);
