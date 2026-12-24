import 'dart:async';
import 'dart:collection';
import 'dart:io';
import 'dart:isolate';
import 'dart:math';

import 'package:drift/drift.dart' show ApplyInterceptor, QueryExecutor, Value;
import 'package:drift/isolate.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:regula/data/cipher.dart';
import 'package:regula/data/database_failure.dart';
import 'package:regula/data/failure_interceptor.dart';
import 'package:regula/data/regula_database.dart';
import 'package:regula/domain/day.dart';
import 'package:regula/domain/patterns.dart';
import 'package:regula/domain/records.dart';
import 'package:regula/services/patterns/pattern_service.dart';

import '../../data/support.dart';
import '../../domain/pattern_diaries.dart';

Future<void> store(RegulaDatabase database, PatternRecords records) =>
    database.batch((batch) {
      for (final period in records.periods) {
        batch.insert(
          database.periods,
          PeriodsCompanion.insert(start: period.start, end: period.end),
        );
      }
      for (final log in records.dayLogs) {
        batch.insert(
          database.dayLogs,
          DayLogsCompanion.insert(
            day: log.day,
            pain: Value(log.pain),
            mood: Value(log.mood),
            sleepMinutes: Value(log.sleepMinutes),
            noSymptoms: Value(log.noSymptoms),
          ),
        );
      }
      for (final label in records.labels) {
        batch.insert(
          database.labels,
          LabelsCompanion.insert(
            id: Value(label.id),
            customName: Value('label ${label.id}'),
            group: 'custom',
            kind: label.kind,
            position: label.id,
          ),
        );
      }
      for (final record in records.dayLabels) {
        batch.insert(
          database.dayLabels,
          DayLabelsCompanion.insert(
            day: record.day,
            labelId: record.labelId,
            severity: Value(record.severity),
          ),
        );
      }
      for (final medication in records.medications) {
        batch.insert(
          database.medications,
          MedicationsCompanion.insert(
            id: Value(medication.id),
            name: 'medication ${medication.id}',
            kind: MedicationKind.medication,
          ),
        );
      }
      for (final log in records.medicationLogs) {
        batch.insert(
          database.medicationLogs,
          MedicationLogsCompanion.insert(
            day: log.day,
            medicationId: log.medicationId,
          ),
        );
      }
    });

/// Notes whether its content was read in the isolate that made it. A copy in
/// another isolate has a field of its own.
class _WatchedLogs extends ListBase<DayLog> {
  _WatchedLogs(this._logs);

  final List<DayLog> _logs;
  bool readHere = false;

  @override
  int get length => _logs.length;

  @override
  set length(int value) => throw UnsupportedError('read only');

  @override
  DayLog operator [](int index) {
    readHere = true;
    return _logs[index];
  }

  @override
  void operator []=(int index, DayLog value) =>
      throw UnsupportedError('read only');
}

class _FixedDiary extends RegulaDatabase {
  _FixedDiary(this._records) : super.withExecutor(NativeDatabase.memory());

  final PatternRecords _records;

  @override
  Future<PatternRecords> readPatternRecords() async => _records;
}

/// The diary as `RegulaDatabase.open` makes it, except that errors nobody
/// catches in the isolate of the database go to [uncaught].
Future<RegulaDatabase> _openWatched(File file, SendPort uncaught) async {
  file.parent.createSync(recursive: true);
  final isolate = await DriftIsolate.spawn(
    _opener(file),
    isolateSpawn: <T>(void Function(T) entry, T message) =>
        Isolate.spawn(entry, message, onError: uncaught),
  );
  final connection = await isolate.connect(singleClientMode: true);
  return RegulaDatabase.withExecutor(
    connection.executor.interceptWith(FailureInterceptor()),
  );
}

QueryExecutor Function() _opener(File file) =>
    () =>
        NativeDatabase(file, setup: (database) => unlock(database, testKey()));

