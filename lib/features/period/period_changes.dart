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
  final reach = _widened(range);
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

/// Ends the transaction without a change. Never leaves this file.
class _NotAgreed implements Exception {
  const _NotAgreed(this.needed);

  final ConfirmationNeeded needed;
}

/// Asks the user whether to go on although [needed] says what is lost.
typedef Agree = Future<bool> Function(ConfirmationNeeded needed);

/// Runs [write] as a whole or not at all. Without an answer it throws
/// [_NotAgreed] for what has to be asked. Null if the user said no.
Future<T?> _asking<T>(
  RegulaDatabase diary,
  Agree agree,
  Future<T> Function({required bool agreed}) write,
) async {
  try {
    return await diary.transaction(() => write(agreed: false));
  } on _NotAgreed catch (stopped) {
    if (!await agree(stopped.needed)) return null;
  }
  return diary.transaction(() => write(agreed: true));
}

/// Several writes that are one change for the user, inside a transaction.
/// Collects what would be asked, so that there is one question about the
/// result and none about a state in the middle.
class PeriodSteps {
  PeriodSteps._(this._diary, this._periods, this._answers);

  static Future<PeriodSteps> begin(RegulaDatabase diary) async => PeriodSteps._(
    diary,
    await diary.readPeriods(),
    await diary.readLongCycleAnswers(),
  );

  final RegulaDatabase _diary;
  final List<Period> _periods;
  final Map<Cycle, LongCycleAnswer> _answers;
  final _needed = <ConfirmationNeeded>[];

  /// Writes [change] in any case.
  Future<void> write(
    Future<PeriodResult> Function({required bool confirmed}) change,
  ) async {
    final result = await change(confirmed: false);
    if (result is! ConfirmationNeeded) return;
    _needed.add(result);
    await change(confirmed: true);
  }

  /// Call it after the last write. Returns what has to be asked, null for
  /// nothing. The caller takes everything back until the user agrees.
  ///
  /// [range] are the days that were entered, for the period with the row number
  /// [id] or for a new one. The levels of [chosenDays] are replaced on purpose.
  Future<ConfirmationNeeded?> end({
    required DayRange range,
    required int? id,
    Set<Day> chosenDays = const {},
  }) async {
    await _keepAnswers(_diary, _answers);
    final after = await _diary.readPeriods();
    final cycles = completedCycles(after).toSet();
    final before = [
      for (final old in _periods)
        old.id == id
            ? Period(
                id: old.id,
                start: range.start,
                end: range.end,
                excludedFromPrediction: old.excludedFromPrediction,
                note: old.note,
              )
            : old,
    ];
    final joined = joinedPeriods(
      before,
      after.map((period) => period.range),
      entered: id == null ? range : null,
    );
    // A join in the middle that did not last still puts notes together.
    final joinedIds = {for (final group in joined) ...group.map((p) => p.id)};
    for (final group in _needed.expand((needed) => needed.merged)) {
      if (!group.any((period) => period.hasDetails)) continue;
      final ids = {for (final period in group) period.id};
      final known = [
        for (final period in before)
          if (ids.contains(period.id)) period,
      ];
      if (known.any((period) => !joinedIds.contains(period.id))) {
        joined.add(known);
        joinedIds.addAll(ids);
      }
    }
    final isKept = periodsIn(after, range).isNotEmpty;
    final question = ConfirmationNeeded(
      removed: [
        for (final needed in _needed)
          for (final period in needed.removed)
            // The changed period gets its details back, see [_write].
            if (period.id != id || !isKept) period,
      ],
      merged: joined,
      clearedDays: [
        for (final needed in _needed)
          for (final day in needed.clearedDays)
            if (!chosenDays.contains(day)) day,
      ],
      unflaggedDays: [for (final needed in _needed) ...needed.unflaggedDays],
      endedCycles: [
        for (final cycle in _answers.keys)
          if (!cycles.contains(cycle)) cycle,
      ],
    );
    return question.removed.isEmpty &&
            question.merged.isEmpty &&
            question.clearedDays.isEmpty &&
            question.unflaggedDays.isEmpty &&
            question.endedCycles.isEmpty
        ? null
        : question;
  }
}

