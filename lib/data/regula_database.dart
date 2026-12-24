import 'dart:async';
import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter/foundation.dart';
import 'package:regula/data/cipher.dart';
import 'package:regula/data/database_failure.dart';
import 'package:regula/data/database_key.dart';
import 'package:regula/data/day_edits.dart';
import 'package:regula/data/failure_interceptor.dart';
import 'package:regula/data/tables.dart';
import 'package:regula/domain/custom_labels.dart';
import 'package:regula/domain/cycle.dart';
import 'package:regula/domain/day.dart';
import 'package:regula/domain/diary_content.dart';
import 'package:regula/domain/label_catalog.dart';
import 'package:regula/domain/patterns.dart';
import 'package:regula/domain/period_entries.dart';
import 'package:regula/domain/period_rules.dart';
import 'package:regula/domain/prediction.dart';
import 'package:regula/domain/quick_labels.dart';
import 'package:regula/domain/records.dart';
import 'package:regula/services/file_protection.dart';
import 'package:sqlite3/sqlite3.dart' show sqlite3;

part 'regula_database.g.dart';

/// Everything recorded in one calendar month.
class MonthRecords {
  const MonthRecords({
    required this.periods,
    required this.dayLogs,
    required this.markedDays,
    required this.dayLabels,
    required this.medicationLogs,
  });

  /// Periods that touch the month.
  final List<Period> periods;
  final List<DayLog> dayLogs;

  /// Days entered as period days by hand. A level recorded for such a day
  /// comes first, and "none" hides the mark.
  final Set<Day> markedDays;
  final List<DayLabel> dayLabels;
  final List<MedicationLog> medicationLogs;
}

/// A medication and the last day it is recorded on.
typedef UsedMedication = ({Medication medication, Day lastDay});

/// The encrypted diary.
///
/// Use the methods declared in this class. They throw nothing but
/// [DatabaseFailure], whose text holds no user data. Features must not query
/// the tables themselves: errors raised by Drift before the SQL runs contain
/// the values. Add a method here instead and wrap it in [guardFailures].
///
/// Never log a generated `*Companion`. Its `toString` shows notes and days.
///
/// The day records ([dayLogs] and [periodDays]) decide where periods are. The
/// rows of [periods] are derived from them in the same transaction and add
/// only a note and the exclusion from predictions.
@DriftDatabase(
  tables: [
    Periods,
    PeriodEntries,
    PeriodDays,
    LongCycleAnswers,
    DayLogs,
    Labels,
    DayLabels,
    Medications,
    MedicationLogs,
    DayEdits,
    Settings,
  ],
)
class RegulaDatabase extends _$RegulaDatabase {
  @visibleForTesting
  RegulaDatabase.withExecutor(super.executor);

  /// Opens or creates the diary in [file] with [key].
  ///
  /// The folder of [file] must hold nothing but the diary, because the iOS
  /// protection is set on the whole folder. SQL runs in its own isolate.
  static Future<RegulaDatabase> open(File file, DatabaseKey key) =>
      guardFailures(() => _open(file, key));

  static Future<RegulaDatabase> _open(File file, DatabaseKey key) async {
    // Checked in memory first: without encryption not even an empty file
    // is created.
    final probe = sqlite3.openInMemory();
    try {
      requireCipher(probe);
    } finally {
      probe.close();
    }

    try {
      await file.parent.create(recursive: true);
      await protectDirectory(file.parent);
    } on Exception {
      // The original error can name the path.
      throw const DatabaseFailure(DatabaseFailureKind.storageUnavailable);
    }

    final database = RegulaDatabase.withExecutor(encryptedExecutor(file, key));
    try {
      await database.customSelect('SELECT 1').get();
    } on Object {
      await database.close();
      rethrow;
    }
    return database;
  }

  @visibleForTesting
  static QueryExecutor encryptedExecutor(File file, DatabaseKey key) =>
      NativeDatabase.createInBackground(
        file,
        setup: (database) => unlock(database, key),
      ).interceptWith(DayWriteGuard()).interceptWith(FailureInterceptor());

  @override
  int get schemaVersion => 1;