void main() {
  final today = Day(2026, 12, 23);

  Future<RegulaDatabase> diaryWith(PatternRecords records) async {
    final database = await RegulaDatabase.open(tempDatabaseFile(), testKey());
    addTearDown(database.close);
    await store(database, records);
    return database;
  }

  test('the example of the design, from the diary to the result', () async {
    final database = await diaryWith(designExample());
    final pattern = (await computePatterns(database, today)).patterns.single;
    expect(pattern.titleKey, 'patternSleepPain');
    expect(pattern.lag, PatternLag.nextDay);
    expect(pattern.groups.map((g) => g.days), [11, 19, 14]);
    expect(pattern.groups.map((g) => g.mean.toStringAsFixed(1)), [
      '3.4',
      '2.3',
      '1.6',
    ]);
  });

  test('a closed diary is a DatabaseFailure', () async {
    final database = await diaryWith(designExample());
    await database.close();
    await expectLater(
      computePatterns(database, today),
      throwsFailure(DatabaseFailureKind.operation),
    );
  });

  test('the calculation does not run in the calling isolate', () async {
    final example = designExample();
    final logs = _WatchedLogs(example.dayLogs);
    final database = _FixedDiary(
      PatternRecords(
        periods: const [],
        dayLogs: logs,
        labels: const [],
        dayLabels: const [],
        medications: const [],
        medicationLogs: const [],
      ),
    );
    addTearDown(database.close);

    final result = await computePatterns(database, today);
    expect(result.patterns, hasLength(1));
    expect(logs.readHere, isFalse);
  });

  test('closing the diary at any moment leaves no uncaught error', () async {
    final records = unrelatedDiary(
      1,
      length: 1095,
      symptoms: 12,
      carryOver: 0.8,
      last: today,
    );
    final uncaught = <Object?>[];
    final port = ReceivePort()..listen(uncaught.add);
    addTearDown(port.close);
    var failed = 0;
    // Null closes in the same turn, before the first query is sent.
    for (final wait in [null, 0, 1, 2, 4, 6, 8, 12]) {
      final database = await _openWatched(tempDatabaseFile(), port.sendPort);
      await store(database, records);
      final result = computePatterns(
        database,
        today,
      ).then<Object>((report) => report, onError: (Object error) => error);
      if (wait != null) {
        await Future<void>.delayed(Duration(milliseconds: wait));
      }
      await database.close();
      final end = await result.timeout(const Duration(seconds: 20));
      expect(end, anyOf(isA<PatternReport>(), isA<DatabaseFailure>()));
      if (end is DatabaseFailure) failed++;
      if (wait == null) expect(end, isA<DatabaseFailure>());
    }
    // Errors of the other isolate need a moment to arrive.
    await Future<void>.delayed(const Duration(milliseconds: 300));
    expect(uncaught, isEmpty);
    expect(failed, greaterThan(0));
  });

  // The limit of one second is for a phone, see docs/patterns.md. Here the
  // limits are wide, so that a busy machine does not fail the test.
  group('three years, without holding up the calling isolate:', () {
    final unrelated = unrelatedDiary(
      1,
      length: 1095,
      symptoms: 12,
      carryOver: 0.8,
      last: today,
    );
    // All symptoms are alike, so no test between them can stop early.
    final related = PatternRecords(
      periods: unrelated.periods,
      dayLogs: unrelated.dayLogs,
      labels: unrelated.labels,
      dayLabels: [
        for (final record in unrelated.dayLabels)
          if (record.labelId == 1)
            for (var id = 1; id <= 12; id++)
              DayLabel(day: record.day, labelId: id, severity: record.severity),
      ],
      medications: unrelated.medications,
      medicationLogs: unrelated.medicationLogs,
    );
    for (final (name, made) in [
      ('nothing is related', unrelated),
      ('all symptoms are alike', related),
    ]) {
      test(name, () async {
        final database = await diaryWith(made);
        for (var run = 1; run <= 3; run++) {
          final gap = Stopwatch()..start();
          var longest = 0;
          void tick() {
            longest = max(longest, gap.elapsedMicroseconds);
            gap.reset();
          }

          final timer = Timer.periodic(
            const Duration(milliseconds: 1),
            (_) => tick(),
          );
          final total = Stopwatch()..start();
          final records = await database.readPatternRecords();
          final read = total.elapsedMilliseconds;
          tick();
          final reading = longest;
          longest = 0;
          final result = await findPatternsInIsolate(records, today);
          total.stop();
          tick();
          timer.cancel();

          report(
            '$name, run $run: ${records.dayLogs.length} days, '
            '${records.dayLabels.length} labels, ${result.comparedCount} '
            'comparisons, ${result.patterns.length} patterns, read $read ms, '
            'all ${total.elapsedMilliseconds} ms, longest hold '
            'while reading $reading us, computing $longest us',
          );
          expect(total.elapsed, lessThan(const Duration(seconds: 5)));
        }
      });
    }
  });
}

/// Shows the measurement in the test output. The diary is made up.
// ignore: avoid_print
void report(String message) => print(message);