/// Enters a period, or changes the one with the row number [id].
///
/// [levels] holds only the days the user changed, null for "no level". Such a
/// day stays a day of the period. [excluded] is null if it was not touched.
///
/// Everything is written together or not at all. [agree] is asked at most once,
/// before something the user recorded is lost or periods become one. Null if the
/// user did not agree, otherwise the way back.
Future<PeriodUndo?> savePeriod(
  RegulaDatabase diary, {
  required int? id,
  required DayRange range,
  required Map<Day, Bleeding?> levels,
  required bool? excluded,
  required Agree agree,
}) => _asking(diary, agree, ({required agreed}) async {
  final old = (await diary.readPeriods())
      .where((period) => period.id == id)
      .firstOrNull;
  final touched = await _connected(diary, old?.range.span(range) ?? range);
  final before = await _Snapshot.read(diary, touched);
  final steps = await PeriodSteps.begin(diary);
  await _write(diary, id, range, levels, excluded, steps.write);
  final needed = await steps.end(
    range: range,
    id: id,
    chosenDays: levels.keys.toSet(),
  );
  if (needed != null && !agreed) throw _NotAgreed(needed);
  return PeriodUndo._(touched, before, await _Snapshot.read(diary, touched));
});

/// Every day that a change in [range] can touch: the days with bleeding or a
/// mark that are connected to it, by the rule of the diary itself. That is more
/// than the periods around it, because spotting that belongs to none can join
/// them.
Future<DayRange> _connected(RegulaDatabase diary, DayRange range) async {
  final levels = <Day, Bleeding?>{};
  final marks = <Day>{};
  DayRange? read;
  for (var known = range; ;) {
    // Only the months that the last round did not read.
    final days = _widened(known);
    for (final part in [
      if (read == null) days,
      if (read != null && days.start < read.start)
        DayRange(days.start, read.start.addDays(-1)),
      if (read != null && read.end < days.end)
        DayRange(read.end.addDays(1), days.end),
    ]) {
      for (final month in await readMonthsOf(diary, part)) {
        for (final log in month.dayLogs) {
          levels[log.day] = log.periodLevel;
        }
        marks.addAll(month.markedDays);
      }
    }
    read = _monthsAround(days);
    final connected = connectedRange(
      range,
      (day) => isPeriodDay(levels[day], marked: marks.contains(day)),
    );
    // It ends inside the days that were read, so nothing lies behind it.
    if (known.contains(connected.start) && known.contains(connected.end)) {
      return known;
    }
    known = known.span(connected);
  }
}

/// [range] from the first day of its first month to the last of its last.
DayRange _monthsAround(DayRange range) => DayRange(
  Day(range.start.year, range.start.month, 1),
  nextMonth(Day(range.end.year, range.end.month, 1)).addDays(-1),
);

