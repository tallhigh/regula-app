import 'package:drift/drift.dart' hide isNull;
import 'package:drift_dev/api/migrations_native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:regula/data/database_failure.dart';
import 'package:regula/data/regula_database.dart';
import 'package:regula/domain/day.dart';
import 'package:regula/domain/records.dart';

import 'generated/schema.dart';
import 'support.dart';

typedef _Step = Future<void> Function(Migrator);

/// Stands in for a later app version.
class _LaterDatabase extends RegulaDatabase {
  _LaterDatabase(super.executor, this.schemaVersion, this.upgradeSteps)
    : super.withExecutor();

  @override
  final int schemaVersion;

  @override
  // ignore: overridden_fields
  final Map<int, _Step> upgradeSteps;
}

void main() {
  test('every saved schema version upgrades to the current schema', () async {
    final verifier = SchemaVerifier(GeneratedHelper());
    // `make-migrations` adds a version to this list for each new schema.
    expect(GeneratedHelper.versions.last, 1);
    for (final version in GeneratedHelper.versions) {
      final connection = await verifier.startAt(version);
      final database = RegulaDatabase.withExecutor(connection);
      await verifier.migrateAndValidate(database, database.schemaVersion);
      await database.close();
    }
  });

  group('on an encrypted file', () {
    final day = Day(2026, 12, 1);

    test('an upgrade keeps what the user recorded', () async {
      final file = tempDatabaseFile();
      final first = await RegulaDatabase.open(file, testKey());
      await first.saveDayLog(
        DayLog(day: day, bleeding: Bleeding.medium, pain: 0, note: 'n'),
      );
      await first.writeSetting('a', '1');
      await first.close();

      final later = _LaterDatabase(
        RegulaDatabase.encryptedExecutor(file, testKey()),
        3,
        {
          1: (m) => m.database.customStatement(
            'ALTER TABLE day_logs ADD COLUMN extra INTEGER',
          ),
          2: (m) =>
              m.database.customStatement('CREATE TABLE more (id INTEGER)'),
        },
      );
      addTearDown(later.close);

      final month = await later.readMonth(2026, 12);
      expect(month.dayLogs.single.note, 'n');
      expect(month.dayLogs.single.pain, 0);
      expect(month.dayLogs.single.mood, isNull);
      expect(month.periods.single.start, day);
      expect(await later.readSetting('a'), '1');
      final columns = await later
          .customSelect('SELECT extra FROM day_logs')
          .getSingle();
      expect(columns.data, {'extra': null});
      final version = await later
          .customSelect('PRAGMA user_version')
          .getSingle();
      expect(version.data.values.single, 3);
    });

    test('a failed upgrade leaves the file at the old version', () async {
      final file = tempDatabaseFile();
      final first = await RegulaDatabase.open(file, testKey());
      await first.saveDayLog(DayLog(day: day, note: 'n'));
      await first.close();

      final broken = _LaterDatabase(
        RegulaDatabase.encryptedExecutor(file, testKey()),
        3,
        {
          1: (m) => m.database.customStatement('DELETE FROM day_logs'),
          2: (m) => m.database.customStatement('not sql'),
        },
      );
      await expectLater(
        broken.customSelect('SELECT 1').get(),
        throwsFailure(DatabaseFailureKind.operation),
      );
      await broken.close();

      final again = await RegulaDatabase.open(file, testKey());
      addTearDown(again.close);
      expect((await again.readMonth(2026, 12)).dayLogs.single.note, 'n');
    });

    test('a file from a newer app version is refused, not changed', () async {
      final file = tempDatabaseFile();
      final newer = _LaterDatabase(
        RegulaDatabase.encryptedExecutor(file, testKey()),
        2,
        const {},
      );
      await newer.saveDayLog(DayLog(day: day, note: 'n'));
      await newer.close();

      final before = file.readAsBytesSync();
      await expectLater(
        RegulaDatabase.open(file, testKey()),
        throwsFailure(DatabaseFailureKind.unsupportedSchema),
      );
      expect(file.readAsBytesSync(), before);
    });
  });
}
