import 'package:regula/data/regula_database.dart';
import 'package:regula/domain/cycle.dart';
import 'package:regula/domain/day.dart';
import 'package:regula/domain/period_rules.dart';
import 'package:regula/domain/prediction.dart';
import 'package:regula/domain/records.dart';

/// The periods in [others] that have a day in common with [range].
List<Period> periodsIn(List<Period> others, DayRange range) => [
  for (final period in others)
    if (period.range.overlaps(range)) period,
];

/// The periods in [others] that the period rules would join with [range],
/// because at most one day lies between them. Without those of [periodsIn].
List<Period> periodsNear(List<Period> others, DayRange range) {
  final reach = DayRange(
    range.start.addDays(-periodReach),
    range.end.addDays(periodReach),
  );
  return [
    for (final period in others)
      if (period.range.overlaps(reach) && !period.range.overlaps(range)) period,
  ];
}

/// The records of all months with a day in [range].
Future<List<MonthRecords>> readMonthsOf(
  RegulaDatabase diary,
  DayRange range,
) async => [
  for (
    var first = Day(range.start.year, range.start.month, 1);
    first <= range.end;
    first = nextMonth(first)
  )
    await diary.readMonth(first.year, first.month),
];

/// The first day of the month after the one that starts on [first].
Day nextMonth(Day first) => first.month == 12
    ? Day(first.year + 1, 1, 1)
    : Day(first.year, first.month + 1, 1);

/// Ends the transaction without a change. Never leaves [savePeriod].
class _NotAgreed implements Exception {
  const _NotAgreed();
}

/// Enters a period, or changes the one with the row number [id].
///
/// [levels] holds only the days the user changed, null for "no level". Such a
/// day stays a day of the period. [excluded] is null if it was not touched.
///
/// Everything is written together or not at all. [agree] is asked before
/// something the user recorded is lost. False if the user did not agree.
Future<bool> savePeriod(
  RegulaDatabase diary, {
  required int? id,
  required DayRange range,
  required Map<Day, Bleeding?> levels,
  required bool? excluded,
  required Future<bool> Function(ConfirmationNeeded needed) agree,
}) async {
  for (var agreed = 0; ; agreed++) {
    ConfirmationNeeded? needed;
    try {
      await diary.transaction(() async {
        var asked = 0;
        await _write(diary, id, range, levels, excluded, (change) async {
          final result = await change(confirmed: false);
          if (result is! ConfirmationNeeded) return;
          if (asked++ == agreed) {
            needed = result;
            throw const _NotAgreed();
          }
          await change(confirmed: true);
        });
      });
      return true;
    } on _NotAgreed {
      if (!await agree(needed!)) return false;
    }
  }
}

typedef _Change = Future<PeriodResult> Function({required bool confirmed});

Future<void> _write(
  RegulaDatabase diary,
  int? id,
  DayRange range,
  Map<Day, Bleeding?> levels,
  bool? excluded,
  Future<void> Function(_Change change) step,
) async {
  final old = id == null
      ? null
      : (await diary.readPeriods())
            .where((period) => period.id == id)
            .firstOrNull;
  final logs = {
    for (final month in await readMonthsOf(diary, range))
      for (final log in month.dayLogs) log.day: log,
  };
  DayLog logOf(Day day) => logs[day] ?? DayLog(day: day);
  final changed = levels.keys.where(range.contains).toList()..sort();

  // A new level replaces a "none", so nobody has to be asked about that one.
  for (final day in changed) {
    if (logOf(day).bleeding == Bleeding.none && levels[day] != Bleeding.none) {
      final log = logs[day] = logOf(day).copyWith(bleeding: () => null);
      await step(({required confirmed}) {
        return diary.saveDayLog(log, confirmed: confirmed);
      });
    }
  }

  await step(
    ({required confirmed}) => id == null
        ? diary.addPeriod(range.start, range.end, confirmed: confirmed)
        : diary.editPeriod(id, range.start, range.end, confirmed: confirmed),
  );

  for (final day in changed) {
    // Read again: the step above can have taken a mark away.
    final month = await diary.readMonth(day.year, day.month);
    final log =
        month.dayLogs.where((log) => log.day == day).firstOrNull ??
        DayLog(day: day);
    final level = levels[day];
    if (level == null || level == Bleeding.spotting && day == range.start) {
      // Without a level, or with spotting as its first day, the period needs a
      // mark there. For a moment it can be gone, so its details follow below.
      if (log.bleeding != null) {
        await diary.saveDayLog(
          log.copyWith(bleeding: () => null),
          confirmed: true,
        );
        await diary.addPeriod(day, day, confirmed: true);
      }
      if (level == null) continue;
    }
    await step(
      ({required confirmed}) => diary.saveDayLog(
        log.copyWith(bleeding: () => level),
        confirmed: confirmed,
      ),
    );
  }

  final periods = periodsIn(await diary.readPeriods(), range);
  final lost = old != null && !periods.any((period) => period.id == id);
  for (final (i, period) in periods.indexed) {
    // The first part keeps the note, as in `planPeriods`.
    final keptNote = period.note ?? (lost && i == 0 ? old.note : null);
    final keptExcluded =
        excluded ??
        (period.excludedFromPrediction || (lost && old.excludedFromPrediction));
    if (keptNote == period.note &&
        keptExcluded == period.excludedFromPrediction) {
      continue;
    }
    await diary.savePeriodDetails(
      period.id,
      note: keptNote,
      excludedFromPrediction: keptExcluded,
    );
  }
}

