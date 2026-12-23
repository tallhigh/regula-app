import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:flutter_test/flutter_test.dart';
import 'package:regula/data/cipher.dart';
import 'package:regula/data/database_failure.dart';
import 'package:regula/data/database_key.dart';
import 'package:regula/data/regula_database.dart';
import 'package:regula/domain/day.dart';
import 'package:regula/domain/records.dart';
import 'package:sqlite3/common.dart';
import 'package:sqlite3/sqlite3.dart';

import 'support.dart';

/// Answers `PRAGMA cipher` like SQLite built without encryption.
class _PlainSqlite extends Fake implements CommonDatabase {
  final statements = <String>[];

  @override
  void execute(String sql, [List<Object?> parameters = const []]) =>
      statements.add(sql);

  @override
  ResultSet select(String sql, [List<Object?> parameters = const []]) {
    statements.add(sql);
    return ResultSet([], null, []);
  }
}

bool _contains(List<int> haystack, List<int> needle) {
  outer:
  for (var i = 0; i <= haystack.length - needle.length; i++) {
    for (var j = 0; j < needle.length; j++) {
      if (haystack[i + j] != needle[j]) continue outer;
    }
    return true;
  }
  return false;
}

void main() {
  const note = 'known-note-text-0123456789';

  Future<File> writeDiary() async {
    final file = tempDatabaseFile();
    final database = await RegulaDatabase.open(file, testKey());
    await database.saveDayLog(DayLog(day: Day(2026, 12, 1), note: note));
    await database.close();
    return file;
  }

  test('the linked SQLite answers PRAGMA cipher', () async {
    final database = await RegulaDatabase.open(tempDatabaseFile(), testKey());
    addTearDown(database.close);
    final row = await database.customSelect('PRAGMA cipher').getSingle();
    expect(row.data.values.single, 'sqlcipher');
  });

  test('the right key opens the file again', () async {
    final file = await writeDiary();
    final database = await RegulaDatabase.open(file, testKey());
    addTearDown(database.close);
    final month = await database.readMonth(2026, 12);
    expect(month.dayLogs.single.note, note);
  });

  test('a wrong key does not open the file and does not change it', () async {
    final file = await writeDiary();
    final before = file.readAsBytesSync();
    await expectLater(
      RegulaDatabase.open(file, testKey(2)),
      throwsFailure(DatabaseFailureKind.keyRejected),
    );
    expect(file.readAsBytesSync(), before);
  });

  test('the file does not open without a key', () async {
    final file = await writeDiary();
    final raw = sqlite3.open(file.path);
    addTearDown(raw.close);
    expect(
      () => raw.select('SELECT * FROM day_logs'),
      throwsA(isA<SqliteException>().having((e) => e.resultCode, 'code', 26)),
    );
  });

  test('a known note is not found in any raw file', () async {
    final file = tempDatabaseFile();
    final database = await RegulaDatabase.open(file, testKey());
    await database.saveDayLog(DayLog(day: Day(2026, 12, 1), note: note));

    void expectHidden() {
      final files = file.parent.listSync().whereType<File>().toList();
      expect(files, isNotEmpty);
      for (final f in files) {
        final bytes = f.readAsBytesSync();
        expect(_contains(bytes, utf8.encode(note)), isFalse);
        expect(_contains(bytes, utf8.encode('day_logs')), isFalse);
        expect(_contains(bytes, utf8.encode('SQLite format 3')), isFalse);
      }
    }

    expectHidden();
    // The side files of an open transaction are checked too.
    await database.transaction(() async {
      await database.saveDayLog(
        DayLog(day: Day(2026, 12, 1), note: '$note again'),
      );
      expectHidden();
    });
    await database.close();
    expectHidden();

    // The search does find the note in a file without encryption.
    final plain = File('${file.parent.path}/plain.db');
    sqlite3.open(plain.path)
      ..execute('CREATE TABLE t (note TEXT)')
      ..execute('INSERT INTO t VALUES (?)', [note])
      ..close();
    expect(_contains(plain.readAsBytesSync(), utf8.encode(note)), isTrue);
  });

  test('SQLite without encryption stops before the key and any write', () {
    final plain = _PlainSqlite();
    expect(
      () => unlock(plain, testKey()),
      throwsFailure(DatabaseFailureKind.cipherUnavailable),
    );
    expect(plain.statements, ["PRAGMA cipher = 'sqlcipher'", 'PRAGMA cipher']);
  });

  test('a folder that cannot be created is a storage failure', () async {
    final file = await writeDiary();
    await expectLater(
      RegulaDatabase.open(File('${file.path}/inside/diary.db'), testKey()),
      throwsFailure(DatabaseFailureKind.storageUnavailable),
    );
  });

  group('nothing private in error texts', () {
    test('the key', () async {
      final key = testKey();
      expect(key.toString(), 'DatabaseKey(hidden)');
      final hex = key.toSqlLiteral().substring(3, 67);
      expect(hex, matches(RegExp(r'^[0-9a-f]{64}$')));

      final closed = sqlite3.openInMemory()..close();
      final file = await writeDiary();
      for (final attempt in <Future<void> Function()>[
        () => RegulaDatabase.open(file, testKey(2)),
        () async => unlock(closed, key),
      ]) {
        Object? error;
        try {
          await attempt();
        } on Object catch (e) {
          error = e;
        }
        expect(error, isNotNull);
        expect('$error'.contains(hex), isFalse);
        expect('$error'.contains("x'"), isFalse);
      }
    });

    test('a key of the wrong length', () {
      expect(
        () => DatabaseKey([201, 202, 203]),
        throwsA(
          isA<ArgumentError>().having(
            (e) => '$e'.contains('201'),
            'shows bytes',
            isFalse,
          ),
        ),
      );
    });

    test('a key with numbers that are not bytes', () {
      for (final value in [256, 257, -1]) {
        expect(
          () => DatabaseKey(List.filled(32, value)),
          throwsA(
            isA<ArgumentError>().having(
              (e) => '$e'.contains('$value'),
              'shows bytes',
              isFalse,
            ),
          ),
        );
      }
      expect(DatabaseKey(List.filled(32, 255)), isA<DatabaseKey>());
    });

    test('a note in a rejected statement', () async {
      final database = await RegulaDatabase.open(tempDatabaseFile(), testKey());
      addTearDown(database.close);
      final log = DayLog(day: Day(2026, 12, 1), pain: 9, note: note);
      Object? error;
      try {
        await database.saveDayLog(log);
      } on Object catch (e) {
        error = e;
      }
      expect(error, isA<DatabaseFailure>());
      expect('$error'.contains(note), isFalse);
      expect('$error'.contains('2026'), isFalse);
      expect('$log'.contains(note), isFalse);

      // Batches and raw statements go through the same filter.
      await expectLater(
        database.batch(
          (b) => b.insert(
            database.dayLogs,
            DayLogsCompanion.insert(
              day: Day(2026, 12, 1),
              pain: const Value(9),
              note: const Value(note),
            ),
          ),
        ),
        throwsFailure(DatabaseFailureKind.operation),
      );
    });
  });

  test('a cleared key opens nothing', () {
    final key = testKey()..clear();
    expect(key.toSqlLiteral, throwsStateError);
    expect(key.clear, returnsNormally);
  });

  // This runs in the isolate of the database, on its own copy of the key.
  test('unlocking clears the key, also when it fails', () {
    final used = testKey();
    final file = tempDatabaseFile()..parent.createSync();
    final database = sqlite3.open(file.path);
    unlock(database, used);
    database.close();
    expect(used.toSqlLiteral, throwsStateError);

    final refused = testKey();
    expect(() => unlock(_PlainSqlite(), refused), throwsA(anything));
    expect(refused.toSqlLiteral, throwsStateError);
  });
}
