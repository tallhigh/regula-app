import 'dart:math';

import 'package:regula/domain/cycle.dart';
import 'package:regula/domain/day.dart';
import 'package:regula/domain/label_catalog.dart';
import 'package:regula/domain/pattern_statistics.dart';
import 'package:regula/domain/records.dart';

// The rules and the reasons for them are in `docs/patterns.md`.
//
// These classes hold health data and have no `toString` on purpose, see
// `records.dart`. A pattern is a tendency in the records. It says nothing
// about a cause.

/// Matched days a comparison needs.
const requiredPatternDays = 14;

/// Days each group of a comparison needs.
const requiredGroupDays = 5;

/// Days right before a recorded period that form their own group.
const daysBeforePeriod = 7;

/// A pattern needs an adjusted p value below this.
const patternLevel = 0.05;

/// A label without its name.
class PatternLabel {
  const PatternLabel({
    required this.id,
    required this.key,
    required this.kind,
    required this.enabled,
  });

  final int id;

  /// The key of a built-in label, null for a label the user made.
  final String? key;
  final LabelKind kind;
  final bool enabled;
}

/// A medication without its name and dose.
class PatternMedication {
  const PatternMedication({required this.id, required this.enabled});

  final int id;
  final bool enabled;
}

/// Everything the engine reads. It has no use for text the user wrote, so the
/// notes of the [periods] and [dayLogs] should be left out.
class PatternRecords {
  const PatternRecords({
    required this.periods,
    required this.dayLogs,
    required this.labels,
    required this.dayLabels,
    required this.medications,
    required this.medicationLogs,
  });

  final List<Period> periods;
  final List<DayLog> dayLogs;
  final List<PatternLabel> labels;
  final List<DayLabel> dayLabels;
  final List<PatternMedication> medications;
  final List<MedicationLog> medicationLogs;
}

enum PatternFactorKind { sleep, cycleDay, medication, label }

/// What the days are grouped by.
class PatternFactor {
  const PatternFactor.sleep() : kind = PatternFactorKind.sleep, id = null;
  const PatternFactor.cycleDay() : kind = PatternFactorKind.cycleDay, id = null;
  const PatternFactor.medication(int this.id)
    : kind = PatternFactorKind.medication;
  const PatternFactor.label(int this.id) : kind = PatternFactorKind.label;

  final PatternFactorKind kind;

  /// [Medication.id] or [Label.id].
  final int? id;

  @override
  bool operator ==(Object other) =>
      other is PatternFactor && other.kind == kind && other.id == id;

  @override
  int get hashCode => Object.hash(kind, id);
}

enum PatternOutcomeKind {
  /// 0 to 5.
  pain(minDifferenceTenths: 8),

  /// 1 to 5, higher is better.
  mood(minDifferenceTenths: 8),

  /// 0 (not there) to 3.
  symptom(minDifferenceTenths: 5);

  const PatternOutcomeKind({required this.minDifferenceTenths});

  /// Smallest difference between two group means, in tenths of a point.
  final int minDifferenceTenths;
}

/// What is averaged in each group.
class PatternOutcome {
  const PatternOutcome.pain() : kind = PatternOutcomeKind.pain, labelId = null;
  const PatternOutcome.mood() : kind = PatternOutcomeKind.mood, labelId = null;
  const PatternOutcome.symptom(int this.labelId)
    : kind = PatternOutcomeKind.symptom;

  final PatternOutcomeKind kind;
  final int? labelId;

  @override
  bool operator ==(Object other) =>
      other is PatternOutcome && other.kind == kind && other.labelId == labelId;

  @override
  int get hashCode => Object.hash(kind, labelId);
}

/// Which day the outcome is from, counted from the day of the factor.
///
/// Sleep belongs to the night that ended on the morning of its record. The day
/// after that night is the day of the record, so for sleep [nextDay] is that
/// day, and there is no [sameDay].
enum PatternLag { sameDay, nextDay }

enum PatternGroupKey {
  sleepUnder6Hours,

  /// 6 and 7.5 hours included.
  sleep6To7AndHalfHours,
  sleepOver7AndHalfHours,

  duringPeriod,

  /// After a period and more than [daysBeforePeriod] days before the next.
  betweenPeriods,

  /// The last [daysBeforePeriod] days before a recorded period.
  beforePeriod,

  medicationTaken,
  medicationNotTaken,

  labelPresent,
  labelAbsent,
}

class PatternGroup {
  const PatternGroup({
    required this.key,
    required this.days,
    required this.mean,
  });

  final PatternGroupKey key;
  final int days;

  /// Not rounded.
  final double mean;
}

