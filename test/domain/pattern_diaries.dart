import 'dart:math';

import 'package:regula/domain/day.dart';
import 'package:regula/domain/patterns.dart';
import 'package:regula/domain/records.dart';

import 'periods.dart';

/// Seeded numbers (Park-Miller), the same on every machine and Dart version.
class Numbers {
  Numbers(int seed) : _state = seed * 7919 + 1;

  int _state;

  double uniform() {
    _state = _state * 48271 % 2147483647;
    return _state / 2147483647;
  }

  int below(int end) => (uniform() * end).floor();

  bool chance(double p) => uniform() < p;

  double bell() {
    var sum = -6.0;
    for (var i = 0; i < 12; i++) {
      sum += uniform();
    }
    return sum;
  }
}

/// The example of `design/png/Pattern-Detail.png`: 44 nights, each with the
/// pain of the day after. Both are in the record of the morning the night ended
/// on. The day after that has other pain, which must not be used.
///
/// 37 / 11 = 3.4, 44 / 19 = 2.3 and 22 / 14 = 1.6.
PatternRecords designExample({Day? first}) {
  final nights = [
    for (final pain in [3, 4, 3, 4, 3, 3, 4, 3, 4, 3, 3]) (5 * 60 + 45, pain),
    for (var i = 0; i < 19; i++) (i.isEven ? 360 : 450, i < 6 ? 3 : 2),
    for (var i = 0; i < 14; i++) (451 + i, i < 8 ? 2 : 1),
  ];
  final start = first ?? Day(2026, 8, 1);
  return PatternRecords(
    periods: const [],
    dayLogs: [
      for (final (i, (sleep, pain)) in nights.indexed) ...[
        DayLog(day: start.addDays(i * 3), sleepMinutes: sleep, pain: pain),
        DayLog(day: start.addDays(i * 3 + 1), pain: 5 - pain),
      ],
    ],
    labels: const [],
    dayLabels: const [],
    medications: const [],
    medicationLogs: const [],
  );
}

PatternLabel severityLabel(int id, {bool enabled = true}) =>
    PatternLabel(id: id, key: null, kind: LabelKind.severity, enabled: enabled);

PatternLabel presenceLabel(int id) =>
    PatternLabel(id: id, key: null, kind: LabelKind.presence, enabled: true);

PatternMedication medication(int id) =>
    PatternMedication(id: id, enabled: true);

/// A diary in which nothing is related to anything else.
///
/// With [carryOver] above 0 each day also resembles the day before. The rows
/// are still made separately, so there is no relation between them.
///
/// On a filled day without a label the user chose "no symptoms".
PatternRecords unrelatedDiary(
  int seed, {
  int? length,
  int? symptoms,
  double carryOver = 0,
  Day? last,
}) {
  final numbers = Numbers(seed);
  final days = length ?? 30 + numbers.below(336);
  final end = last ?? Day(2026, 12, 23);
  final first = end.addDays(1 - days);
  final symptomCount = symptoms ?? 2 + numbers.below(6);
  final triggers = 1 + numbers.below(3);
  final medications = 1 + numbers.below(2);

  final fresh = sqrt(1 - carryOver * carryOver);
  List<double> row() {
    final values = [numbers.bell()];
    while (values.length < days) {
      values.add(carryOver * values.last + fresh * numbers.bell());
    }
    return values;
  }

  final filledShare = 0.4 + 0.6 * numbers.uniform();
  final filled = [for (var i = 0; i < days; i++) numbers.chance(filledShare)];
  final (pain, mood, sleep) = (row(), row(), row());
  int? unless(double p, int value) => numbers.chance(p) ? null : value;

  final starts = <Day>[];
  for (
    var day = first.addDays(numbers.below(20));
    day <= end;
    day = day.addDays(21 + numbers.below(35))
  ) {
    starts.add(day);
  }

  final dayLabels = <DayLabel>[];
  for (var id = 1; id <= symptomCount + triggers; id++) {
    final values = row();
    final limit = 1.3 * numbers.uniform();
    for (var i = 0; i < days; i++) {
      if (!filled[i] || values[i] < limit) continue;
      dayLabels.add(
        DayLabel(
          day: first.addDays(i),
          labelId: id,
          severity: id <= symptomCount
              ? (1 + ((values[i] - limit) * 2).floor()).clamp(1, 3)
              : null,
        ),
      );
    }
  }
  final medicationLogs = <MedicationLog>[];
  for (var id = 1; id <= medications; id++) {
    final values = row();
    final limit = numbers.bell() / 2;
    for (var i = 0; i < days; i++) {
      if (!filled[i] || values[i] < limit) continue;
      medicationLogs.add(
        MedicationLog(
          id: medicationLogs.length + 1,
          day: first.addDays(i),
          medicationId: id,
          minuteOfDay: null,
        ),
      );
    }
  }

  final labelled = {for (final record in dayLabels) record.day};
  return PatternRecords(
    periods: periodsFrom(starts),
    dayLogs: [
      for (var i = 0; i < days; i++)
        if (filled[i])
          DayLog(
            day: first.addDays(i),
            pain: unless(0.1, (1.8 + 1.5 * pain[i]).round().clamp(0, 5)),
            mood: unless(0.1, (3 + 1.1 * mood[i]).round().clamp(1, 5)),
            sleepMinutes: unless(
              0.1,
              (410 + 70 * sleep[i]).round().clamp(0, 1440),
            ),
            noSymptoms: !labelled.contains(first.addDays(i)),
          ),
    ],
    labels: [
      for (var id = 1; id <= symptomCount; id++) severityLabel(id),
      for (var id = 1; id <= triggers; id++) presenceLabel(symptomCount + id),
    ],
    dayLabels: dayLabels,
    medications: [for (var id = 1; id <= medications; id++) medication(id)],
    medicationLogs: medicationLogs,
  );
}
