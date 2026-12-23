import 'dart:math' as math;

import 'package:regula/data/regula_database.dart';
import 'package:regula/domain/cycle.dart';
import 'package:regula/domain/day.dart';
import 'package:regula/domain/period_rules.dart';
import 'package:regula/domain/prediction.dart';
import 'package:regula/domain/records.dart';
import 'package:regula/domain/ruler/ruler_data.dart';

/// Days on a ruler that has no expected range to end with. Only a scale, as in
/// `First-Use.png`. It says nothing about how long a cycle is.
const emptyRulerDays = 42;

/// With more days the ticks would run into each other, so there is no ruler.
/// A multiple of 7.
const maxRulerDays = 182;

/// Everything the Today screen shows about [day].
///
/// Holds health data and has no `toString` on purpose, see `records.dart`.
class TodayData {
  const TodayData({
    required this.day,
    required this.periods,
    required this.showPredictions,
    required this.prediction,
    required this.log,
    required this.hasRecord,
    required this.quickLabels,
    required this.recorded,
    required this.ruler,
  });

  final Day day;

  /// All periods, oldest first, also those after [day].
  final List<Period> periods;

  final bool showPredictions;

  /// Null if predictions are off.
  final Prediction? prediction;

  final DayLog log;

  /// Whether anything is recorded for [day].
  final bool hasRecord;

  final List<Label> quickLabels;

  /// What is recorded for [day], by label id.
  final Map<int, DayLabel> recorded;

  /// Null if it would have more than [maxRulerDays] days.
  final CycleRulerData? ruler;

  /// The last period that has started, null before the first one.
  Period? get lastPeriod =>
      periods.where((period) => period.start <= day).lastOrNull;

  int? get cycleDay => _cycleDay(periods, day);

  /// The day of the period that goes on, null outside a period.
  int? get periodDay => switch (lastPeriod) {
    final period? when period.range.contains(day) =>
      day.difference(period.start) + 1,
    _ => null,
  };

  /// The same with [record] for the label [id], null for none.
  TodayData withLabel(int id, DayLabel? record) => _with(
    recorded: {
      for (final old in recorded.values)
        if (old.labelId != id) old.labelId: old,
      id: ?record,
    },
  );

  /// The same with [level] as the bleeding of the day, null for no record.
  TodayData withBleeding(Bleeding? level) =>
      _with(log: log.copyWith(bleeding: () => level));

  TodayData _with({DayLog? log, Map<int, DayLabel>? recorded}) => TodayData(
    day: day,
    periods: periods,
    showPredictions: showPredictions,
    prediction: prediction,
    log: log ?? this.log,
    hasRecord: hasRecord,
    quickLabels: quickLabels,
    recorded: recorded ?? this.recorded,
    ruler: ruler,
  );
}

int? _cycleDay(List<Period> periods, Day day) => cycleDay(periods, day);

/// Reads what the screen shows. [quickLabels] keeps the labels already shown,
/// or they would change places under the finger.
Future<TodayData> readToday(
  RegulaDatabase diary,
  Day day, {
  List<Label>? quickLabels,
}) async {
  final periods = await diary.readPeriods();
  final show = await diary.readShowPredictions();
  final prediction = predictIfEnabled(
    enabled: show,
    periods: periods,
    today: day,
    longCycleAnswers: show ? await diary.readLongCycleAnswers() : const {},
  );
  final month = await diary.readMonth(day.year, day.month);
  final labels = {
    for (final record in month.dayLabels)
      if (record.day == day) record.labelId: record,
  };
  final log = _logOf(month, day);
  return TodayData(
    day: day,
    periods: periods,
    showPredictions: show,
    prediction: prediction,
    log: log,
    hasRecord:
        !log.isEmpty ||
        labels.isNotEmpty ||
        month.markedDays.contains(day) ||
        month.medicationLogs.any((record) => record.day == day),
    quickLabels: quickLabels ?? await diary.readQuickLabels(day),
    recorded: labels,
    ruler: await _readRuler(diary, day, periods, prediction, month),
  );
}

/// The record of [day], empty if there is none.
Future<DayLog> readDayLog(RegulaDatabase diary, Day day) async =>
    _logOf(await diary.readMonth(day.year, day.month), day);

DayLog _logOf(MonthRecords month, Day day) =>
    month.dayLogs.where((log) => log.day == day).firstOrNull ??
    DayLog(day: day);

/// Whether bleeding on [day] would belong to a period that is already there.
/// Otherwise the user is asked what it is.
bool joinsPeriod(List<Period> periods, Day day) => periods.any(
  (period) =>
      period.start.difference(day) <= periodReach &&
      day.difference(period.end) <= periodReach,
);

Future<CycleRulerData?> _readRuler(
  RegulaDatabase diary,
  Day day,
  List<Period> periods,
  Prediction? prediction,
  MonthRecords current,
) async {
  final today = cycleDay(periods, day);
  if (today == null) return CycleRulerData(dayCount: emptyRulerDays);
  // Also keeps the number of months to read small.
  if (today > maxRulerDays) return null;

  final start = day.addDays(1 - today);
  final bleeding = List<RulerBleeding?>.filled(today, null);
  for (
    var first = Day(start.year, start.month, 1);
    first <= day;
    first = first.month == 12
        ? Day(first.year + 1, 1, 1)
        : Day(first.year, first.month + 1, 1)
  ) {
    final records = first.year == day.year && first.month == day.month
        ? current
        : await diary.readMonth(first.year, first.month);
    void put(Day on, RulerBleeding level) {
      if (on >= start && on <= day) bleeding[on.difference(start)] = level;
    }

    // A day entered by hand has no level. The lowest bar shows that it belongs
    // to the period. A recorded level comes first.
    for (final marked in records.markedDays) {
      put(marked, RulerBleeding.spotting);
    }
    // The ruler shows all bleeding, so this is not `periodLevel`. Which days are
    // a period only [periods] say.
    for (final log in records.dayLogs) {
      if (log.bleeding case final level?) {
        put(log.day, RulerBleeding.values[level.index]);
      }
    }
  }

  final range = switch (prediction) {
    ExpectedRange(:final minDays, :final maxDays) => RulerExpectedRange(
      minDays + 1,
      maxDays + 1,
    ),
    _ => null,
  };
  final end = range == null
      ? math.max(emptyRulerDays, (today / 7).ceil() * 7)
      : math.max(today, range.endDay);
  return end > maxRulerDays
      ? null
      : CycleRulerData(
          dayCount: end,
          bleeding: bleeding,
          today: today,
          expectedRange: range,
        );
}