/// One factor, one outcome and one lag.
sealed class PatternComparison {
  const PatternComparison({
    required this.factor,
    required this.outcome,
    required this.lag,
  });

  final PatternFactor factor;
  final PatternOutcome outcome;
  final PatternLag lag;

  /// Names the kind of title, for example `patternSleepPain`. The names of a
  /// label and a medication come from [factor] and [outcome].
  String get titleKey =>
      'pattern${_capitalized(factor.kind.name)}'
      '${_capitalized(outcome.kind.name)}';

  static String _capitalized(String name) =>
      name[0].toUpperCase() + name.substring(1);
}

/// A tendency that passed every rule.
class Pattern extends PatternComparison {
  const Pattern({
    required super.factor,
    required super.outcome,
    required super.lag,
    required this.groups,
    required this.adjustedP,
  });

  /// All groups of the factor, in the order of [PatternGroupKey].
  final List<PatternGroup> groups;

  /// After the Benjamini-Hochberg correction.
  final double adjustedP;

  int get days => groups.fold(0, (sum, group) => sum + group.days);
}

/// Not enough days yet, in total or in one of the groups.
class PatternProgress extends PatternComparison {
  const PatternProgress({
    required super.factor,
    required super.outcome,
    required super.lag,
    required this.groupDays,
  });

  /// Matched days of every group, also of the empty ones.
  final Map<PatternGroupKey, int> groupDays;

  /// The 8 of `8/14`. It can be [requiredPatternDays] or more if one group is
  /// still too small.
  int get matchedDays => groupDays.values.fold(0, (sum, days) => sum + days);

  /// The smallest number of days that could be enough. At least 1.
  int get missingDays => _missingDays(groupDays.values);
}

int _missingDays(Iterable<int> groupSizes) => max(
  requiredPatternDays - groupSizes.fold(0, (sum, days) => sum + days),
  groupSizes.fold(0, (sum, days) => sum + max(0, requiredGroupDays - days)),
);

class PatternReport {
  const PatternReport({
    required this.patterns,
    required this.progress,
    required this.comparedCount,
  });

  /// The largest difference first, measured against the smallest that counts.
  final List<Pattern> patterns;

  /// Comparisons with at least one matched day, the closest to enough first.
  final List<PatternProgress> progress;

  /// Comparisons that had enough days, with or without a pattern.
  final int comparedCount;
}

/// Looks for tendencies in [records] up to [today].
///
/// The same records always give the same result. It takes too long for the
/// main isolate, use `computePatterns` in `lib/services/patterns`.
PatternReport findPatterns(PatternRecords records, Day today) {
  final diary = _Diary(records, today);
  final progress = <PatternProgress>[];
  final enough = <_Candidate>[];
  for (final factor in diary.factors) {
    for (final outcome in diary.outcomes) {
      if (factor.factor.kind == PatternFactorKind.label &&
          factor.factor.id == outcome.outcome.labelId) {
        continue;
      }
      for (final lag in factor.offsets.keys) {
        final grouped = diary.group(factor, outcome, lag);
        if (_missingDays(grouped.sizes) <= 0) {
          enough.add(_Candidate(factor, outcome, lag, grouped));
        } else if (grouped.days > 0) {
          progress.add(
            PatternProgress(
              factor: factor.factor,
              outcome: outcome.outcome,
              lag: lag,
              groupDays: Map.fromIterables(factor.groups, grouped.sizes),
            ),
          );
        }
      }
    }
  }

  // One family for the whole diary. See docs/patterns.md.
  final family = [
    for (final candidate in enough)
      if (candidate.grouped.canDifferBy(candidate.minTenths)) candidate,
  ];
  final test = PermutationTest(diary.dayCount);
  final adjusted = adjustedPValues([
    for (final candidate in family)
      test.pValue(candidate.grouped, level: patternLevel),
  ]);
  final patterns = [
    for (final (i, candidate) in family.indexed)
      if (adjusted[i] < patternLevel &&
          candidate.grouped.differsBy(candidate.minTenths))
        candidate.toPattern(adjusted[i]),
  ];

  return PatternReport(
    patterns: _sortedDown(patterns, _strength),
    progress: _sortedDown(progress, (p) => -p.missingDays),
    comparedCount: enough.length,
  );
}

double _strength(Pattern pattern) {
  final means = [for (final group in pattern.groups) group.mean];
  return (means.reduce(max) - means.reduce(min)) /
      pattern.outcome.kind.minDifferenceTenths;
}

