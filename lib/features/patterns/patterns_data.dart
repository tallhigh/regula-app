import 'dart:math' as math;

import 'package:regula/data/regula_database.dart';
import 'package:regula/domain/cycle.dart';
import 'package:regula/domain/day.dart';
import 'package:regula/domain/label_catalog.dart';
import 'package:regula/domain/records.dart';
import 'package:regula/domain/ruler/ruler_data.dart';
import 'package:regula/features/calendar/calendar_data.dart';
import 'package:regula/features/today/today_data.dart'
    show emptyRulerDays, maxRulerDays;

/// Cycles in the stack at most.
const shownCycles = 6;

/// Completed cycles that can be compared.
const requiredCompletedCycles = 2;

/// Days with a symptom record, as in `requiredPatternDays` of the engine.
const requiredSymptomDays = 14;

/// The summary of a month shows on so many first days of the next one.
const summaryDays = 7;

/// A completed cycle in the stack.
class ShownCycle {
  const ShownCycle(this.cycle, this.ruler);

  final Cycle cycle;

  /// Null if the cycle has more than [maxRulerDays] days.
  final CycleRulerData? ruler;
}

/// What is recorded in one month, up to today.
class MonthFacts {
  const MonthFacts({
    required this.first,
    required this.recordedDays,
    required this.bleedingDays,
    required this.symptoms,
  });

  /// The first day of the month.
  final Day first;

  final int recordedDays;

  /// Null if nothing is recorded about bleeding. That is not zero.
  final int? bleedingDays;

  /// The recorded symptoms in screen order, each with its number of days. One
  /// without a record is left out.
  final List<(Label, int)> symptoms;
}

/// Everything the Patterns screen shows, apart from the patterns.
///
/// Holds health data and has no `toString` on purpose, see `records.dart`.
class PatternsData {
  const PatternsData({
    required this.today,
    required this.hasPeriod,
    required this.completed,
    required this.cycles,
    required this.running,
    required this.month,
    required this.summary,
    required this.symptomDays,
  });

  final Day today;

  /// Whether a period has started by [today].
  final bool hasPeriod;

  /// The number of all completed cycles.
  final int completed;

  /// The last [shownCycles] completed ones, the newest first.
  final List<ShownCycle> cycles;

  /// The cycle that goes on, or an empty ruler before the first period. Null
  /// if it has more than [maxRulerDays] days.
  final CycleRulerData? running;

  final MonthFacts month;

  /// The month before, on the first [summaryDays] days of this one. Null also
  /// if nothing is recorded in it.
  final MonthFacts? summary;

  final int symptomDays;

  bool get canCompare => completed >= requiredCompletedCycles;
  bool get hasSymptomDays => symptomDays >= requiredSymptomDays;
}

Future<PatternsData> readPatterns(RegulaDatabase diary, Day today) async {
  final periods = [
    for (final period in await diary.readPeriods())
      if (period.start <= today) period,
  ];
  final labels = await diary.readLabels();
  final reader = _MonthReader(diary, today, labels);
  final completed = completedCycles(periods);
  final cycles = <ShownCycle>[
    for (final cycle in completed.reversed.take(shownCycles))
      ShownCycle(
        cycle,
        cycle.length > maxRulerDays
            ? null
            : await reader.ruler(
                cycle.start,
                days: cycle.length,
                // Only the stack of several cycles explains the dots.
                showSymptoms: completed.length >= requiredCompletedCycles,
              ),
      ),
  ];
  final month = monthIndex(today);
  final before = today.day > summaryDays ? null : await reader.facts(month - 1);
  final day = cycleDay(periods, today);
  return PatternsData(
    today: today,
    hasPeriod: day != null,
    completed: completed.length,
    cycles: cycles,
    running: switch (day) {
      null => CycleRulerData(dayCount: emptyRulerDays),
      > maxRulerDays => null,
      _ => await reader.ruler(
        today.addDays(1 - day),
        days: math.max(emptyRulerDays, (day / 7).ceil() * 7),
        today: day,
      ),
    },
    month: await reader.facts(month),
    summary: before == null || before.recordedDays == 0 ? null : before,
    symptomDays: await diary.countSymptomDays(today),
  );
}

typedef _MonthRead = ({MonthRecords records, List<CalendarDay> days});

/// Reads each month once.
class _MonthReader {
  _MonthReader(this._diary, this._today, this._labels);

  final RegulaDatabase _diary;
  final Day _today;
  final List<Label> _labels;
  final _months = <int, _MonthRead>{};

  late final Set<int> _triggers = {
    for (final label in _labels)
      if (label.group == LabelGroup.trigger.name) label.id,
  };

  Future<_MonthRead> _read(int month) async {
    if (_months[month] case final known?) return known;
    final first = firstDayOf(month);
    final records = await _diary.readMonth(first.year, first.month);
    return _months[month] = (
      records: records,
      days: daysOfMonth(records, first, _triggers),
    );
  }

  /// Everything recorded from [start] on, drawn as on Today and Calendar: a day
  /// entered by hand gets the lowest bar, bleeding in between its own level.
  Future<CycleRulerData> ruler(
    Day start, {
    required int days,
    int? today,
    bool showSymptoms = false,
  }) async {
    final bleeding = <RulerBleeding?>[];
    final symptoms = <int, RulerSymptomLevel>{};
    for (var number = 1; number <= (today ?? days); number++) {
      final day = start.addDays(number - 1);
      final record = (await _read(monthIndex(day))).days[day.day - 1];
      bleeding.add(switch (record.level) {
        final level? => RulerBleeding.values[level.index],
        null => record.isMarked ? RulerBleeding.spotting : null,
      });
      if (record.symptom case final strength? when showSymptoms) {
        // The smallest dot if the symptom has no level.
        symptoms[number] = RulerSymptomLevel.values[math.max(1, strength) - 1];
      }
    }
    return CycleRulerData(
      dayCount: days,
      bleeding: bleeding,
      today: today,
      symptoms: symptoms,
    );
  }

  Future<MonthFacts> facts(int month) async {
    final first = firstDayOf(month);
    final (:records, :days) = await _read(month);
    // Later records are only there if the clock of the phone was set back.
    final past = [
      for (final (i, day) in days.indexed)
        if (first.addDays(i) <= _today) day,
    ];
    final counts = <int, int>{};
    for (final record in records.dayLabels) {
      if (record.day > _today || _triggers.contains(record.labelId)) continue;
      counts[record.labelId] = (counts[record.labelId] ?? 0) + 1;
    }
    return MonthFacts(
      first: first,
      recordedDays: past.where((day) => day.hasRecord).length,
      bleedingDays: past.any((day) => day.level != null || day.isMarked)
          ? past.where((day) => day.isBleeding).length
          : null,
      symptoms: [
        for (final label in _labels)
          if (counts[label.id] case final count?) (label, count),
      ],
    );
  }
}
