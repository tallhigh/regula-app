import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter/foundation.dart';
import 'package:regula/data/cipher.dart';
import 'package:regula/data/database_failure.dart';
import 'package:regula/data/database_key.dart';
import 'package:regula/data/failure_interceptor.dart';
import 'package:regula/data/tables.dart';
import 'package:regula/domain/day.dart';
import 'package:regula/domain/period_entries.dart';
import 'package:regula/domain/period_rules.dart';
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
    DayLogs,
    Labels,
    DayLabels,
    Medications,
    MedicationLogs,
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
      ).interceptWith(FailureInterceptor());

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
    beforeOpen: (_) => customStatement('PRAGMA foreign_keys = ON'),
  );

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
  Future<PeriodResult> saveDayLog(DayLog log, {bool confirmed = false}) =>
      _changePeriods(
        changed: DayRange(log.day, log.day),
        levels: {log.day: log.bleeding},
        confirmed: confirmed,
        write: () => _writeDayLog(log),
      );

  /// Enters a period by hand. No bleeding level is made up for its days.
  ///
  /// See [planEntries] for what happens to earlier entries in the range.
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
  /// bleeding levels of its days. All other values of those days stay.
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

  Future<T> _run<T>(Future<T> Function() action) =>
      guardFailures(() => transaction(action));

  Future<Period> _period(int id) async =>
      await (select(
        periods,
      )..where((t) => t.id.equals(id))).getSingleOrNull() ??
      (throw const DatabaseFailure(DatabaseFailureKind.invalidInput));

  static bool _bled(Bleeding? level) => level != null && level != Bleeding.none;

  /// Days recorded as "none" that would cut the entered [range] short or in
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
  /// Returns [ConfirmationNeeded] before the first write if a note, an
  /// exclusion or a recorded level would be lost and [confirmed] is false.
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
    final (:range, :bleeding, :marked) = await _recordsAround(changed);

    final cleared = clear?.call(bleeding) ?? const <Day>[];
    for (final MapEntry(key: day, value: level) in levels.entries) {
      level == null ? bleeding.remove(day) : bleeding[day] = level;
    }
    cleared.forEach(bleeding.remove);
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
    final plan = planPeriods(
      stored,
      periodRanges(bleeding: bleeding, marked: marked),
    );
    if (!confirmed && (plan.losesDetails || cleared.isNotEmpty)) {
      return ConfirmationNeeded(
        removed: plan.removed,
        merged: plan.merged,
        clearedDays: cleared,
      );
    }

    await write?.call();
    for (final day in cleared) {
      await _clearBleeding(day);
    }
    if (entryPlan != null) await _applyEntryPlan(entryPlan);
    if (edited != null) await _writePeriod(edited);
    await _applyPlan(plan);
    await _dropEmptyEntries();
    return PeriodsSaved(await _periodsIn(added ?? changed));
  });

  /// The records of all days that can matter for a change in [changed].
  Future<({DayRange range, Map<Day, Bleeding> bleeding, Set<Day> marked})>
  _recordsAround(DayRange changed) async {
    for (var margin = 32; ; margin *= 2) {
      final loaded = DayRange(
        changed.start.addDays(-margin),
        changed.end.addDays(margin),
      );
      final logs =
          await (selectOnly(dayLogs)
                ..addColumns([dayLogs.day, dayLogs.bleeding])
                ..where(
                  dayLogs.bleeding.isNotNull() & _within(dayLogs.day, loaded),
                ))
              .get();
      final bleeding = {
        for (final row in logs)
          row.readWithConverter(dayLogs.day)!:
              Bleeding.values[row.read(dayLogs.bleeding)!],
      };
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

  Future<void> _writeDayLog(DayLog log) async {
    if (log.isEmpty) {
      await (delete(dayLogs)..where((t) => t.day.equalsValue(log.day))).go();
      return;
    }
    await into(dayLogs).insertOnConflictUpdate(
      DayLogsCompanion.insert(
        day: log.day,
        bleeding: Value(log.bleeding),
        pain: Value(log.pain),
        mood: Value(log.mood),
        sleepMinutes: Value(log.sleepMinutes),
        note: Value(log.note),
      ),
    );
  }

  Future<void> _clearBleeding(Day day) async {
    final log = await (select(
      dayLogs,
    )..where((t) => t.day.equalsValue(day))).getSingle();
    await _writeDayLog(
      DayLog(
        day: day,
        pain: log.pain,
        mood: log.mood,
        sleepMinutes: log.sleepMinutes,
        note: log.note,
      ),
    );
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

  @override
  Future<void> close() => guardFailures(super.close);
}