/// Largest first. Equal ones keep their order, which `List.sort` does not
/// promise.
List<T> _sortedDown<T>(List<T> items, num Function(T) by) {
  final order = [for (final (i, item) in items.indexed) (i, by(item), item)]
    ..sort((a, b) {
      final result = b.$2.compareTo(a.$2);
      return result != 0 ? result : a.$1.compareTo(b.$1);
    });
  return [for (final (_, _, item) in order) item];
}

class _Candidate {
  const _Candidate(this.factor, this.outcome, this.lag, this.grouped);

  final _FactorRow factor;
  final _OutcomeRow outcome;
  final PatternLag lag;
  final GroupedDays grouped;

  int get minTenths => outcome.outcome.kind.minDifferenceTenths;

  Pattern toPattern(double adjustedP) => Pattern(
    factor: factor.factor,
    outcome: outcome.outcome,
    lag: lag,
    adjustedP: adjustedP,
    groups: [
      for (final (g, key) in factor.groups.indexed)
        PatternGroup(
          key: key,
          days: grouped.sizes[g],
          mean: grouped.sums[g] / grouped.sizes[g],
        ),
    ],
  );
}

/// The group of every day, as a position in [groups]. Null if not known.
class _FactorRow {
  const _FactorRow(
    this.factor,
    this.groups,
    this.byDay, {
    this.offsets = const {PatternLag.sameDay: 0, PatternLag.nextDay: 1},
  });

  final PatternFactor factor;
  final List<PatternGroupKey> groups;
  final List<int?> byDay;

  /// Days from the record of the factor to the record of the outcome.
  final Map<PatternLag, int> offsets;
}

/// The value of every day. Null if not recorded.
class _OutcomeRow {
  const _OutcomeRow(this.outcome, this.byDay);

  final PatternOutcome outcome;
  final List<int?> byDay;
}

/// What is known about one day.
class _DiaryDay {
  const _DiaryDay(this.day, this.log, {required this.hasSymptom});

  final Day day;

  /// Null if the day only has labels.
  final DayLog? log;

  /// Whether a symptom label is recorded.
  final bool hasSymptom;

  /// Whether the daily form was filled in. Only then does a trigger or a
  /// medication without a record mean "not there" or "not taken".
  bool get isFilled =>
      log?.pain != null || log?.mood != null || log?.sleepMinutes != null;

  /// Whether a symptom without a record means "not there". The other values of
  /// the day do not say that anyone looked at the symptoms.
  bool get symptomsKnown => hasSymptom || log?.noSymptoms == true;
}

/// The records as one row per factor and outcome over the days that count.
class _Diary {
  factory _Diary(PatternRecords records, Day today) {
    final symptoms = {
      for (final label in records.labels)
        if (isSymptomKey(label.key)) label.id,
    };
    final symptomDays = {
      for (final record in records.dayLabels)
        if (symptoms.contains(record.labelId)) record.day,
    };
    final logs = {for (final log in records.dayLogs) log.day: log};
    final days = [
      for (final day in {...symptomDays, ...logs.keys})
        if (day <= today)
          _DiaryDay(day, logs[day], hasSymptom: symptomDays.contains(day)),
    ];
    return _Diary._(
      records,
      today,
      symptoms,
      [
        for (final day in days)
          if (day.isFilled || day.symptomsKnown) day,
      ]..sort((a, b) => a.day.compareTo(b.day)),
    );
  }

