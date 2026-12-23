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
    required this.dayLabels,
    required this.medicationLogs,
  });

  /// Periods that touch the month.
  final List<Period> periods;
  final List<DayLog> dayLogs;
  final List<DayLabel> dayLabels;
  final List<MedicationLog> medicationLogs;
}

/// The encrypted diary. All errors are [DatabaseFailure]s.
@DriftDatabase(
  tables: [
    Periods,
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
  static Future<RegulaDatabase> open(File file, DatabaseKey key) async {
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
  /// A record without any value is removed: the day is "not recorded".
  Future<PeriodChanges> saveDayLog(DayLog log) => transaction(() async {
    final changes = await _periodChanges(log);
    if (log.isEmpty) {
      await (delete(dayLogs)..where((t) => t.day.equalsValue(log.day))).go();
    } else {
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

    await (delete(periods)..where((t) => t.id.isIn(changes.deletedIds))).go();
    for (final period in changes.updated) {
      await (update(periods)..where((t) => t.id.equals(period.id))).write(
        PeriodsCompanion(
          start: Value(period.start),
          end: Value(period.end),
          excludedFromPrediction: Value(period.excludedFromPrediction),
          note: Value(period.note),
        ),
      );
    }
    for (final period in changes.inserted) {
      await into(periods).insert(
        PeriodsCompanion.insert(
          start: period.start,
          end: Value(period.end),
          excludedFromPrediction: Value(period.excludedFromPrediction),
          note: Value(period.note),
        ),
      );
    }
    return changes;
  });

  Future<PeriodChanges> _periodChanges(DayLog log) async {
    final rows =
        await (selectOnly(dayLogs)
              ..addColumns([dayLogs.day, dayLogs.bleeding])
              ..where(dayLogs.bleeding.isNotNull()))
            .get();
    return updatePeriods(
      periods: await select(periods).get(),
      bleeding: {
        for (final row in rows)
          row.readWithConverter(dayLogs.day)!:
              Bleeding.values[row.read(dayLogs.bleeding)!],
      },
      day: log.day,
      level: log.bleeding,
    );
  }

  Future<MonthRecords> readMonth(int year, int month) {
    final first = Day(year, month, 1);
    final next = month == 12 ? Day(year + 1, 1, 1) : Day(year, month + 1, 1);
    Expression<bool> inMonth(Expression<String> day) =>
        day.isBiggerOrEqualValue(first.iso) & day.isSmallerThanValue(next.iso);

    return transaction(
      () async => MonthRecords(
        periods:
            await (select(periods)
                  ..where(
                    (t) =>
                        t.start.isSmallerThanValue(next.iso) &
                        coalesce([t.end, t.start])
                            .isBiggerOrEqualValue(first.iso),
                  )
                  ..orderBy([(t) => OrderingTerm(expression: t.start)]))
                .get(),
        dayLogs:
            await (select(dayLogs)
                  ..where((t) => inMonth(t.day))
                  ..orderBy([(t) => OrderingTerm(expression: t.day)]))
                .get(),
        dayLabels: await (select(
          dayLabels,
        )..where((t) => inMonth(t.day))).get(),
        medicationLogs: await (select(
          medicationLogs,
        )..where((t) => inMonth(t.day))).get(),
      ),
    );
  }

  Future<String?> readSetting(String key) async {
    final row = await (select(
      settings,
    )..where((t) => t.key.equals(key))).getSingleOrNull();
    return row?.value;
  }

  /// Writes a setting, or removes it when [value] is `null`.
  Future<void> writeSetting(String key, String? value) async {
    if (value == null) {
      await (delete(settings)..where((t) => t.key.equals(key))).go();
    } else {
      await into(settings).insertOnConflictUpdate(
        SettingsCompanion.insert(key: key, value: value),
      );
    }
  }
}