  /// Step `n` takes the schema from version `n` to `n + 1`.
  ///
  /// A step must never delete what the user recorded. Before adding one, run
  /// `dart run drift_dev make-migrations` and extend the migration test.
  @protected
  Map<int, Future<void> Function(Migrator)> get upgradeSteps => const {};

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) => transaction(m.createAll),
    onUpgrade: _upgrade,
    beforeOpen: (_) async {
      await customStatement('PRAGMA foreign_keys = ON');
      for (final statement in setUpDayEdits) {
        await customStatement(statement);
      }
      _notesDays = true;
    },
  );

  bool _notesDays = false;

  /// The outermost transaction ends with [settleDayEdits].
  @override
  Future<T> transaction<T>(
    Future<T> Function() action, {
    bool requireNew = false,
  }) {
    if (Zone.current[this] != null) {
      return super.transaction(action, requireNew: requireNew);
    }
    return runZoned(
      () => super.transaction(() async {
        final result = await action();
        // Not in the transaction that creates or upgrades the tables.
        if (_notesDays) await _settleDayEdits();
        return result;
      }, requireNew: requireNew),
      zoneValues: {this: true},
    );
  }

  /// Drift gives a batch a transaction of its own, which would not end with
  /// [settleDayEdits].
  @override
  Future<void> batch(FutureOr<void> Function(Batch batch) runInBatch) =>
      transaction(() => super.batch(runInBatch));

  Future<void> _settleDayEdits({bool stamp = true}) async {
    if ((await customSelect(anyTouchedDay).get()).isEmpty) return;
    for (final statement in settleDayEdits(stamp: stamp)) {
      await customStatement(statement);
    }
  }

  /// Runs a change of the label catalog. It can take something away from days,
  /// but the user did not edit them, so they keep their times.
  Future<T> _withoutDayEdits<T>(Future<T> Function() change) async {
    await _settleDayEdits();
    final result = await change();
    await _settleDayEdits(stamp: false);
    return result;
  }

  /// All steps succeed together or the file stays at its old version.
  Future<void> _upgrade(Migrator m, int from, int to) async {
    final steps = [for (var v = from; v < to; v++) upgradeSteps[v]];
    if (from > to || steps.contains(null)) {
      throw const DatabaseFailure(DatabaseFailureKind.unsupportedSchema);
    }
    await transaction(() async {
      for (final step in steps) {
        await step!(m);
      }
      final broken = await customSelect('PRAGMA foreign_key_check').get();
      if (broken.isNotEmpty) {
        throw const DatabaseFailure(DatabaseFailureKind.operation);
      }
      await customStatement('PRAGMA user_version = $to');
    });
  }

  /// Replaces the record of one day and updates the periods around it.
  ///
  /// A record without any value is removed: the day is "not recorded". A mark
  /// set by [addPeriod] stays, so such a day is a period day again.
  ///
  /// Every value of the day is replaced, also [DayLog.notPeriod]. To change one
  /// value, save a [DayLog.copyWith] of the stored record.
  ///
  /// [DayLog.noSymptoms] is not stored on a day that has a symptom label: the
  /// label stays. A screen removes the labels before it saves that choice.
  Future<PeriodResult> saveDayLog(DayLog log, {bool confirmed = false}) =>
      _changePeriods(
        changed: DayRange(log.day, log.day),
        levels: {log.day: log.periodLevel},
        confirmed: confirmed,
        write: () => _writeDayLog(log),
      );

  /// Enters a period by hand. No bleeding level is made up for its days.
  ///
  /// See [planEntries] for what happens to earlier entries in the range. A day
  /// with [DayLog.notPeriod] that would cut the range loses only that mark.
  Future<PeriodResult> addPeriod(Day start, Day end, {bool confirmed = false}) {
    final range = DayRange(start, end);
    return _changePeriods(
      changed: range,
      added: range,
      clear: (bleeding) => _nonesAgainst(range, bleeding),
      confirmed: confirmed,
    );
  }

  /// Gives a period new first and last days. It keeps its note and exclusion.
  /// Saving the dates it already has changes nothing.
  Future<PeriodResult> editPeriod(
    int id,
    Day start,
    Day end, {
    bool confirmed = false,
  }) => _run(() async {
    final old = await _period(id);
    if (start == old.start && end == old.end) return PeriodsSaved([old]);
    final range = DayRange(start, end);
    return _changePeriods(
      changed: old.range.span(range),
      removed: old,
      added: range,
      edited: Period(
        id: id,
        start: start,
        end: end,
        excludedFromPrediction: old.excludedFromPrediction,
        note: old.note,
      ),
      clear: (bleeding) => [
        for (final day in old.range.days)
          if (!range.contains(day) && _bled(bleeding[day])) day,
        ..._nonesAgainst(range, bleeding),
      ],
      confirmed: confirmed,
    );
  });

  /// Removes a period: its entries, with marks that a "none" hides, and the
  /// bleeding levels of its days. All other values of those days stay, and so
  /// does bleeding with [DayLog.notPeriod].
  Future<PeriodResult> deletePeriod(int id, {bool confirmed = false}) =>
      _run(() async {
        final old = await _period(id);
        return _changePeriods(
          changed: old.range,
          removed: old,
          clear: (bleeding) => [
            for (final day in old.range.days)
              if (_bled(bleeding[day])) day,
          ],
          confirmed: confirmed,
        );
      });

  /// Replaces the note and the exclusion of a period.
  Future<void> savePeriodDetails(
    int id, {
    required String? note,
    required bool excludedFromPrediction,
  }) => _run(() async {
    await _period(id);
    await (update(periods)..where((t) => t.id.equals(id))).write(
      PeriodsCompanion(
        note: Value(note),
        excludedFromPrediction: Value(excludedFromPrediction),
      ),
    );
  });

  /// All periods, oldest first, as `predictIfEnabled` takes them.
  Future<List<Period>> readPeriods() => _run(
    () => (select(
      periods,
    )..orderBy([(t) => OrderingTerm(expression: t.start)])).get(),
  );

  /// Stores the answer about a cycle of more than [longCycleDays] days, or
  /// replaces the earlier one.
  ///
  /// It is [DatabaseFailureKind.invalidInput] if the diary has no such cycle,
  /// for example because a date changed while the question was on the screen.
  Future<void> saveLongCycleAnswer(Cycle cycle, LongCycleAnswer answer) =>
      _run(() async {
        final cycles = completedCycles(await readPeriods());
        if (cycle.length <= longCycleDays || !cycles.contains(cycle)) {
          throw const DatabaseFailure(DatabaseFailureKind.invalidInput);
        }
        await into(longCycleAnswers).insertOnConflictUpdate(
          LongCycleAnswersCompanion.insert(
            start: cycle.start,
            nextStart: cycle.nextStart,
            answer: answer,
          ),
        );
      });

  /// The stored answers, for `predictIfEnabled`. A cycle without an answer is
  /// not in the map.
  Future<Map<Cycle, LongCycleAnswer>> readLongCycleAnswers() => _run(() async {
    final rows = {
      for (final row in await select(longCycleAnswers).get()) row.start: row,
    };
    if (rows.isEmpty) return const {};
    return {
      for (final cycle in completedCycles(await readPeriods()))
        if (rows[cycle.start] case final row?
            when row.nextStart == cycle.nextStart)
          cycle: row.answer,
    };
  });

  Future<T> _run<T>(Future<T> Function() action) =>
      guardFailures(() => transaction(action));

  Future<Period> _period(int id) async =>
      await (select(
        periods,
      )..where((t) => t.id.equals(id))).getSingleOrNull() ??
      (throw const DatabaseFailure(DatabaseFailureKind.invalidInput));

  static bool _bled(Bleeding? level) => level != null && level != Bleeding.none;

  /// Days that count as "none" and would cut the entered [range] short or in
  /// two. A single one inside the range does not.
  static List<Day> _nonesAgainst(DayRange range, Map<Day, Bleeding> bleeding) {
    bool none(Day day) => bleeding[day] == Bleeding.none;
    return [
      for (final day in range.days)
        if (none(day) &&
            (day == range.start ||
                day == range.end ||
                none(day.addDays(-1)) ||
                none(day.addDays(1))))
          day,
    ];
  }

  /// Applies one change to the day records and brings the periods in line.
  ///
  /// Returns [ConfirmationNeeded] before the first write if [confirmed] is false
  /// and a note, an exclusion, a recorded level, a [DayLog.notPeriod] or the
  /// answer about a long cycle would be lost, or two periods would become one.
  ///
  /// [levels] and the map given to [clear] hold [DayLog.periodLevel].
  ///
  /// In [added] only days that need a mark to form the period get one.
  Future<PeriodResult> _changePeriods({
    required DayRange changed,
    required bool confirmed,
    Map<Day, Bleeding?> levels = const {},
    Period? removed,
    DayRange? added,
    Period? edited,
    List<Day> Function(Map<Day, Bleeding>)? clear,
    Future<void> Function()? write,
  }) => _run(() async {
    if (changed.end < changed.start ||
        (added != null && added.end < added.start)) {
      throw const DatabaseFailure(DatabaseFailureKind.invalidInput);
    }
    final (:range, :bleeding, :notPeriod, :marked) = await _recordsAround(
      changed,
    );

    final contradicting = clear?.call(bleeding) ?? const <Day>[];
    final cleared = [
      for (final day in contradicting)
        if (!notPeriod.containsKey(day)) day,
    ];
    final unflagged = [
      for (final day in contradicting)
        if (notPeriod.containsKey(day)) day,
    ];
    for (final MapEntry(key: day, value: level) in levels.entries) {
      level == null ? bleeding.remove(day) : bleeding[day] = level;
    }
    cleared.forEach(bleeding.remove);
    for (final day in unflagged) {
      bleeding[day] = notPeriod[day]!;
    }
    final newMarks = [
      for (final day in added?.days ?? const <Day>[])
        if (bleeding[day] == null ||
            // Spotting does not start a period on its own.
            day == added!.start && bleeding[day] == Bleeding.spotting)
          day,
    ];
    final entryPlan = removed == null && added == null
        ? null
        : planEntries(
            entries: await select(periodEntries).get(),
            marks: {
              for (final mark in await select(periodDays).get())
                mark.day: mark.entry,
            },
            periods: await select(periods).get(),
            removed: removed,
            added: added,
            newMarks: newMarks,
          );
    marked
      ..removeAll(entryPlan?.unmarked ?? const {})
      ..addAll(newMarks);

    final stored = [
      for (final period in await _periodsIn(range))
        period.id == edited?.id ? edited! : period,
    ];
    // A day next to a period makes it longer. One that starts a period and only
    // reaches another over spotting is a period of its own.
    bool startsPeriod(Day day) =>
        isPeriodDay(bleeding[day], marked: marked.contains(day)) &&
        (marked.contains(day) || bleeding[day] != Bleeding.spotting) &&
        !stored.any(
          (period) => period.range.overlaps(
            DayRange(day.addDays(-periodReach), day.addDays(periodReach)),
          ),
        );
    final startDay = levels.keys.where(startsPeriod).firstOrNull;
    final plan = planPeriods(
      stored,
      periodRanges(bleeding: bleeding, marked: marked),
      entered: edited != null
          ? null
          : added ?? (startDay == null ? null : DayRange(startDay, startDay)),
    );
    if (!confirmed) {
      final ended = await _answeredCyclesEndedBy(plan, edited);
      if (plan.mustAsk || contradicting.isNotEmpty || ended.isNotEmpty) {
        return ConfirmationNeeded(
          removed: plan.removed,
          merged: plan.merged,
          clearedDays: cleared,
          unflaggedDays: unflagged,
          endedCycles: ended,
        );
      }
    }

    await write?.call();
    for (final day in cleared) {
      await _clearBleeding(day);
    }
    for (final day in unflagged) {
      await (update(dayLogs)..where((t) => t.day.equalsValue(day))).write(
        const DayLogsCompanion(notPeriod: Value(false)),
      );
    }
    if (entryPlan != null) await _applyEntryPlan(entryPlan);
    if (edited != null) await _writePeriod(edited);
    await _applyPlan(plan);
    await _dropEmptyEntries();
    await _dropOrphanAnswers();
    return PeriodsSaved(await _periodsIn(added ?? changed));
  });

  Future<List<Cycle>> _answeredCyclesEndedBy(
    PeriodPlan plan,
    Period? edited,
  ) async {
    final answered = (await readLongCycleAnswers()).keys;
    if (answered.isEmpty) return const [];
    return cyclesEndedBy(
      plan,
      answered: answered,
      before: [
        for (final period in await readPeriods())
          period.id == edited?.id ? edited! : period,
      ],
    );
  }

  /// The records of all days that can matter for a change in [changed].
  ///
  /// `bleeding` holds [DayLog.periodLevel], `notPeriod` the recorded levels of
  /// the days with [DayLog.notPeriod].
  Future<
    ({
      DayRange range,
      Map<Day, Bleeding> bleeding,
      Map<Day, Bleeding> notPeriod,
      Set<Day> marked,
    })
  >
  _recordsAround(DayRange changed) async {
    for (var margin = 32; ; margin *= 2) {
      final loaded = DayRange(
        changed.start.addDays(-margin),
        changed.end.addDays(margin),
      );
      final logs =
          await (selectOnly(dayLogs)
                ..addColumns([dayLogs.day, dayLogs.bleeding, dayLogs.notPeriod])
                ..where(
                  dayLogs.bleeding.isNotNull() & _within(dayLogs.day, loaded),
                ))
              .get();
      final bleeding = <Day, Bleeding>{};
      final notPeriod = <Day, Bleeding>{};
      for (final row in logs) {
        final day = row.readWithConverter(dayLogs.day)!;
        final level = Bleeding.values[row.read(dayLogs.bleeding)!];
        final flagged = row.read(dayLogs.notPeriod)!;
        bleeding[day] = flagged ? Bleeding.none : level;
        if (flagged) notPeriod[day] = level;
      }
      final marked = await _marksIn(loaded);
      final range = connectedRange(
        changed,
        (day) => isPeriodDay(bleeding[day], marked: marked.contains(day)),
      );
      // Otherwise the stretch may go on beyond the loaded days.
      if (loaded.contains(range.start.addDays(-periodReach)) &&
          loaded.contains(range.end.addDays(periodReach))) {
        return (
          range: range,
          bleeding: bleeding..removeWhere((day, _) => !range.contains(day)),
          notPeriod: notPeriod,
          marked: marked..removeWhere((day) => !range.contains(day)),
        );
      }
    }
  }

  Future<Set<Day>> _marksIn(DayRange range) async => {
    for (final row in await (select(
      periodDays,
    )..where((t) => _within(t.day, range))).get())
      row.day,
  };

  static Expression<bool> _within(Expression<String> day, DayRange range) =>
      day.isBetweenValues(range.start.iso, range.end.iso);

  Future<List<Period>> _periodsIn(DayRange range) =>
      (select(periods)
            ..where(
              (t) =>
                  t.start.isSmallerOrEqualValue(range.end.iso) &
                  t.end.isBiggerOrEqualValue(range.start.iso),
            )
            ..orderBy([(t) => OrderingTerm(expression: t.start)]))
          .get();

  Future<void> _writeDayLog(DayLog given) async {
    final log = given.noSymptoms == true && await _hasSymptomLabel(given.day)
        ? given.copyWith(noSymptoms: () => null)
        : given;
    if (log.isEmpty) {
      await (delete(dayLogs)..where((t) => t.day.equalsValue(log.day))).go();
      return;
    }
    await into(dayLogs).insertOnConflictUpdate(
      DayLogsCompanion.insert(
        day: log.day,
        bleeding: Value(log.bleeding),
        notPeriod: Value(log.notPeriod),
        pain: Value(log.pain),
        mood: Value(log.mood),
        sleepMinutes: Value(log.sleepMinutes),
        noSymptoms: Value(log.noSymptoms),
        note: Value(log.note),
      ),
    );
  }

  Future<bool> _hasSymptomLabel(Day day) async =>
      (await _symptomDays(dayLabels.day.equalsValue(day))).isNotEmpty;

  /// The days with a symptom label among those that [where] picks.
  Future<Set<Day>> _symptomDays(Expression<bool> where) async {
    final rows =
        await (selectOnly(dayLabels)
              ..join([
                innerJoin(
                  labels,
                  labels.id.equalsExp(dayLabels.labelId),
                  useColumns: false,
                ),
              ])
              ..addColumns([dayLabels.day, labels.group])
              ..where(where))
            .get();
    return {
      for (final row in rows)
        if (isSymptomGroup(row.read(labels.group)!))
          row.readWithConverter(dayLabels.day)!,
    };
  }

  Future<void> _clearNoSymptoms(Day day) async {
    final log = await (select(
      dayLogs,
    )..where((t) => t.day.equalsValue(day))).getSingleOrNull();
    if (log?.noSymptoms == null) return;
    await _writeDayLog(log!.copyWith(noSymptoms: () => null));
  }

  Future<void> _clearBleeding(Day day) async {
    final log = await (select(
      dayLogs,
    )..where((t) => t.day.equalsValue(day))).getSingle();
    await _writeDayLog(log.copyWith(bleeding: () => null));
  }

  Future<void> _writePeriod(Period period) =>
      (update(periods)..where((t) => t.id.equals(period.id))).write(
        PeriodsCompanion(
          start: Value(period.start),
          end: Value(period.end),
          excludedFromPrediction: Value(period.excludedFromPrediction),
          note: Value(period.note),
        ),
      );

  /// Deleting an entry deletes its marks.
  Future<void> _applyEntryPlan(EntryPlan plan) async {
    await (delete(
      periodEntries,
    )..where((t) => t.id.isIn(plan.droppedIds))).go();
    for (final entry in plan.created) {
      final id = await into(periodEntries).insert(
        PeriodEntriesCompanion.insert(
          start: entry.range.start,
          end: entry.range.end,
        ),
      );
      for (final day in entry.marks) {
        await into(periodDays)
            .insert(PeriodDaysCompanion.insert(day: day, entry: id));
      }
    }
  }

  /// An entry without a mark and without a period in its range can never
  /// matter again. This runs after every change, because a day record can
  /// remove the last period of an entry whose days all had a level.
  Future<void> _dropEmptyEntries() => customStatement(
    'DELETE FROM period_entries WHERE NOT EXISTS '
    '(SELECT 1 FROM period_days WHERE entry = period_entries.id) '
    'AND NOT EXISTS (SELECT 1 FROM periods WHERE '
    'periods."start" <= period_entries."end" '
    'AND periods."end" >= period_entries."start")',
  );

  /// Deletes the answers whose two dates are no longer the first days of two
  /// periods in a row. They do not come back with the dates: the user is asked
  /// again.
  Future<void> _dropOrphanAnswers() => customStatement(
    'DELETE FROM long_cycle_answers WHERE NOT EXISTS '
    '(SELECT 1 FROM periods WHERE '
    'periods."start" = long_cycle_answers."start") '
    'OR next_start IS NOT (SELECT min(periods."start") FROM periods '
    'WHERE periods."start" > long_cycle_answers."start")',
  );

  Future<void> _applyPlan(PeriodPlan plan) async {
    if (plan.deletedIds.isNotEmpty) {
      await (delete(periods)..where((t) => t.id.isIn(plan.deletedIds))).go();
    }
    await Future.forEach(plan.updated, _writePeriod);
    for (final period in plan.inserted) {
      await into(periods).insert(
        PeriodsCompanion.insert(
          start: period.range.start,
          end: period.range.end,
          excludedFromPrediction: Value(period.excludedFromPrediction),
        ),
      );
    }
  }

  Future<MonthRecords> readMonth(int year, int month) => _run(() async {
    final first = Day(year, month, 1);
    final next = month == 12 ? Day(year + 1, 1, 1) : Day(year, month + 1, 1);
    final days = DayRange(first, next.addDays(-1));

    return MonthRecords(
      periods: await _periodsIn(days),
      dayLogs:
          await (select(dayLogs)
                ..where((t) => _within(t.day, days))
                ..orderBy([(t) => OrderingTerm(expression: t.day)]))
              .get(),
      markedDays: await _marksIn(days),
      dayLabels: await (select(
        dayLabels,
      )..where((t) => _within(t.day, days))).get(),
      medicationLogs: await (select(
        medicationLogs,
      )..where((t) => _within(t.day, days))).get(),
    );
  });

  /// The last day with a day record, a period day, a label or a medication.
  /// Null in a diary without any. It can lie after today if the clock of the
  /// phone was set back.
  Future<Day?> readLastRecordedDay() => _run(() async {
    // `Day` is stored as YYYY-MM-DD, so the greatest text is the last day.
    final row = await customSelect(
      'SELECT max("day") AS last FROM ('
      'SELECT max("day") AS "day" FROM day_logs '
      'UNION ALL SELECT max("day") FROM period_days '
      'UNION ALL SELECT max("end") FROM periods '
      'UNION ALL SELECT max("day") FROM day_labels '
      'UNION ALL SELECT max("day") FROM medication_logs)',
    ).getSingle();
    final last = row.read<String?>('last');
    return last == null ? null : Day.parse(last);
  });

  /// On how many days up to [today] a symptom, pain or a mood is recorded. A
  /// trigger is no symptom.
  Future<int> countSymptomDays(Day today) => _run(() async {
    final row = await customSelect(
      'SELECT count(*) AS days FROM ('
      'SELECT r."day" FROM day_labels r '
      'JOIN labels l ON l.id = r.label_id '
      'WHERE l."group" <> ?1 AND r."day" <= ?2 '
      'UNION SELECT "day" FROM day_logs '
      'WHERE (pain IS NOT NULL OR mood IS NOT NULL) AND "day" <= ?2)',
      variables: [
        Variable.withString(LabelGroup.trigger.name),
        Variable.withString(today.iso),
      ],
    ).getSingle();
    return row.read<int>('days');
  });

  /// How many periods the diary holds, and on how many days something is
  /// recorded: a day record, a label or a medication. A day that is only part
  /// of a period does not count, the period does.
  Future<({int periods, int days})> countRecords() => _run(() async {
    final row = await customSelect(
      'SELECT (SELECT count(*) FROM periods) AS periods, '
      '(SELECT count(*) FROM (SELECT "day" FROM day_logs '
      'UNION SELECT "day" FROM day_labels '
      'UNION SELECT "day" FROM medication_logs)) AS days',
    ).getSingle();
    return (periods: row.read<int>('periods'), days: row.read<int>('days'));
  });

  bool _closing = false;

  /// What [close] waits for.
  final _unfinished = <Future<void>>{};

  Future<T> _beforeClosing<T>(Future<T> work) {
    final ended = work.then<void>((_) {}, onError: (Object _) {});
    _unfinished.add(ended);
    unawaited(ended.whenComplete(() => _unfinished.remove(ended)));
    return work;
  }

  void _stopIfClosing() {
    if (_closing) {
      throw const DatabaseFailure(DatabaseFailureKind.operation);
    }
  }

  /// Everything `computePatterns` needs, from one moment.
  ///
  /// Nothing the user wrote is read: no note, no name and no dose. Bleeding
  /// levels stay out too, so never save one of these records.
  ///
  /// [close] ends the reading with a [DatabaseFailure].
  Future<PatternRecords> readPatternRecords() =>
      _beforeClosing(_run(_readPatternRecords));

  Future<PatternRecords> _readPatternRecords() async {
    Future<List<TypedResult>> rows(
      ResultSetImplementation<Table, dynamic> table,
      List<Expression<Object>> columns,
    ) {
      _stopIfClosing();
      return (selectOnly(table)..addColumns(columns)).get();
    }

    // For the large tables, which hold no text. Reading them by columns takes
    // the calling isolate three times as long.
    Future<List<D>> all<T extends Table, D>(TableInfo<T, D> table) {
      _stopIfClosing();
      return select(table).get();
    }

    return PatternRecords(
      periods: [
        for (final row in await rows(periods, [
          periods.id,
          periods.start,
          periods.end,
          periods.excludedFromPrediction,
        ]))
          Period(
            id: row.read(periods.id)!,
            start: row.readWithConverter(periods.start)!,
            end: row.readWithConverter(periods.end)!,
            excludedFromPrediction: row.read(periods.excludedFromPrediction)!,
            note: null,
          ),
      ],
      dayLogs: [
        for (final row in await rows(dayLogs, [
          dayLogs.day,
          dayLogs.pain,
          dayLogs.mood,
          dayLogs.sleepMinutes,
          dayLogs.noSymptoms,
        ]))
          DayLog(
            day: row.readWithConverter(dayLogs.day)!,
            pain: row.read(dayLogs.pain),
            mood: row.read(dayLogs.mood),
            sleepMinutes: row.read(dayLogs.sleepMinutes),
            noSymptoms: row.read(dayLogs.noSymptoms),
          ),
      ],
      labels: [
        for (final row in await rows(labels, [
          labels.id,
          labels.key,
          labels.group,
          labels.kind,
          labels.enabled,
        ]))
          PatternLabel(
            id: row.read(labels.id)!,
            key: row.read(labels.key),
            group: row.read(labels.group)!,
            kind: row.readWithConverter(labels.kind)!,
            enabled: row.read(labels.enabled)!,
          ),
      ],
      dayLabels: await all(dayLabels),
      medications: [
        for (final row in await rows(medications, [
          medications.id,
          medications.enabled,
        ]))
          PatternMedication(
            id: row.read(medications.id)!,
            enabled: row.read(medications.enabled)!,
          ),
      ],
      medicationLogs: await all(medicationLogs),
    );
  }

  /// Fills the label list of a new diary and stores the chosen [topics].
  ///
  /// Runs once for each diary, at the end of the welcome screens. In a diary
  /// that has a list it only does what [updateLabelCatalog] does.
  Future<void> setUpLabels(Set<TrackingTopic> topics) => _run(() async {
    if (await readTrackingTopics() != null) return _syncCatalog(const {});
    await _syncCatalog(labelsOpenAtStart(topics).toSet());
    await _writeTrackingTopics(topics);
  });

  /// Stores a new choice of topics after the setup.
  ///
  /// Opens every default label of a topic that was not chosen before, also one
  /// the user closed and also above [maxOpenAtStart]. Closes nothing: a topic
  /// that is no longer chosen leaves its labels as they are.
  Future<void> changeTrackingTopics(Set<TrackingTopic> topics) =>
      _run(() async {
        final old = await readTrackingTopics();
        if (old == null) return setUpLabels(topics);
        await _syncCatalog(const {});
        final opened = {
          for (final topic in topics.difference(old))
            for (final label in topic.defaults) label.name,
        };
        await (update(labels)..where((t) => t.key.isIn(opened))).write(
          const LabelsCompanion(enabled: Value(true)),
        );
        await _writeTrackingTopics(topics);
      });

  /// Stores the choice of the welcome screen, which can be made again until the
  /// welcome is done. The labels are then as if only the last choice was made.
  ///
  /// Closes and opens only labels in which the two choices differ. A label that
  /// no topic opened stays as it is, and so does every record. A label the user
  /// opened by hand cannot be told from one that its topic opened.
  ///
  /// False if the diary is not the welcome's any more, see [isWelcomeOpen].
  /// Nothing has changed then.
  Future<bool> chooseWelcomeTopics(Set<TrackingTopic> topics) => _run(() async {
    if (!await isWelcomeOpen()) return false;
    final old = await readTrackingTopics();
    if (old == null) {
      await setUpLabels(topics);
      return true;
    }
    await _syncCatalog(const {});
    final before = labelsOpenAtStart(old).toSet();
    final after = labelsOpenAtStart(topics).toSet();
    for (final (changed, enabled) in [
      (before.difference(after), false),
      (after.difference(before), true),
    ]) {
      await (update(labels)
            ..where((t) => t.key.isIn([for (final l in changed) l.name])))
          .write(LabelsCompanion(enabled: Value(enabled)));
    }
    await _writeTrackingTopics(topics);
    return true;
  });

  /// Stores the answers about the last period. The day replaces the one of an
  /// earlier answer, null takes it away.
  ///
  /// How long the period lasted is not known, so only its first day is entered.
  /// False if the diary is not the welcome's any more, see [isWelcomeOpen].
  /// Nothing has changed then.
  Future<bool> saveWelcomePeriod(Day? start, {required bool showPredictions}) =>
      _run(() async {
        if (!await isWelcomeOpen()) return false;
        final stored = (await readPeriods()).firstOrNull;
        if (stored?.start != start) {
          final result = start == null
              ? await deletePeriod(stored!.id)
              : stored == null
              ? await addPeriod(start, start)
              : await editPeriod(stored.id, start, start);
          if (result is ConfirmationNeeded) {
            throw const DatabaseFailure(DatabaseFailureKind.invalidInput);
          }
        }
        await writeShowPredictions(showPredictions);
        return true;
      });

  static const _welcomeKey = 'welcome';

  /// Marks a new diary as one that the welcome may fill. The mark is gone after
  /// the welcome, so all diaries in use look the same.
  Future<void> openToWelcome() => writeSetting(_welcomeKey, 'open');

  Future<void> closeToWelcome() => writeSetting(_welcomeKey, null);

  /// Whether the welcome may still write: the diary has the mark, and nothing in
  /// it that the welcome cannot have written. The mark alone would do, unless
  /// taking it away failed.
  Future<bool> isWelcomeOpen() => _run(() async {
    final row = await customSelect(
      'SELECT EXISTS (SELECT 1 FROM settings WHERE "key" = ?) '
      'AND NOT ($_anyEntry) '
      'AND (SELECT COUNT(*) FROM periods) <= 1 '
      'AND NOT EXISTS (SELECT 1 FROM periods WHERE "start" <> "end" '
      'OR note IS NOT NULL OR excluded_from_prediction) AS open',
      variables: [Variable.withString(_welcomeKey)],
    ).getSingle();
    return row.read<bool>('open');
  });

  /// Whatever the user can enter apart from periods, topics and settings.
  static const _anyEntry =
      'EXISTS (SELECT 1 FROM day_logs) '
      'OR EXISTS (SELECT 1 FROM day_labels) '
      'OR EXISTS (SELECT 1 FROM labels WHERE custom_name IS NOT NULL) '
      'OR EXISTS (SELECT 1 FROM medications) '
      'OR EXISTS (SELECT 1 FROM medication_logs) '
      'OR EXISTS (SELECT 1 FROM long_cycle_answers)';

  Future<void> _writeTrackingTopics(Set<TrackingTopic> topics) => writeSetting(
    _topicsKey,
    [for (final topic in topics) topic.name].join(','),
  );

  /// Adds labels that are new in this app version. They start closed. Nothing
  /// the user chose changes, and a label that is no longer built in stays.
  ///
  /// Runs after every opening. Before [setUpLabels] it does nothing.
  Future<void> updateLabelCatalog() => _run(() async {
    if (await readTrackingTopics() != null) await _syncCatalog(const {});
  });

  static const _topicsKey = DiarySettings.trackingTopics;

  /// Null before [setUpLabels]. Empty if the user chose no topic.
  Future<Set<TrackingTopic>?> readTrackingTopics() async {
    final names = (await readSetting(_topicsKey))?.split(',');
    return names == null
        ? null
        : {
            for (final topic in TrackingTopic.values)
              if (names.contains(topic.name)) topic,
          };
  }

  Future<void> _syncCatalog(Set<BuiltInLabel> open) async {
    final stored = {for (final label in await readLabels()) ?label.key: label};
    final positions = await _catalogPositions();
    for (final label in BuiltInLabel.values) {
      final old = stored[label.name];
      final position = positions[label]!;
      if (old == null) {
        await into(labels).insert(
          LabelsCompanion.insert(
            key: Value(label.name),
            group: label.group.name,
            kind: label.kind,
            enabled: Value(open.contains(label)),
            position: position,
          ),
        );
      } else if (old.position != position || old.group != label.group.name) {
        // A trigger that becomes a symptom contradicts "no symptoms" on the
        // days it was recorded on. The label stays, as in [saveDayLabel].
        final becomesSymptom =
            !isSymptomGroup(old.group) && isSymptomGroup(label.group.name);
        await (update(labels)..where((t) => t.id.equals(old.id))).write(
          LabelsCompanion(
            group: Value(label.group.name),
            position: Value(position),
          ),
        );
        if (becomesSymptom) {
          final days = await _symptomDays(dayLabels.labelId.equals(old.id));
          await _withoutDayEdits(() => Future.forEach(days, _clearNoSymptoms));
        }
      }
    }
  }

  /// Built-in keys in the order the user gave them, only of arranged groups.
  static const _orderKey = DiarySettings.labelOrder;

  /// The place of each built-in label. The user can change it inside its group.
  /// A label that is new in this app version comes last in an arranged group.
  Future<Map<BuiltInLabel, int>> _catalogPositions() async {
    final arranged = [
      for (final key in (await readSetting(_orderKey) ?? '').split(','))
        ?BuiltInLabel.byKey(key),
    ];
    final positions = <BuiltInLabel, int>{};
    for (final group in LabelGroup.values) {
      final catalog = [
        for (final label in BuiltInLabel.values)
          if (label.group == group) label,
      ];
      final ordered = {...arranged.where(catalog.contains), ...catalog};
      for (final (i, label) in ordered.indexed) {
        positions[label] = catalog[i].index;
      }
    }
    return positions;
  }

  /// Puts the labels of one group in the order of [ids]. Others of the group
  /// follow in the order they have. Labels cannot leave their group.
  Future<void> arrangeLabels(List<int> ids) => _run(() async {
    final stored = {for (final label in await readLabels()) label.id: label};
    final chosen = [for (final id in ids) ?stored[id]];
    if (chosen.length != ids.length ||
        ids.toSet().length != ids.length ||
        {for (final label in chosen) label.group}.length != 1) {
      throw const DatabaseFailure(DatabaseFailureKind.invalidInput);
    }
    final group = chosen.first.group;
    final ordered = {
      ...chosen,
      ...stored.values.where((label) => label.group == group),
    };
    if (group == LabelGroup.custom.name) {
      for (final (i, label) in ordered.indexed) {
        await (update(labels)..where((t) => t.id.equals(label.id))).write(
          LabelsCompanion(position: Value(i)),
        );
      }
      return;
    }
    final keys = [for (final label in ordered) ?label.key];
    final before = (await readSetting(_orderKey) ?? '').split(',');
    await writeSetting(
      _orderKey,
      [
        ...before.where((key) => key.isNotEmpty && !keys.contains(key)),
        ...keys,
      ].join(','),
    );
    await _syncCatalog(const {});
  });

  /// All labels in screen order, closed ones too. Custom labels come last.
  Future<List<Label>> readLabels() => _run(
    () =>
        (select(labels)..orderBy([
              (t) => OrderingTerm(expression: t.key.isNull()),
              (t) => OrderingTerm(expression: t.position),
              (t) => OrderingTerm(expression: t.id),
            ]))
            .get(),
  );

  /// Adds a custom label, open and at the end of the list.
  ///
  /// [maxCustom] is how many custom labels there may be, null for no limit.
  /// [reservedNames] are names that no custom label may have. Everything is
  /// checked in the transaction that writes, so calls at the same time cannot
  /// pass the limit or use a name twice.
  ///
  /// Screens call `addCustomLabel` in `lib/features/labels`, which knows both.
  Future<CustomLabelResult> insertCustomLabel(
    String name,
    LabelKind kind, {
    required int? maxCustom,
    required Iterable<String> reservedNames,
  }) => _run(() async {
    final custom = await _customLabels();
    if (maxCustom != null && custom.length >= maxCustom) {
      return const CustomLabelLimitReached();
    }
    final clean = cleanLabelName(name);
    final refused = _refuseName(clean, custom, reservedNames);
    if (refused != null) return refused;
    final label = await into(labels).insertReturning(
      LabelsCompanion.insert(
        customName: Value(clean),
        group: LabelGroup.custom.name,
        kind: kind,
        position: custom.isEmpty ? 0 : custom.last.position + 1,
      ),
    );
    return CustomLabelSaved(label);
  });

  /// Gives a custom label a new name, also on the days already recorded.
  ///
  /// No custom label may have one of [reservedNames]. Screens call
  /// `renameCustomLabel` in `lib/features/labels`, which knows them.
  Future<CustomLabelResult> updateCustomLabelName(
    int id,
    String name, {
    required Iterable<String> reservedNames,
  }) => _run(() async {
    if ((await _label(id)).customName == null) {
      throw const DatabaseFailure(DatabaseFailureKind.invalidInput);
    }
    final clean = cleanLabelName(name);
    final refused = _refuseName(clean, [
      for (final label in await _customLabels())
        if (label.id != id) label,
    ], reservedNames);
    if (refused != null) return refused;
    await (update(labels)..where((t) => t.id.equals(id))).write(
      LabelsCompanion(customName: Value(clean)),
    );
    return CustomLabelSaved(await _label(id));
  });

  /// On how many days a label is recorded.
  Future<int> countLabelDays(int id) => _run(() async {
    final count = countAll();
    final row =
        await (selectOnly(dayLabels)
              ..addColumns([count])
              ..where(dayLabels.labelId.equals(id)))
            .getSingle();
    return row.read(count)!;
  });

  /// Deletes a custom label with its records. This never depends on the plan.
  /// The days keep the time of their last change.
  ///
  /// [recordedDays] is the number of days the user agreed to lose, see
  /// [countLabelDays]. If there are more, nothing is written.
  Future<LabelDeletion> deleteCustomLabel(int id, {int recordedDays = 0}) =>
      _run(() async {
        if ((await _label(id)).customName == null) {
          throw const DatabaseFailure(DatabaseFailureKind.invalidInput);
        }
        final records = await countLabelDays(id);
        if (records > recordedDays) return const LabelHasRecords();
        await _withoutDayEdits(
          () => (delete(dayLabels)..where((t) => t.labelId.equals(id))).go(),
        );
        await (delete(labels)..where((t) => t.id.equals(id))).go();
        return const LabelDeleted();
      });

  Future<List<Label>> _customLabels() async => [
    for (final label in await readLabels())
      if (label.customName != null) label,
  ];

  static CustomLabelResult? _refuseName(
    String clean,
    List<Label> others,
    Iterable<String> reservedNames,
  ) {
    final problem = labelNameProblem(clean);
    if (problem != null) return CustomLabelNameInvalid(problem);
    return others
            .map((label) => label.customName!)
            .followedBy(reservedNames)
            .any((taken) => isSameLabelName(taken, clean))
        ? const CustomLabelNameTaken()
        : null;
  }

  /// Opens or closes a label. The days it was recorded on stay as they are.
  Future<void> setLabelEnabled(int id, {required bool enabled}) =>
      _run(() async {
        await _label(id);
        await (update(labels)..where((t) => t.id.equals(id))).write(
          LabelsCompanion(enabled: Value(enabled)),
        );
      });

  Future<Label> _label(int id) async =>
      await (select(labels)..where((t) => t.id.equals(id))).getSingleOrNull() ??
      (throw const DatabaseFailure(DatabaseFailureKind.invalidInput));

  /// Records a label on a day, or replaces its values there. The label can be
  /// closed, so an older day stays editable.
  ///
  /// A symptom label takes [DayLog.noSymptoms] away from the day. Removing the
  /// label does not bring it back.
  ///
  /// Values that do not fit the kind of the label are
  /// [DatabaseFailureKind.invalidInput], see [LabelKind.allows].
  Future<void> saveDayLabel(DayLabel record) => _run(() async {
    final label = await _label(record.labelId);
    if (!label.kind.allows(
      severity: record.severity,
      durationMinutes: record.durationMinutes,
    )) {
      throw const DatabaseFailure(DatabaseFailureKind.invalidInput);
    }
    if (isSymptomGroup(label.group)) await _clearNoSymptoms(record.day);
    await into(dayLabels).insertOnConflictUpdate(
      DayLabelsCompanion.insert(
        day: record.day,
        labelId: record.labelId,
        severity: Value(record.severity),
        durationMinutes: Value(record.durationMinutes),
      ),
    );
  });

  /// Makes a label "not recorded" on a day. Does nothing if it already is.
  Future<void> removeDayLabel(Day day, int labelId) => _run(
    () => (delete(
      dayLabels,
    )..where((t) => t.day.equalsValue(day) & t.labelId.equals(labelId))).go(),
  );

  /// The labels recorded on a day, closed ones too.
  Future<List<DayLabel>> readDayLabels(Day day) => _run(
    () =>
        (select(dayLabels)
              ..where((t) => t.day.equalsValue(day))
              ..orderBy([(t) => OrderingTerm(expression: t.labelId)]))
            .get(),
  );

  /// The medications recorded on [day], by time. Those without a time come
  /// last. Closed ones are in it too.
  Future<List<({MedicationLog log, Medication medication})>> readDayMedications(
    Day day,
  ) => _run(() async {
    final rows =
        await (select(medicationLogs).join([
                innerJoin(
                  medications,
                  medications.id.equalsExp(medicationLogs.medicationId),
                ),
              ])
              ..where(medicationLogs.day.equalsValue(day))
              ..orderBy([
                OrderingTerm(expression: medicationLogs.minuteOfDay.isNull()),
                OrderingTerm(expression: medicationLogs.minuteOfDay),
                OrderingTerm(expression: medicationLogs.id),
              ]))
            .get();
    return [
      for (final row in rows)
        (
          log: row.readTable(medicationLogs),
          medication: row.readTable(medications),
        ),
    ];
  });

  /// The open medications that are recorded on any day, the newest use first.
  Future<List<UsedMedication>> readUsedMedications() => _run(() async {
    final last = medicationLogs.day.max();
    final rows =
        await (select(medications).join([
                innerJoin(
                  medicationLogs,
                  medicationLogs.medicationId.equalsExp(medications.id),
                  useColumns: false,
                ),
              ])
              ..where(medications.enabled)
              ..addColumns([last])
              ..groupBy([medications.id])
              ..orderBy([
                OrderingTerm.desc(last),
                OrderingTerm.desc(medications.id),
              ]))
            .get();
    return [
      for (final row in rows)
        (
          medication: row.readTable(medications),
          lastDay: Day.parse(row.read(last)!),
        ),
    ];
  });

  /// Records that a medication was taken on [day]. One with the same name, dose
  /// and kind is used again, also if it was closed.
  Future<void> addMedicationLog(
    Day day, {
    required String name,
    required String? dose,
    required MedicationKind kind,
    required int? minuteOfDay,
  }) => _run(() async {
    if (name.trim().isEmpty) {
      throw const DatabaseFailure(DatabaseFailureKind.invalidInput);
    }
    final known =
        await (select(medications)
              ..where(
                (t) =>
                    t.name.equals(name) &
                    t.dose.equalsNullable(dose) &
                    t.kind.equalsValue(kind),
              )
              ..orderBy([(t) => OrderingTerm(expression: t.id)])
              ..limit(1))
            .getSingleOrNull();
    final id =
        known?.id ??
        await into(medications).insert(
          MedicationsCompanion.insert(
            name: name,
            dose: Value(dose),
            kind: kind,
          ),
        );
    await into(medicationLogs).insert(
      MedicationLogsCompanion.insert(
        day: day,
        medicationId: id,
        minuteOfDay: Value(minuteOfDay),
      ),
    );
  });

  /// Changes when a recorded medication was taken. Null for "not recorded".
  Future<void> setMedicationLogTime(int id, int? minuteOfDay) => _run(
    () => (update(medicationLogs)..where((t) => t.id.equals(id))).write(
      MedicationLogsCompanion(minuteOfDay: Value(minuteOfDay)),
    ),
  );

  /// Removes one record of a medication. A medication without any record left
  /// goes too, so a name with a typing error does not stay in the diary.
  Future<void> removeMedicationLog(int id) => _run(() async {
    final log = await (select(
      medicationLogs,
    )..where((t) => t.id.equals(id))).getSingleOrNull();
    if (log == null) return;
    await (delete(medicationLogs)..where((t) => t.id.equals(id))).go();
    final other =
        await (select(medicationLogs)
              ..where((t) => t.medicationId.equals(log.medicationId))
              ..limit(1))
            .getSingleOrNull();
    if (other == null) {
      await (delete(
        medications,
      )..where((t) => t.id.equals(log.medicationId))).go();
    }
  });

  static String _draftKey(Day day) => 'log_draft/${day.iso}';

  /// The unsaved changes of the record screen for [day], null if there are
  /// none. They are no record: nothing else reads them. A backup and an
  /// export must leave them out.
  Future<String?> readLogDraft(Day day) => readSetting(_draftKey(day));

  /// Keeps [draft] until the day is saved, null takes it away.
  ///
  /// Locking closes the diary right after the last change, so [close] waits for
  /// this. Once it has begun, a new draft fails and nothing is written.
  Future<void> writeLogDraft(Day day, String? draft) => _beforeClosing(
    guardFailures(() async {
      _stopIfClosing();
      if (draft == null) {
        await (delete(
          settings,
        )..where((t) => t.key.equals(_draftKey(day)))).go();
      } else {
        await into(settings).insertOnConflictUpdate(
          SettingsCompanion.insert(key: _draftKey(day), value: draft),
        );
      }
    }),
  );

  /// See [quickLabels].
  Future<List<Label>> readQuickLabels(Day today) => _run(() async {
    final count = countAll();
    final rows =
        await (selectOnly(dayLabels)
              ..addColumns([dayLabels.labelId, count])
              ..where(_within(dayLabels.day, quickLabelDays(today)))
              ..groupBy([dayLabels.labelId]))
            .get();
    return quickLabels(
      labels: await readLabels(),
      uses: {
        for (final row in rows) row.read(dayLabels.labelId)!: row.read(count)!,
      },
      topics: await readTrackingTopics() ?? const {},
    );
  });

  static const _predictionsKey = DiarySettings.showPredictions;

  /// Whether the user wants to see predictions, the `enabled` of
  /// `predictIfEnabled`. True until it is switched off.
  Future<bool> readShowPredictions() async =>
      await readSetting(_predictionsKey) != 'off';

  Future<void> writeShowPredictions(bool show) =>
      writeSetting(_predictionsKey, show ? null : 'off');

  /// Whether the user entered anything that a restore could overwrite: a record
  /// on any day, a period, or a label or medication of their own. The period
  /// from the welcome counts. The choice of topics and the built-in labels do
  /// not, unlike in [hasRecords].
  ///
  /// If not, a screen can restore with `RestoreMode.replace` without asking.
  Future<bool> hasEntries() => _run(() async {
    final row = await customSelect(
      'SELECT $_anyEntry '
      'OR EXISTS (SELECT 1 FROM periods) '
      'OR EXISTS (SELECT 1 FROM period_days) AS used',
    ).getSingle();
    return row.read<bool>('used');
  });

  /// Whether the diary holds anything of the user: a record on any day, a
  /// period, a label or medication of their own, or a choice of topics, even of
  /// none.
  Future<bool> hasRecords() => _run(() async {
    final row = await customSelect(
      'SELECT $_anyEntry '
      'OR EXISTS (SELECT 1 FROM periods) '
      'OR EXISTS (SELECT 1 FROM period_days) '
      'OR EXISTS (SELECT 1 FROM settings WHERE "key" = ?) AS used',
      variables: [Variable.withString(_topicsKey)],
    ).getSingle();
    return row.read<bool>('used');
  });

  Future<String?> readSetting(String key) => _run(() async {
    final row = await (select(
      settings,
    )..where((t) => t.key.equals(key))).getSingleOrNull();
    return row?.value;
  });

  /// Writes a setting, or removes it when [value] is `null`.
  Future<void> writeSetting(String key, String? value) => _run(() async {
    if (value == null) {
      await (delete(settings)..where((t) => t.key.equals(key))).go();
    } else {
      await into(settings).insertOnConflictUpdate(
        SettingsCompanion.insert(key: key, value: value),
      );
    }
  });

  /// Everything the user recorded, from one moment. For the backup and the CSV
  /// file.
  ///
  /// [close] ends the reading with a [DatabaseFailure].
  Future<DiaryContent> readContent() => _beforeClosing(_run(_readContent));

  /// Replaces everything the user recorded by what [change] makes of it. All of
  /// it is written or nothing.
  ///
  /// [change] must return content that keeps the rules of this class, see
  /// `mergeDiaries`. The ids in it only tie its lists together. The rows get
  /// new ids, so every screen has to read again.
  ///
  /// The diary does not belong to the welcome screens afterwards, and unsaved
  /// drafts are gone: they could overwrite a restored day. Other settings that
  /// are not in [DiarySettings.all] stay, or go too with [dropOtherSettings].
  ///
  /// [close] waits for the end. It stops the change if nothing is written yet.
  Future<void> changeContent(
    Future<DiaryContent> Function(DiaryContent stored) change, {
    required bool dropOtherSettings,
  }) => _beforeClosing(
    _run(() async {
      final content = await change(await _readContent());
      _stopIfClosing();
      await _writeContent(content, dropOtherSettings: dropOtherSettings);
    }),
  );

  Future<DiaryContent> _readContent() async {
    Future<List<D>> all<T extends Table, D>(
      TableInfo<T, D> table,
      List<Expression<Object>> order,
    ) {
      _stopIfClosing();
      return (select(table)..orderBy([
            for (final column in order) (_) => OrderingTerm(expression: column),
          ]))
          .get();
    }

    await _settleDayEdits();
    final content = DiaryContent(
      labels: await all(labels, [labels.id]),
      medications: await all(medications, [medications.id]),
      dayLogs: await all(dayLogs, [dayLogs.day]),
      dayLabels: await all(dayLabels, [dayLabels.day, dayLabels.labelId]),
      medicationLogs: await all(medicationLogs, [
        medicationLogs.day,
        medicationLogs.id,
      ]),
      periodEntries: await all(periodEntries, [periodEntries.start]),
      periodDays: await all(periodDays, [periodDays.day]),
      periods: await all(periods, [periods.start]),
      longCycleAnswers: await readLongCycleAnswers(),
      settings: {
        for (final setting in await all(settings, [settings.key]))
          if (DiarySettings.all.contains(setting.key))
            setting.key: setting.value,
      },
      editedAt: {
        for (final edit in await all(dayEdits, [dayEdits.day]))
          edit.day: edit.editedAt,
      },
    );
    // From here on a copy of the diary can be somewhere else.
    await customStatement(forgetNotedDays);
    return content;
  }

  Future<void> _writeContent(
    DiaryContent content, {
    required bool dropOtherSettings,
  }) async {
    // A row must not get an id that an open screen still holds.
    final used = {
      for (final row in await customSelect(
        'SELECT name, seq FROM sqlite_sequence',
      ).get())
        row.read<String>('name'): row.read<int>('seq'),
    };
    int Function(int) newId(TableInfo<Table, Object?> table) {
      final base = used[table.actualTableName] ?? 0;
      return (id) => base + id;
    }

    final labelId = newId(labels);
    final medicationId = newId(medications);
    final entryId = newId(periodEntries);

    for (final table in <TableInfo<Table, Object?>>[
      periodDays,
      periodEntries,
      periods,
      longCycleAnswers,
      dayLogs,
      dayLabels,
      labels,
      medicationLogs,
      medications,
    ]) {
      await delete(table).go();
    }
    await (delete(settings)..where(
          (t) => dropOtherSettings
              ? const Constant(true)
              : t.key.isIn({...DiarySettings.all, _welcomeKey}) |
                    t.key
                        .substr(1, DiarySettings.draftPrefix.length)
                        .equals(DiarySettings.draftPrefix),
        ))
        .go();

    await batch((batch) {
      batch
        ..insertAll(labels, [
          for (final label in content.labels)
            LabelsCompanion.insert(
              id: Value(labelId(label.id)),
              key: Value(label.key),
              customName: Value(label.customName),
              group: label.group,
              kind: label.kind,
              enabled: Value(label.enabled),
              position: label.position,
            ),
        ])
        ..insertAll(medications, [
          for (final medication in content.medications)
            MedicationsCompanion.insert(
              id: Value(medicationId(medication.id)),
              name: medication.name,
              dose: Value(medication.dose),
              kind: medication.kind,
              enabled: Value(medication.enabled),
            ),
        ])
        ..insertAll(dayLogs, [
          for (final log in content.dayLogs)
            DayLogsCompanion.insert(
              day: log.day,
              bleeding: Value(log.bleeding),
              notPeriod: Value(log.notPeriod),
              pain: Value(log.pain),
              mood: Value(log.mood),
              sleepMinutes: Value(log.sleepMinutes),
              noSymptoms: Value(log.noSymptoms),
              note: Value(log.note),
            ),
        ])
        ..insertAll(dayLabels, [
          for (final record in content.dayLabels)
            DayLabelsCompanion.insert(
              day: record.day,
              labelId: labelId(record.labelId),
              severity: Value(record.severity),
              durationMinutes: Value(record.durationMinutes),
            ),
        ])
        ..insertAll(medicationLogs, [
          for (final log in content.medicationLogs)
            MedicationLogsCompanion.insert(
              day: log.day,
              medicationId: medicationId(log.medicationId),
              minuteOfDay: Value(log.minuteOfDay),
            ),
        ])
        ..insertAll(periodEntries, [
          for (final entry in content.periodEntries)
            PeriodEntriesCompanion.insert(
              id: Value(entryId(entry.id)),
              start: entry.start,
              end: entry.end,
            ),
        ])
        ..insertAll(periodDays, [
          for (final mark in content.periodDays)
            PeriodDaysCompanion.insert(
              day: mark.day,
              entry: entryId(mark.entry),
            ),
        ])
        ..insertAll(periods, [
          for (final period in content.periods)
            PeriodsCompanion.insert(
              start: period.start,
              end: period.end,
              excludedFromPrediction: Value(period.excludedFromPrediction),
              note: Value(period.note),
            ),
        ])
        ..insertAll(longCycleAnswers, [
          for (final MapEntry(key: cycle, value: answer)
              in content.longCycleAnswers.entries)
            LongCycleAnswersCompanion.insert(
              start: cycle.start,
              nextStart: cycle.nextStart,
              answer: answer,
            ),
        ])
        ..insertAll(settings, [
          for (final MapEntry(:key, :value) in content.settings.entries)
            SettingsCompanion.insert(key: key, value: value),
        ]);
    });
    // The backup can come from an app version with other built-in labels.
    await updateLabelCatalog();

    // The days keep the times that came with them.
    await customStatement(forgetNotedDays);
    await delete(dayEdits).go();
    await batch(
      (batch) => batch.insertAll(dayEdits, [
        for (final MapEntry(key: day, value: time) in content.editedAt.entries)
          DayEditsCompanion.insert(day: day, editedAt: time),
      ]),
    );
  }

  /// Waits until a running [readPatternRecords] has stopped, at most one query,
  /// and for [readContent] and [changeContent].
  /// Closing in the middle of its transaction would raise an error in the
  /// isolate of the database, where nobody can catch it.
  @override
  Future<void> close() => guardFailures(() async {
    _closing = true;
    await Future.wait(_unfinished.toList());
    await super.close();
  });
}