  _Diary._(PatternRecords records, Day today, Set<int> symptoms, this._days) {
    for (final (i, day) in _days.indexed) {
      _position[day.day] = i;
    }
    final labelValues = <int, Map<int, int?>>{};
    for (final record in records.dayLabels) {
      final i = _position[record.day];
      if (i == null) continue;
      if (_days[i].isFilled || symptoms.contains(record.labelId)) {
        (labelValues[record.labelId] ??= {})[i] = record.severity;
      }
    }
    final taken = <int, Map<int, int?>>{};
    for (final record in records.medicationLogs) {
      final i = _position[record.day];
      if (i == null || !_days[i].isFilled) continue;
      (taken[record.medicationId] ??= {})[i] = null;
    }

    final filled = [for (final day in _days) day.isFilled];
    final symptomsKnown = [for (final day in _days) day.symptomsKnown];
    factors.add(
      _FactorRow(
        const PatternFactor.sleep(),
        const [
          PatternGroupKey.sleepUnder6Hours,
          PatternGroupKey.sleep6To7AndHalfHours,
          PatternGroupKey.sleepOver7AndHalfHours,
        ],
        [for (final day in _days) _sleepGroup(day.log?.sleepMinutes)],
        offsets: const {PatternLag.nextDay: 0},
      ),
    );
    factors.add(
      _FactorRow(const PatternFactor.cycleDay(), const [
        PatternGroupKey.duringPeriod,
        PatternGroupKey.betweenPeriods,
        PatternGroupKey.beforePeriod,
      ], _cycleGroups(records.periods, today)),
    );
    for (final medication in records.medications) {
      final days = taken[medication.id];
      if (days == null) continue;
      factors.add(
        _FactorRow(PatternFactor.medication(medication.id), const [
          PatternGroupKey.medicationTaken,
          PatternGroupKey.medicationNotTaken,
        ], _presence(days, filled, stillUsed: medication.enabled)),
      );
    }

    outcomes
      ..add(
        _OutcomeRow(const PatternOutcome.pain(), [
          for (final day in _days) day.log?.pain,
        ]),
      )
      ..add(
        _OutcomeRow(const PatternOutcome.mood(), [
          for (final day in _days) day.log?.mood,
        ]),
      );
    for (final label in records.labels) {
      final days = labelValues[label.id];
      if (days == null || !_hasName(label)) continue;
      final present = _presence(
        days,
        isSymptomKey(label.key) ? symptomsKnown : filled,
        stillUsed: label.enabled,
      );
      factors.add(
        _FactorRow(PatternFactor.label(label.id), const [
          PatternGroupKey.labelPresent,
          PatternGroupKey.labelAbsent,
        ], present),
      );
      if (label.kind == LabelKind.severity ||
          label.kind == LabelKind.severityAndDuration) {
        outcomes.add(
          _OutcomeRow(PatternOutcome.symptom(label.id), [
            for (final (i, group) in present.indexed)
              group == 0
                  ? days[i]
                  : group == null
                  ? null
                  : 0,
          ]),
        );
      }
    }
  }

  /// The oldest first.
  final List<_DiaryDay> _days;
  final _position = <Day, int>{};
  final factors = <_FactorRow>[];
  final outcomes = <_OutcomeRow>[];

  int get dayCount => _days.length;

  /// An older app version may not know the key of a label. No screen can name
  /// it then.
  static bool _hasName(PatternLabel label) =>
      label.key == null || BuiltInLabel.byKey(label.key) != null;

  static int? _sleepGroup(int? minutes) => minutes == null
      ? null
      : minutes < 6 * 60
      ? 0
      : minutes <= 7 * 60 + 30
      ? 1
      : 2;

  /// 0 on the recorded [days], 1 on other days that are [known], else null.
  ///
  /// Also null before the first one, and after the last one if it is closed: it
  /// was not offered then, or that is not known.
  List<int?> _presence(
    Map<int, int?> days,
    List<bool> known, {
    required bool stillUsed,
  }) {
    final first = days.keys.reduce(min);
    final last = stillUsed ? dayCount - 1 : days.keys.reduce(max);
    return [
      for (var i = 0; i < dayCount; i++)
        !known[i] || i < first || i > last
            ? null
            : days.containsKey(i)
            ? 0
            : 1,
    ];
  }

  /// Only recorded periods decide. After the last period it is not known
  /// whether a day is right before the next one, so such days stay out.
  List<int?> _cycleGroups(List<Period> all, Day today) {
    final periods = [
      for (final period in all)
        if (period.start <= today) period,
    ]..sort((a, b) => a.start.compareTo(b.start));
    final cycles = completedCycles(periods);
    final groups = List<int?>.filled(dayCount, null);
    var p = -1;
    for (final (i, _DiaryDay(:day)) in _days.indexed) {
      while (p + 1 < periods.length && periods[p + 1].start <= day) {
        p++;
      }
      if (p < 0) continue;
      if (periods[p].range.contains(day)) {
        groups[i] = 0;
      } else if (p < cycles.length) {
        final left = cycles[p].nextStart.difference(day);
        groups[i] = left <= daysBeforePeriod ? 2 : 1;
      }
    }
    return groups;
  }

  GroupedDays group(_FactorRow factor, _OutcomeRow outcome, PatternLag lag) {
    final counts = [for (final _ in factor.groups) List.filled(6, 0)];
    final offset = factor.offsets[lag]!;
    for (var i = 0; i < dayCount; i++) {
      final group = factor.byDay[i];
      if (group == null) continue;
      final j = i + offset;
      if (j >= dayCount ||
          offset != 0 && _days[j].day.difference(_days[i].day) != offset) {
        continue;
      }
      final value = outcome.byDay[j];
      if (value == null) continue;
      // A RangeError would show the value.
      if (value < 0 || value >= counts[group].length) {
        throw ArgumentError('A recorded value is out of range');
      }
      counts[group][value]++;
    }
    return GroupedDays(counts);
  }
}
