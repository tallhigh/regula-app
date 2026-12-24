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
/// something the user recorded is lost. Null if the user did not agree,
/// otherwise the way back.
Future<PeriodUndo?> savePeriod(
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
      return await diary.transaction(() async {
        final touched = await _touched(diary, id, range);
        final before = await _Stretch.read(diary, touched);
        final answers = await diary.readLongCycleAnswers();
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
        await _keepAnswers(diary, answers);
        return PeriodUndo._(
          touched,
          before,
          answers,
          after: await _Stretch.read(diary, touched),
        );
      });
    } on _NotAgreed {
      if (!await agree(needed!)) return null;
    }
  }
}

/// [range] with the periods that a change of it can reach.
Future<DayRange> _touched(RegulaDatabase diary, int? id, DayRange range) async {
  final periods = await diary.readPeriods();
  return [
    ...periodsIn(periods, range),
    ...periodsNear(periods, range),
    ...periods.where((period) => period.id == id),
  ].fold<DayRange>(range, (all, period) => all.span(period.range));
}

/// Writes the [answers] again whose cycle still has both its dates. The diary
/// drops an answer as soon as one of them is gone, also for a moment in the
/// middle of a change.
Future<void> _keepAnswers(
  RegulaDatabase diary,
  Map<Cycle, LongCycleAnswer> answers,
) async {
  final cycles = completedCycles(await diary.readPeriods());
  final kept = await diary.readLongCycleAnswers();
  for (final MapEntry(key: cycle, value: answer) in answers.entries) {
    if (cycles.contains(cycle) && !kept.containsKey(cycle)) {
      await diary.saveLongCycleAnswer(cycle, answer);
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

  // The first day of the period after the change. Spotting does not start a
  // period, so it needs a mark there. It comes first, or the period could be
  // gone before its turn.
  final now = await _Stretch.read(diary, range);
  Bleeding? levelOf(Day day) =>
      levels.containsKey(day) ? levels[day] : now.logs[day]?.periodLevel;
  final first = range.days
      .where(
        (day) => isPeriodDay(
          levelOf(day),
          marked: levels.containsKey(day) || now.marks.contains(day),
        ),
      )
      .firstOrNull;
  final startsSpotting =
      changed.isNotEmpty &&
      first != null &&
      levelOf(first) == Bleeding.spotting;

  for (final day in [
    if (startsSpotting) first,
    ...changed.where((day) => !startsSpotting || day != first),
  ]) {
    // Read again: the step above can have taken a mark away.
    final month = await diary.readMonth(day.year, day.month);
    final log =
        month.dayLogs.where((log) => log.day == day).firstOrNull ??
        DayLog(day: day);
    final level = levelOf(day);
    if (level == null || startsSpotting && day == first) {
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

/// What decides the periods in some days, at one moment.
class _Stretch {
  const _Stretch(this.periods, this.logs, this.marks);

  static Future<_Stretch> read(RegulaDatabase diary, DayRange range) async {
    final months = await readMonthsOf(diary, range);
    return _Stretch(
      periodsIn(await diary.readPeriods(), range),
      {
        for (final month in months)
          for (final log in month.dayLogs)
            if (range.contains(log.day)) log.day: log,
      },
      {for (final month in months) ...month.markedDays.where(range.contains)},
    );
  }

  final List<Period> periods;
  final Map<Day, DayLog> logs;

  /// Days entered by hand.
  final Set<Day> marks;

  bool hasSameLevel(_Stretch other, Day day) {
    final (a, b) = (logs[day], other.logs[day]);
    return a?.bleeding == b?.bleeding &&
        (a?.notPeriod ?? false) == (b?.notPeriod ?? false);
  }

  bool isSameAs(_Stretch other) {
    Set<Object?> rows(_Stretch stretch) => {
      for (final p in stretch.periods)
        (p.id, p.start, p.end, p.note, p.excludedFromPrediction),
    };
    bool equal(Set<Object?> a, Set<Object?> b) =>
        a.length == b.length && a.containsAll(b);
    return equal(rows(this), rows(other)) &&
        equal(marks, other.marks) &&
        {
          ...logs.keys,
          ...other.logs.keys,
        }.every((day) => hasSameLevel(other, day));
  }
}

/// The way back from a period that was deleted or saved. Kept in memory only,
/// until the user can no longer undo it.
///
/// Holds health data and has no `toString` on purpose, see `records.dart`.
class PeriodUndo {
  const PeriodUndo._(this._range, this._before, this._answers, {this._after});

  final DayRange _range;
  final _Stretch _before;
  final Map<Cycle, LongCycleAnswer> _answers;

  /// What a saved period left behind. Null after a deletion.
  final _Stretch? _after;

  /// Deletes the period with the row number [id].
  static Future<PeriodUndo> delete(RegulaDatabase diary, int id) =>
      diary.transaction(() async {
        final period = (await diary.readPeriods()).singleWhere(
          (period) => period.id == id,
        );
        final before = await _Stretch.read(diary, period.range);
        final answers = await diary.readLongCycleAnswers();
        await diary.deletePeriod(id, confirmed: true);
        final after = await _Stretch.read(diary, period.range);
        return PeriodUndo._(
          period.range,
          // A level that was not deleted is none of its business.
          _Stretch(before.periods, {
            for (final MapEntry(key: day, value: log) in before.logs.entries)
              if (!before.hasSameLevel(after, day)) day: log,
          }, before.marks),
          answers,
        );
      });

  /// Whether a saved period was changed since then. There is no way back then
  /// that keeps the newer change.
  Future<bool> isOutdated(RegulaDatabase diary) async {
    final after = _after;
    return after != null && !after.isSameAs(await _Stretch.read(diary, _range));
  }

  /// Puts everything back. After a deletion, a bleeding level recorded since
  /// then stays. Does nothing if this [isOutdated].
  Future<void> restore(RegulaDatabase diary) => diary.transaction(() async {
    if (await isOutdated(diary)) return;
    final answers = {..._answers, ...await diary.readLongCycleAnswers()};
    if (_after case final after?) {
      for (final period in after.periods) {
        await diary.deletePeriod(period.id, confirmed: true);
      }
    }
    final now = (await _Stretch.read(diary, _range)).logs;
    bool isFree(Day day) => now[day]?.bleeding == null;
    // A "none" hides the mark below it, and entering that day would remove the
    // "none".
    bool isMarked(Day day) =>
        _before.marks.contains(day) &&
        _before.logs[day]?.periodLevel != Bleeding.none &&
        isFree(day);

    // The marks come before the levels, or a day would keep only its level.
    Day? start;
    for (final day in _range.days) {
      if (!isMarked(day)) continue;
      start ??= day;
      if (isMarked(day.addDays(1))) continue;
      await diary.addPeriod(start, day, confirmed: true);
      start = null;
    }
    for (final MapEntry(key: day, value: log) in _before.logs.entries) {
      if (log.bleeding == null || !isFree(day)) continue;
      await diary.saveDayLog(
        (now[day] ?? DayLog(day: day)).copyWith(
          bleeding: () => log.bleeding,
          notPeriod: log.notPeriod,
        ),
        confirmed: true,
      );
    }

    final periods = await diary.readPeriods();
    for (final old in _before.periods.where((period) => period.hasDetails)) {
      for (final period in periodsIn(periods, old.range).take(1)) {
        await diary.savePeriodDetails(
          period.id,
          note: period.note ?? old.note,
          excludedFromPrediction:
              period.excludedFromPrediction || old.excludedFromPrediction,
        );
      }
    }
    await _keepAnswers(diary, answers);
  });
}
