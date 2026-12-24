import 'package:flutter_test/flutter_test.dart';
import 'package:regula/domain/day.dart';
import 'package:regula/domain/pattern_statistics.dart';
import 'package:regula/domain/patterns.dart';
import 'package:regula/domain/records.dart';

import 'pattern_diaries.dart';
import 'periods.dart';

final today = Day(2026, 12, 23);

PatternRecords diary({
  List<Period> periods = const [],
  List<DayLog> dayLogs = const [],
  List<PatternLabel> labels = const [],
  List<DayLabel> dayLabels = const [],
  List<PatternMedication> medications = const [],
  List<MedicationLog> medicationLogs = const [],
}) => PatternRecords(
  periods: periods,
  dayLogs: dayLogs,
  labels: labels,
  dayLabels: dayLabels,
  medications: medications,
  medicationLogs: medicationLogs,
);

MedicationLog dose(Day day, [int medication = 1]) =>
    MedicationLog(id: 1, day: day, medicationId: medication, minuteOfDay: null);

/// The progress of one comparison, or null if it has none.
PatternProgress? progressOf(
  PatternReport report,
  PatternFactor factor, {
  PatternOutcome outcome = const PatternOutcome.pain(),
  PatternLag? lag,
}) => report.progress
    .where(
      (p) =>
          p.factor == factor &&
          p.outcome == outcome &&
          p.lag ==
              (lag ??
                  // The only one that sleep has.
                  (factor.kind == PatternFactorKind.sleep
                      ? PatternLag.nextDay
                      : PatternLag.sameDay)),
    )
    .firstOrNull;

