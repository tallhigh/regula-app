import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:regula/data/regula_database.dart';
import 'package:regula/domain/day.dart';
import 'package:regula/domain/label_catalog.dart';
import 'package:regula/domain/prediction.dart';
import 'package:regula/domain/records.dart';
import 'package:regula/features/period/period_changes.dart';

/// Months counted from January of the year 0, so that they can be a list.
int monthIndex(Day day) => day.year * 12 + day.month - 1;

Day firstDayOf(int month) => Day(month ~/ 12, month % 12 + 1, 1);

int daysIn(Day first) => nextMonth(first).difference(first);

DayRange rangeOf(int month) =>
    DayRange(firstDayOf(month), firstDayOf(month + 1).addDays(-1));

/// What the calendar shows that does not belong to one month.
///
/// Holds health data and has no `toString` on purpose, see `records.dart`.
class CalendarOverview {
  const CalendarOverview({
    required this.today,
    required this.periods,
    required this.expected,
    required this.triggers,
    this.lastRecord,
  });

  final Day today;

  /// All periods, oldest first.
  final List<Period> periods;

  /// Null if predictions are off or there is no range yet.
  final DayRange? expected;

  /// Ids of the labels that are no symptoms.
  final Set<int> triggers;

  /// The last day with a record, see [readLastRecord]. Null if it is not known.
  final Day? lastRecord;

  /// The last month to show, so that neither the range nor a record is cut off.
  int get lastMonth => [
    today,
    ?expected?.end,
    ?periods.lastOrNull?.end,
    ?lastRecord,
  ].map(monthIndex).reduce(math.max);

  CalendarOverview withLastRecord(Day? day) => CalendarOverview(
    today: today,
    periods: periods,
    expected: expected,
    triggers: triggers,
    lastRecord: day,
  );
}

/// The last day with a record. It is after today only if the clock of the phone
/// was set back.
///
/// Reads all days, so it is not for every visit.
Future<Day?> readLastRecord(RegulaDatabase diary) async {
  final records = await diary.readPatternRecords();
  Day? last;
  for (final day in [
    for (final log in records.dayLogs) log.day,
    for (final label in records.dayLabels) label.day,
    for (final log in records.medicationLogs) log.day,
  ]) {
    if (last == null || day > last) last = day;
  }
  return last;
}

Future<CalendarOverview> readOverview(RegulaDatabase diary, Day today) async {
  final periods = await diary.readPeriods();
  final show = await diary.readShowPredictions();
  final prediction = predictIfEnabled(
    enabled: show,
    periods: periods,
    today: today,
    longCycleAnswers: show ? await diary.readLongCycleAnswers() : const {},
  );
  return CalendarOverview(
    today: today,
    periods: periods,
    expected: prediction is ExpectedRange ? prediction.range : null,
    triggers: {
      for (final label in await diary.readLabels())
        if (label.group == LabelGroup.trigger.name) label.id,
    },
  );
}

/// What is recorded on one day, as far as the calendar shows it. Notes and
/// names are not kept.
class CalendarDay {
  const CalendarDay({
    this.level,
    this.isMarked = false,
    this.symptom,
    this.hasRecord = false,
  });

  static const empty = CalendarDay();

  /// Also of bleeding that is no period, as on the ruler of Today.
  final Bleeding? level;

  /// Entered by hand as a day of a period.
  final bool isMarked;

  /// The strongest symptom from 1 to 3, 0 if none of them has a level. Null
  /// without a symptom.
  final int? symptom;

  /// Whether anything at all is recorded.
  final bool hasRecord;

  bool get isBleeding => level == null ? isMarked : level != Bleeding.none;
}

List<CalendarDay> daysOfMonth(
  MonthRecords records,
  Day first,
  Set<int> triggers,
) {
  final logs = {for (final log in records.dayLogs) log.day: log};
  final symptoms = <Day, int>{};
  for (final record in records.dayLabels) {
    if (triggers.contains(record.labelId)) continue;
    symptoms[record.day] = math.max(
      symptoms[record.day] ?? 0,
      record.severity ?? 0,
    );
  }
  final others = {
    for (final record in records.dayLabels) record.day,
    for (final record in records.medicationLogs) record.day,
  };
  return [
    for (var i = 0; i < daysIn(first); i++)
      if (first.addDays(i) case final day)
        CalendarDay(
          level: logs[day]?.bleeding,
          isMarked: records.markedDays.contains(day),
          symptom: symptoms[day],
          hasRecord:
              logs.containsKey(day) ||
              records.markedDays.contains(day) ||
              others.contains(day),
        ),
  ];
}

class _Month {
  final days = ValueNotifier<List<CalendarDay>?>(null);

  /// The round in which it was read, or is being read.
  int round = 0;
}

/// Reads each month once, when it is first shown.
class CalendarMonths {
  CalendarMonths(this._diary, {required this.onFailed});

  final RegulaDatabase _diary;
  final VoidCallback onFailed;

  final _months = <int, _Month>{};
  Set<int> _triggers = const {};
  int _round = 0;
  bool _disposed = false;

  /// The days of a month. Null until they have been read. After [refresh] the
  /// old ones stay until the new ones are there.
  ValueListenable<List<CalendarDay>?> watch(int month) {
    final entry = _months[month] ??= _Month();
    if (entry.round != _round) {
      entry.round = _round;
      unawaited(_read(month, entry, _round));
    }
    return entry.days;
  }

  /// Every month is read again the next time it is shown.
  void refresh(Set<int> triggers) {
    _triggers = triggers;
    _round++;
  }

  Future<void> _read(int month, _Month entry, int round) async {
    final first = firstDayOf(month);
    bool isCurrent() => !_disposed && entry.round == round;
    try {
      final records = await _diary.readMonth(first.year, first.month);
      if (isCurrent()) {
        entry.days.value = daysOfMonth(records, first, _triggers);
      }
    } on Exception {
      if (isCurrent()) onFailed();
    }
  }

  void dispose() {
    _disposed = true;
    for (final month in _months.values) {
      month.days.dispose();
    }
  }
}