/// With the days beside [range] that would be joined to it.
DayRange _widened(DayRange range) =>
    DayRange(range.start.addDays(-periodReach), range.end.addDays(periodReach));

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
  final changed = levels.keys.where(range.contains).toList()..sort();

  await step(
    ({required confirmed}) => id == null
        ? diary.addPeriod(range.start, range.end, confirmed: confirmed)
        : diary.editPeriod(id, range.start, range.end, confirmed: confirmed),
  );

  // The first day of the period after the change. Spotting does not start a
  // period, so it needs a mark there. It comes first, or the period could be
  // gone before its turn.
  final now = await _Snapshot.read(diary, range);
  Bleeding? levelOf(Day day) =>
      (levels.containsKey(day)
              ? (now.logs[day] ?? DayLog(day: day)).copyWith(
                  bleeding: () => levels[day],
                )
              : now.logs[day])
          ?.periodLevel;
  // A day that loses its level gets a mark below.
  bool isMarked(Day day) =>
      now.marks.contains(day) ||
      levels.containsKey(day) && now.logs[day]?.bleeding != null;
  final first = range.days
      .where((day) => isPeriodDay(levelOf(day), marked: isMarked(day)))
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
    final isFirst = startsSpotting && day == first;
    final level = levels.containsKey(day) ? levels[day] : log.bleeding;
    if (level == null || isFirst) {
      // Without a level, or with spotting as its first day, the period needs a
      // mark there. For a moment it can be gone, so its details follow below.
      // An empty day in the middle of the period stays empty.
      if (log.bleeding != null || isFirst) {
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
    // As in `planPeriods`: the first part keeps the note, and every part the
    // exclusion. The diary itself does not know a part that was gone meanwhile.
    final keptNote = period.note ?? (lost && i == 0 ? old.note : null);
    final keptExcluded =
        excluded ??
        (period.excludedFromPrediction ||
            (old?.excludedFromPrediction ?? false));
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

/// Whether a day of [range] would still belong to the period after [levels] are
/// saved, see [savePeriod]. Otherwise saving would delete the period, or add
/// none.
///
/// [stored] are the dates it has now, null for a new one. In the middle of them
/// an empty day can lie that holds nothing.
bool hasPeriodDay({
  required DayRange range,
  required DayRange? stored,
  required Map<Day, Bleeding?> levels,
  required DayLog? Function(Day day) logOf,
  required bool Function(Day day) isMarked,
}) {
  final keepsDates =
      stored != null && stored.start == range.start && stored.end == range.end;
  return range.days.any((day) {
    final log = logOf(day);
    final isChanged = levels.containsKey(day);
    final level = isChanged ? levels[day] : log?.bleeding;
    if (level == Bleeding.none) return false;
    if (level != null) {
      // Bleeding in between belongs to the period only if new dates begin or
      // end with it.
      return !(log?.notPeriod ?? false) ||
          !keepsDates && (day == range.start || day == range.end);
    }
    return stored == null ||
        !stored.contains(day) ||
        isMarked(day) ||
        isChanged && log?.bleeding != null;
  });
}

/// All periods and long cycle answers, and what is recorded in some days, at
/// one moment.
class _Snapshot {
  const _Snapshot(this.periods, this.answers, this.logs, this.marks);

  /// Also reads the days beside [range]. A record there would be joined to it.
  static Future<_Snapshot> read(RegulaDatabase diary, DayRange range) async {
    final days = _widened(range);
    final months = await readMonthsOf(diary, days);
    return _Snapshot(
      await diary.readPeriods(),
      await diary.readLongCycleAnswers(),
      {
        for (final month in months)
          for (final log in month.dayLogs)
            if (days.contains(log.day)) log.day: log,
      },
      {for (final month in months) ...month.markedDays.where(days.contains)},
    );
  }

  final List<Period> periods;
  final Map<Cycle, LongCycleAnswer> answers;
  final Map<Day, DayLog> logs;

  /// Days entered by hand.
  final Set<Day> marks;

  (Bleeding?, bool) levelOf(Day day) =>
      (logs[day]?.bleeding, logs[day]?.notPeriod ?? false);

  /// Whether nothing changed that decides the periods. Other values of a day,
  /// like pain, do not count.
  bool isSameAs(_Snapshot other) {
    Set<Object?> rows(_Snapshot snapshot) => {
      for (final p in snapshot.periods)
        (p.id, p.start, p.end, p.note, p.excludedFromPrediction),
      ...snapshot.marks,
      for (final MapEntry(key: cycle, value: answer)
          in snapshot.answers.entries)
        (cycle, answer),
      for (final day in snapshot.logs.keys)
        if (snapshot.levelOf(day) case final level when level.$1 != null)
          (day, level),
    };
    final (a, b) = (rows(this), rows(other));
    return a.length == b.length && a.containsAll(b);
  }
}

/// The way back from a period that was deleted or saved. Kept in memory only,
/// until the user can no longer undo it.
///
/// Holds health data and has no `toString` on purpose, see `records.dart`.
class PeriodUndo {
  const PeriodUndo._(this._touched, this._before, this._after);

  /// Every day whose bleeding, mark or period the change could touch.
  final DayRange _touched;

  final _Snapshot _before;
  final _Snapshot _after;

  /// Deletes the period with the row number [id]. Its days, note and exclusion
  /// go without a question, because that is what the user asked for and it can
  /// be undone. [agree] is asked if the answer about a long cycle goes too.
  /// Null if the user did not agree.
  static Future<PeriodUndo?> delete(
    RegulaDatabase diary,
    int id, {
    required Agree agree,
  }) => _asking(diary, agree, ({required agreed}) async {
    final period = (await diary.readPeriods()).singleWhere(
      (period) => period.id == id,
    );
    final touched = await _connected(diary, period.range);
    final before = await _Snapshot.read(diary, touched);
    final result = await diary.deletePeriod(id, confirmed: agreed);
    if (result is ConfirmationNeeded) {
      if (result.endedCycles.isNotEmpty) throw _NotAgreed(result);
      await diary.deletePeriod(id, confirmed: true);
    }
    return PeriodUndo._(touched, before, await _Snapshot.read(diary, touched));
  });

  /// Whether something was written since then that going back would lose: any
  /// period, an answer, or bleeding in the touched days.
  Future<bool> isOutdated(RegulaDatabase diary) async =>
      !_after.isSameAs(await _Snapshot.read(diary, _touched));

  /// Puts everything back as it was. Does nothing if this [isOutdated].
  Future<void> restore(RegulaDatabase diary) => diary.transaction(() async {
    if (await isOutdated(diary)) return;
    // From here on every level in the touched days is known: it is that of
    // [_after], and [_before] holds the one to go back to.
    for (final period in periodsIn(_after.periods, _touched)) {
      await diary.deletePeriod(period.id, confirmed: true);
    }
    // Read once. Only [writeLevel] changes a day record below: a mark is set
    // on days whose level it has taken away first.
    final now = await _Snapshot.read(diary, _touched);
    Future<void> writeLevel(Day day, (Bleeding?, bool) level) async {
      if (now.levelOf(day) == level) return;
      final log = (now.logs[day] ?? DayLog(day: day)).copyWith(
        bleeding: () => level.$1,
        notPeriod: level.$2,
      );
      await diary.saveDayLog(log, confirmed: true);
      now.logs[day] = log;
    }

    // A "none" hides the mark below it, and entering that day would remove the
    // "none".
    bool isMarked(Day day) =>
        _touched.contains(day) &&
        _before.marks.contains(day) &&
        _before.logs[day]?.periodLevel != Bleeding.none;

    // The marks come before the levels, or a day would keep only its level.
    Day? start;
    for (final day in _touched.days) {
      if (!isMarked(day)) continue;
      await writeLevel(day, (null, false));
      start ??= day;
      if (isMarked(day.addDays(1))) continue;
      await diary.addPeriod(start, day, confirmed: true);
      start = null;
    }
    // The diary reads all connected days for every level it saves. So the days
    // that join two halves come last, or a long chain would be read whole for
    // each of its days. The order changes nothing in the result.
    Future<void> writeLevels(List<Day> days) async {
      final middle = (days.length - periodReach) ~/ 2;
      if (middle > 0) {
        await writeLevels(days.sublist(0, middle));
        await writeLevels(days.sublist(middle + periodReach));
        days = days.sublist(middle, middle + periodReach);
      }
      for (final day in days) {
        await writeLevel(day, _before.levelOf(day));
      }
    }

    await writeLevels(_touched.days.toList());

    final periods = await diary.readPeriods();
    for (final old in periodsIn(_before.periods, _touched)) {
      if (!old.hasDetails) continue;
      await diary.savePeriodDetails(
        periodsIn(periods, old.range).first.id,
        note: old.note,
        excludedFromPrediction: old.excludedFromPrediction,
      );
    }
    await _keepAnswers(diary, _before.answers);
  });
}