/// A period that was deleted, with all that went with it. Kept in memory only,
/// until the user can no longer undo it.
///
/// Holds health data and has no `toString` on purpose, see `records.dart`.
class DeletedPeriod {
  const DeletedPeriod._(this._period, this._logs, this._marked, this._answers);

  final Period _period;

  /// The records of its days with a bleeding level that was deleted.
  final List<DayLog> _logs;

  /// Its days entered by hand, whose mark was deleted.
  final Set<Day> _marked;

  final Map<Cycle, LongCycleAnswer> _answers;

  /// Deletes the period with the row number [id].
  static Future<DeletedPeriod> delete(RegulaDatabase diary, int id) =>
      diary.transaction(() async {
        final period = (await diary.readPeriods()).singleWhere(
          (period) => period.id == id,
        );
        final months = await readMonthsOf(diary, period.range);
        final deleted = DeletedPeriod._(
          period,
          [
            for (final month in months)
              for (final log in month.dayLogs)
                if (period.range.contains(log.day) &&
                    log.periodLevel != null &&
                    log.periodLevel != Bleeding.none)
                  log,
          ],
          {
            for (final month in months)
              ...month.markedDays.where(period.range.contains),
          },
          await diary.readLongCycleAnswers(),
        );
        await diary.deletePeriod(id, confirmed: true);
        return deleted;
      });

  /// Puts everything back. A bleeding level recorded since then stays.
  Future<void> restore(RegulaDatabase diary) => diary.transaction(() async {
    final now = {
      for (final month in await readMonthsOf(diary, _period.range))
        for (final log in month.dayLogs) log.day: log,
    };
    bool isFree(Day day) => now[day]?.bleeding == null;

    // The marks come before the levels, or a day would keep only its level.
    Day? start;
    for (final day in _period.range.days) {
      if (!_marked.contains(day) || !isFree(day)) continue;
      start ??= day;
      final next = day.addDays(1);
      if (_marked.contains(next) &&
          _period.range.contains(next) &&
          isFree(next)) {
        continue;
      }
      await diary.addPeriod(start, day, confirmed: true);
      start = null;
    }
    for (final log in _logs) {
      if (!isFree(log.day)) continue;
      await diary.saveDayLog(
        (now[log.day] ?? DayLog(day: log.day)).copyWith(
          bleeding: () => log.bleeding,
        ),
        confirmed: true,
      );
    }

    final periods = await diary.readPeriods();
    if (_period.hasDetails) {
      for (final period in periodsIn(periods, _period.range).take(1)) {
        await diary.savePeriodDetails(
          period.id,
          note: period.note ?? _period.note,
          excludedFromPrediction:
              period.excludedFromPrediction || _period.excludedFromPrediction,
        );
      }
    }
    final cycles = completedCycles(periods);
    final answered = await diary.readLongCycleAnswers();
    for (final MapEntry(key: cycle, value: answer) in _answers.entries) {
      if (cycles.contains(cycle) && !answered.containsKey(cycle)) {
        await diary.saveLongCycleAnswer(cycle, answer);
      }
    }
  });
}