void main() {
  const sleep = PatternFactor.sleep();
  const cycleDay = PatternFactor.cycleDay();
  const pain = PatternOutcome.pain();

  group('the example of the design', () {
    void check(PatternReport report) {
      final pattern = report.patterns.single;
      expect(pattern.factor, sleep);
      expect(pattern.outcome, pain);
      expect(pattern.lag, PatternLag.nextDay);
      expect(pattern.titleKey, 'patternSleepPain');
      expect(pattern.groups.map((g) => g.key), [
        PatternGroupKey.sleepUnder6Hours,
        PatternGroupKey.sleep6To7AndHalfHours,
        PatternGroupKey.sleepOver7AndHalfHours,
      ]);
      expect(pattern.groups.map((g) => g.days), [11, 19, 14]);
      expect(pattern.groups.map((g) => g.mean.toStringAsFixed(1)), [
        '3.4',
        '2.3',
        '1.6',
      ]);
      expect(pattern.days, 44);
      expect(pattern.adjustedP, lessThan(0.05));
      expect(report.comparedCount, 1);
      expect(report.progress, isEmpty);
    }

    test('gives 3.4, 2.3 and 1.6 on 11, 19 and 14 days', () {
      check(findPatterns(designExample(), today));
    });

    test('over a leap day, a new year and both clock changes', () {
      for (final first in [
        Day(2023, 12, 1),
        Day(2024, 2, 28),
        Day(2025, 10, 25),
        Day(2026, 3, 28),
      ]) {
        check(findPatterns(designExample(first: first), today));
      }
    });
  });

  group('matched days', () {
    /// Sleep on [days] days in a row with pain on the same day.
    PatternRecords nights(int days, {int Function(int)? sleepOf}) => diary(
      dayLogs: [
        for (var i = 0; i < days; i++)
          DayLog(
            day: Day(2026, 5, 1).addDays(i),
            sleepMinutes: sleepOf?.call(i) ?? 300 + i % 3 * 90,
            pain: 1,
          ),
      ],
    );

    test('8 days are 8/14', () {
      final progress = progressOf(findPatterns(nights(8), today), sleep)!;
      expect(progress.matchedDays, 8);
      expect(progress.lag, PatternLag.nextDay);
      expect(progress.titleKey, 'patternSleepPain');
      expect(progress.groupDays, {
        PatternGroupKey.sleepUnder6Hours: 3,
        PatternGroupKey.sleep6To7AndHalfHours: 3,
        PatternGroupKey.sleepOver7AndHalfHours: 2,
      });
      expect(progress.missingDays, 7);
    });

    test('8 of 14 with two groups lack 6 days, as in the design', () {
      final first = Day(2026, 5, 1);
      final report = findPatterns(
        diary(
          dayLogs: [
            for (var i = 0; i < 8; i++) DayLog(day: first.addDays(i), pain: 1),
          ],
          medications: [medication(1)],
          medicationLogs: [for (var i = 0; i < 4; i++) dose(first.addDays(i))],
        ),
        today,
      );
      final progress = progressOf(report, const PatternFactor.medication(1))!;
      expect(progress.matchedDays, 8);
      expect(progress.missingDays, 6);
    });

    test('a group with 4 days is not compared, with 5 it is', () {
      int under6(int days, int i) => i < days ? 300 : (i.isEven ? 400 : 500);
      final short = findPatterns(
        nights(20, sleepOf: (i) => under6(4, i)),
        today,
      );
      final progress = progressOf(short, sleep)!;
      expect(progress.matchedDays, 20);
      expect(progress.missingDays, 1);
      expect(short.patterns, isEmpty);

      final enough = findPatterns(
        nights(20, sleepOf: (i) => under6(5, i)),
        today,
      );
      expect(progressOf(enough, sleep), isNull);
      expect(enough.comparedCount, 1);
    });

    test('13 days are too few with two full groups, 14 are enough', () {
      final first = Day(2026, 5, 1);
      PatternReport report(int days) => findPatterns(
        diary(
          dayLogs: [
            for (var i = 0; i < days; i++)
              DayLog(day: first.addDays(i), pain: i < 6 ? 5 : 0),
          ],
          medications: [medication(1)],
          medicationLogs: [for (var i = 0; i < 6; i++) dose(first.addDays(i))],
        ),
        today,
      );
      const factor = PatternFactor.medication(1);
      expect(progressOf(report(13), factor)!.missingDays, 1);
      expect(report(13).patterns, isEmpty);
      expect(progressOf(report(14), factor), isNull);
      expect(
        report(14).patterns.map((p) => p.lag),
        contains(PatternLag.sameDay),
      );
    });

    test('sleep limits: 6 and 7.5 hours are in the middle group', () {
      final report = findPatterns(
        nights(5, sleepOf: (i) => [359, 360, 400, 450, 451][i]),
        today,
      );
      expect(progressOf(report, sleep)!.groupDays.values, [1, 3, 1]);
    });

    test('sleep of 0 minutes is a record, no sleep record is not', () {
      final report = findPatterns(
        diary(
          dayLogs: [
            DayLog(day: Day(2026, 5, 1), sleepMinutes: 0, pain: 0),
            DayLog(day: Day(2026, 5, 2), pain: 0),
            DayLog(day: Day(2026, 5, 3), sleepMinutes: 0),
          ],
        ),
        today,
      );
      expect(progressOf(report, sleep)!.groupDays.values, [1, 0, 0]);
    });

    test('the next day must be the next calendar day', () {
      const factor = PatternFactor.medication(1);
      final report = findPatterns(
        diary(
          dayLogs: [
            DayLog(day: Day(2026, 12, 21), pain: 1),
            DayLog(day: Day(2025, 12, 31), sleepMinutes: 300),
            DayLog(day: Day(2026, 1, 1), pain: 1),
            DayLog(day: Day(2026, 12, 19), sleepMinutes: 300),
          ],
          medications: [medication(1)],
          medicationLogs: [dose(Day(2025, 12, 31)), dose(Day(2026, 12, 19))],
        ),
        today,
      );
      final progress = progressOf(report, factor, lag: PatternLag.nextDay)!;
      expect(progress.groupDays.values, [1, 0]);
    });

    test('the day after a night is the day whose record holds the sleep', () {
      // Two clock changes, a leap day and a new year.
      for (final morning in [
        Day(2026, 3, 29),
        Day(2026, 10, 25),
        Day(2024, 2, 29),
        Day(2026, 1, 1),
      ]) {
        final report = findPatterns(
          diary(
            dayLogs: [
              DayLog(day: morning.addDays(-1), pain: 1),
              DayLog(day: morning, sleepMinutes: 300, mood: 2),
              DayLog(day: morning.addDays(1), pain: 1),
            ],
          ),
          today,
        );
        final nights = report.progress.where((p) => p.factor == sleep).single;
        expect(nights.outcome, const PatternOutcome.mood());
        expect(nights.lag, PatternLag.nextDay);
        expect(nights.groupDays.values, [1, 0, 0]);
      }
    });

    test('days after today are ignored', () {
      final report = findPatterns(
        diary(
          dayLogs: [
            for (var i = 0; i < 3; i++)
              DayLog(day: today.addDays(i), sleepMinutes: 300, pain: 1),
          ],
        ),
        today,
      );
      expect(progressOf(report, sleep)!.matchedDays, 1);
    });
  });

  group('no record is not zero', () {
    final first = Day(2026, 5, 1);
    const symptom = PatternOutcome.symptom(1);
    const label = PatternFactor.label(2);

    PatternReport report(
      List<DayLog> logs, {
      bool enabled = true,
      List<int> days = const [0],
    }) => findPatterns(
      diary(
        dayLogs: logs,
        labels: [
          severityLabel(1, enabled: enabled),
          presenceLabel(2),
        ],
        dayLabels: [
          for (final i in days)
            DayLabel(day: first.addDays(i), labelId: 1, severity: 2),
          DayLabel(day: first, labelId: 2),
        ],
      ),
      today,
    );

    test('a symptom is absent on a filled day and after "no symptoms"', () {
      final result = report([
        DayLog(day: first, mood: 3),
        // Bleeding and notes do not come from the form.
        DayLog(day: first.addDays(1), bleeding: Bleeding.none),
        DayLog(day: first.addDays(2), note: 'x'),
        DayLog(day: first.addDays(3), sleepMinutes: 400),
      ]);
      expect(progressOf(result, label, outcome: symptom)!.groupDays, {
        PatternGroupKey.labelPresent: 1,
        PatternGroupKey.labelAbsent: 1,
      });
    });

    test('"no symptoms" alone makes the day a 0 for symptoms', () {
      final starts = [first, first.addDays(30)];
      PatternReport of({required bool chosen}) => findPatterns(
        diary(
          periods: periodsFrom(starts),
          labels: [severityLabel(1)],
          dayLogs: [
            for (var i = 0; i < 5; i++) DayLog(day: first.addDays(i), mood: 3),
            for (var i = 5; i < 30; i++)
              DayLog(day: first.addDays(i), noSymptoms: chosen),
          ],
          dayLabels: [
            for (var i = 0; i < 5; i++)
              DayLabel(day: first.addDays(i), labelId: 1, severity: 2),
          ],
        ),
        today,
      );
      final pattern = of(chosen: true).patterns
          .firstWhere((p) => p.lag == PatternLag.sameDay);
      expect(pattern.factor, cycleDay);
      expect(pattern.outcome, symptom);
      expect(pattern.groups.map((g) => g.days), [5, 18, 7]);
      expect(pattern.groups.map((g) => g.mean), [2.0, 0.0, 0.0]);
      expect(of(chosen: false).patterns, isEmpty);
    });

    test('a symptom on a day without the form is left out', () {
      // Otherwise the days without one symptom would be those with another.
      final result = findPatterns(
        diary(
          labels: [severityLabel(1), severityLabel(2)],
          dayLogs: [DayLog(day: first, bleeding: Bleeding.light)],
          dayLabels: [
            for (var i = 0; i < 20; i++)
              DayLabel(day: first.addDays(i), labelId: 1 + i % 2, severity: 3),
          ],
        ),
        today,
      );
      expect(result.progress, isEmpty);
      expect(result.comparedCount, 0);
    });

    test('a trigger on a day without the form is left out', () {
      const stress = PatternLabel(
        id: 3,
        key: 'stress',
        kind: LabelKind.presence,
        enabled: true,
      );
      final result = findPatterns(
        diary(
          labels: const [stress],
          dayLogs: [
            DayLog(day: first, noSymptoms: true),
            // Not "absent": the trigger was not recorded on the form before.
            DayLog(day: first.addDays(1), mood: 3),
            DayLog(day: first.addDays(2), mood: 3),
          ],
          dayLabels: [
            DayLabel(day: first, labelId: 3),
            DayLabel(day: first.addDays(2), labelId: 3),
          ],
        ),
        today,
      );
      final report = progressOf(
        result,
        const PatternFactor.label(3),
        outcome: const PatternOutcome.mood(),
      )!;
      expect(report.groupDays.values, [1, 0]);
      expect(
        progressOf(
          result,
          const PatternFactor.label(3),
          outcome: const PatternOutcome.mood(),
          lag: PatternLag.nextDay,
        ),
        isNull,
      );
    });

    test('"no symptoms" says nothing about triggers and medication', () {
      final result = findPatterns(
        diary(
          labels: [
            severityLabel(1),
            const PatternLabel(
              id: 3,
              key: 'stress',
              kind: LabelKind.presence,
              enabled: true,
            ),
          ],
          dayLogs: [
            DayLog(day: first, mood: 3),
            DayLog(day: first.addDays(1), noSymptoms: true),
            DayLog(day: first.addDays(2), mood: 3, noSymptoms: true),
          ],
          dayLabels: [
            DayLabel(day: first, labelId: 1, severity: 1),
            DayLabel(day: first, labelId: 3),
          ],
          medications: [medication(1)],
          medicationLogs: [dose(first)],
        ),
        today,
      );
      for (final factor in const [
        PatternFactor.label(3),
        PatternFactor.medication(1),
      ]) {
        final progress = progressOf(result, factor, outcome: symptom)!;
        expect(progress.groupDays.values, [1, 1]);
      }
    });

    test('a dose on a day without the form is left out', () {
      // The dose there does not move the first day of the medication back.
      final result = findPatterns(
        diary(
          labels: [severityLabel(1)],
          dayLogs: [
            DayLog(day: first.addDays(1), pain: 1),
            DayLog(day: first.addDays(2), pain: 1),
            DayLog(day: first.addDays(3), pain: 1),
          ],
          dayLabels: [DayLabel(day: first, labelId: 1, severity: 1)],
          medications: [medication(1)],
          medicationLogs: [dose(first), dose(first.addDays(2))],
        ),
        today,
      );
      final progress = progressOf(result, const PatternFactor.medication(1))!;
      expect(progress.groupDays.values, [1, 1]);
    });

    test('days before the first record of a label are not absent', () {
      final result = report([
        for (var i = 0; i < 10; i++)
          DayLog(day: first.addDays(i - 5), pain: 1, noSymptoms: i != 5),
      ]);
      expect(progressOf(result, label)!.groupDays.values, [1, 4]);
    });

    test('days after the last record of a closed label are not absent', () {
      final logs = [
        for (var i = 0; i < 10; i++)
          DayLog(day: first.addDays(i), pain: 1, noSymptoms: i != 0 && i != 3),
      ];
      List<int> groups({required bool enabled}) => [
        ...progressOf(
          report(logs, enabled: enabled, days: const [0, 3]),
          const PatternFactor.label(1),
        )!.groupDays.values,
      ];
      expect(groups(enabled: true), [2, 8]);
      expect(groups(enabled: false), [2, 2]);
    });

    test('the mean of a symptom counts absent days as 0', () {
      final logs = [
        for (var i = 0; i < 40; i++)
          DayLog(
            day: first.addDays(i * 2),
            sleepMinutes: i < 20 ? 300 : 400,
            noSymptoms: i >= 10,
          ),
        for (var i = 0; i < 10; i++)
          DayLog(
            day: first.addDays(100 + i * 2),
            sleepMinutes: 500,
            noSymptoms: true,
          ),
      ];
      final result = report(logs, days: [for (var i = 0; i < 10; i++) i * 2]);
      final pattern = result.patterns.single;
      expect(pattern.outcome, symptom);
      expect(pattern.titleKey, 'patternSleepSymptom');
      expect(pattern.groups.map((g) => g.mean), [1.0, 0.0, 0.0]);
      expect(pattern.groups.map((g) => g.days), [20, 20, 10]);
    });

    test('a label without severity is a factor, not an outcome', () {
      final result = report([DayLog(day: first, pain: 1)]);
      expect(
        result.progress.map((p) => p.outcome),
        isNot(contains(const PatternOutcome.symptom(2))),
      );
      expect(progressOf(result, label), isNotNull);
    });

    test('a label is never compared with itself', () {
      final result = report([DayLog(day: first, pain: 1)]);
      expect(
        result.progress.where((p) => p.factor.id == p.outcome.labelId),
        isEmpty,
      );
    });

    test('a label of an unknown key is left out', () {
      final result = findPatterns(
        diary(
          dayLogs: [DayLog(day: first, pain: 1)],
          labels: const [
            PatternLabel(
              id: 1,
              key: 'fromALaterVersion',
              kind: LabelKind.severity,
              enabled: true,
            ),
          ],
          dayLabels: [DayLabel(day: first, labelId: 1, severity: 1)],
        ),
        today,
      );
      expect(result.progress, isEmpty);
    });
  });

  group('cycle day', () {
    List<int>? groups(List<Period> periods, Iterable<Day> days, {Day? now}) =>
        progressOf(
          findPatterns(
            diary(
              periods: periods,
              dayLogs: [for (final day in days) DayLog(day: day, pain: 1)],
            ),
            now ?? today,
          ),
          cycleDay,
        )?.groupDays.values.toList();

    /// Periods of five days, 41 days apart.
    final starts = [Day(2026, 5, 17), Day(2026, 6, 27)];
    final periods = periodsFrom(starts);

    test('period, seven days before the next one, and the rest', () {
      expect(groups(periods, [starts[0]]), [1, 0, 0]);
      expect(groups(periods, [starts[0].addDays(4)]), [1, 0, 0]);
      expect(groups(periods, [starts[0].addDays(5)]), [0, 1, 0]);
      expect(groups(periods, [starts[1].addDays(-8)]), [0, 1, 0]);
      expect(groups(periods, [starts[1].addDays(-7)]), [0, 0, 1]);
      expect(groups(periods, [starts[1].addDays(-1)]), [0, 0, 1]);
      expect(groups(periods, [starts[1]]), [1, 0, 0]);
    });

    test('unknown before the first period and after the last', () {
      expect(groups(periods, [starts[0].addDays(-1)]), isNull);
      expect(groups(periods, [starts[1].addDays(5)]), isNull);
    });

    test('a period that starts after today does not count', () {
      final now = starts[1].addDays(-1);
      expect(groups(periods, [now], now: now), isNull);
    });

    test('in a very short cycle the days before the period win', () {
      final short = periodsFrom([Day(2026, 5, 1), Day(2026, 5, 11)]);
      expect(groups(short, DayRange(Day(2026, 5, 1), Day(2026, 5, 10)).days), [
        5,
        0,
        5,
      ]);
    });

    test('over a year end and a leap day', () {
      final long = periodsFrom([Day(2023, 12, 28), Day(2024, 3, 3)]);
      expect(groups(long, [Day(2024, 2, 25), Day(2024, 2, 24)]), [0, 1, 1]);
    });

    test('irregular cycles still show what comes before a period', () {
      final uneven = periodsFrom(
        startsBefore(Day(2026, 12, 1), [34, 41, 29, 47, 36, 38]),
      );
      final begins = [for (final period in uneven) period.start];
      final report = findPatterns(
        diary(
          periods: uneven,
          dayLogs: [
            for (
              var day = begins.first;
              day < begins.last;
              day = day.addDays(1)
            )
              DayLog(
                day: day,
                mood:
                    begins.any(
                      (b) => b > day && b.difference(day) <= daysBeforePeriod,
                    )
                    ? 2
                    : 4,
              ),
          ],
        ),
        today,
      );
      final pattern = report.patterns.firstWhere(
        (p) => p.lag == PatternLag.sameDay,
      );
      expect(pattern.titleKey, 'patternCycleDayMood');
      expect(pattern.groups.map((g) => g.mean), [4.0, 4.0, 2.0]);
      expect(pattern.groups.map((g) => g.days), [30, 153, 42]);
    });
  });

  group('what is a pattern', () {
    /// 200 days apart, half with the medication. Pain is [taken] or [not].
    PatternReport report(List<int> taken, List<int> not) {
      final first = Day(2025, 1, 1);
      return findPatterns(
        diary(
          dayLogs: [
            for (var i = 0; i < 100; i++) ...[
              DayLog(day: first.addDays(i * 4), pain: taken[i % taken.length]),
              DayLog(day: first.addDays(i * 4 + 2), pain: not[i % not.length]),
            ],
          ],
          medications: [medication(1)],
          medicationLogs: [
            for (var i = 0; i < 100; i++) dose(first.addDays(i * 4)),
          ],
        ),
        today,
      );
    }

    test('0.8 points are enough, less is not, however sure it is', () {
      final enough = report([3], [2, 2, 2, 2, 3]).patterns.single;
      expect(enough.titleKey, 'patternMedicationPain');
      expect(enough.groups.map((g) => g.key), [
        PatternGroupKey.medicationTaken,
        PatternGroupKey.medicationNotTaken,
      ]);
      final less = report([3], [2, 2, 2, 3]);
      expect(less.patterns, isEmpty);
      expect(less.comparedCount, 1);
    });

    test('a big difference that chance explains is none', () {
      final first = Day(2026, 5, 1);
      final result = findPatterns(
        diary(
          dayLogs: [
            for (final (i, value) in [
              ...[5, 0, 3, 0, 2, 1, 4],
              ...[0, 2, 0, 3, 0, 1, 1],
            ].indexed)
              DayLog(day: first.addDays(i * 2), pain: value),
          ],
          medications: [medication(1)],
          medicationLogs: [
            for (var i = 0; i < 7; i++) dose(first.addDays(i * 2)),
          ],
        ),
        today,
      );
      expect(result.comparedCount, 1);
      expect(result.patterns, isEmpty);
    });
  });

  group('each limit on its own', () {
    final first = Day(2025, 1, 1);
    const factor = PatternFactor.medication(1);

    /// [values] every second day, so that no day has a next one. The first
    /// half is with the medication.
    PatternReport halves(
      DayLog Function(Day day, int value) log,
      List<int> values, {
      List<PatternLabel> labels = const [],
      List<DayLabel> dayLabels = const [],
    }) => findPatterns(
      diary(
        dayLogs: [
          for (final (i, value) in values.indexed)
            log(first.addDays(i * 2), value),
        ],
        labels: labels,
        dayLabels: dayLabels,
        medications: [medication(1)],
        medicationLogs: [
          for (var i = 0; i < values.length ~/ 2; i++)
            dose(first.addDays(i * 2)),
        ],
      ),
      today,
    );
    List<int> times(int count, List<int> values) => [
      for (var i = 0; i < count; i++) ...values,
    ];
    DayLog painLog(Day day, int value) =>
        DayLog(day: day, pain: value, noSymptoms: true);
    DayLog moodLog(Day day, int value) => DayLog(day: day, mood: value);

    test('mood: 0.8 is enough, 0.7 is not', () {
      final enough = halves(moodLog, [
        ...times(8, [4, 4, 4, 4, 4]),
        ...times(8, [3, 3, 3, 3, 4]),
      ]);
      expect(enough.patterns.single.outcome, const PatternOutcome.mood());
      final less = halves(moodLog, [
        ...times(4, times(10, [4])),
        ...times(4, [
          ...times(7, [3]),
          4,
          4,
          4,
        ]),
      ]);
      expect(less.comparedCount, 1);
      expect(less.patterns, isEmpty);
    });

    test('a symptom: 0.5 is enough, 0.4 is not', () {
      // Severity 1 on [days] of the 40 days with the medication.
      PatternReport symptom(int days) => halves(
        painLog,
        times(80, [1]),
        labels: [severityLabel(1)],
        dayLabels: [
          for (var i = 0; i < days; i++)
            DayLabel(day: first.addDays(i * 2), labelId: 1, severity: 1),
        ],
      );
      Iterable<Pattern> found(PatternReport report) =>
          report.patterns.where((p) => p.factor == factor);
      expect(
        found(symptom(20)).single.outcome,
        const PatternOutcome.symptom(1),
      );
      expect(found(symptom(16)), isEmpty);
    });

    test('0.7 points are too few, also if the values could give more', () {
      // Without the smallest difference, this would be a sure pattern.
      final result = halves(painLog, [
        ...times(20, [5, 4, 3, 2, 2, 1, 3, 4, 3, 3]),
        ...times(20, [4, 3, 2, 1, 1, 0, 2, 4, 3, 3]),
      ]);
      expect(result.comparedCount, 1);
      expect(result.patterns, isEmpty);
    });

    test('an adjusted p value between 0.05 and 0.1 is no pattern', () {
      final a = [4, 3, 2, 3, 3, 4, 2];
      final b = [2, 1, 3, 0, 2, 1, 3];
      List<int> counts(List<int> values) => [
        for (var v = 0; v < 6; v++) values.where((x) => x == v).length,
      ];
      final p = PermutationTest(14).pValue(GroupedDays([counts(a), counts(b)]));
      expect(p, allOf(greaterThan(0.05), lessThan(0.1)));
      final result = halves(painLog, [...a, ...b]);
      expect(result.comparedCount, 1);
      expect(result.patterns, isEmpty);
    });

    test('comparisons that cannot reach the limit do not hide others', () {
      // 120 symptoms, each on one day only. With them in the family, the
      // smallest p value there is would be above the level.
      final result = halves(
        painLog,
        [
          ...times(40, [4]),
          ...times(40, [1]),
        ],
        labels: [for (var id = 1; id <= 120; id++) severityLabel(id)],
        dayLabels: [
          for (var id = 1; id <= 120; id++)
            DayLabel(day: first, labelId: id, severity: 1),
        ],
      );
      expect(result.comparedCount, 121);
      expect(result.patterns.single.outcome, pain);
    });
  });

  test('a value out of range is an error that does not show it', () {
    expect(
      () => findPatterns(
        diary(
          dayLogs: [
            DayLog(day: Day(2026, 5, 1), sleepMinutes: 300, pain: 7391),
          ],
        ),
        today,
      ),
      throwsA(
        isA<ArgumentError>().having(
          (error) => '$error',
          'text',
          isNot(contains('7391')),
        ),
      ),
    );
  });

  test('an empty diary gives nothing', () {
    final report = findPatterns(diary(), today);
    expect(report.patterns, isEmpty);
    expect(report.progress, isEmpty);
    expect(report.comparedCount, 0);
  });

  test('the order of the records does not matter', () {
    final a = unrelatedDiary(3, length: 200);
    final b = PatternRecords(
      periods: a.periods.reversed.toList(),
      dayLogs: a.dayLogs.reversed.toList(),
      labels: a.labels,
      dayLabels: a.dayLabels.reversed.toList(),
      medications: a.medications,
      medicationLogs: a.medicationLogs.reversed.toList(),
    );
    List<Object> flat(PatternReport r) => [
      r.comparedCount,
      for (final p in r.patterns) (p.titleKey, p.factor, p.lag, p.adjustedP),
      for (final p in r.progress) (p.titleKey, p.factor, p.lag, p.missingDays),
    ];
    expect(flat(findPatterns(b, today)), flat(findPatterns(a, today)));
  });
}
