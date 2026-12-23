import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:regula/data/database_failure.dart';
import 'package:regula/data/database_key.dart';
import 'package:regula/data/regula_database.dart';
import 'package:regula/domain/day.dart';
import 'package:regula/domain/records.dart';

/// Shows on a phone or simulator that the app links SQLite with encryption.
///
/// On iOS, opening also sets the folder protection and reads it back: the
/// backup exclusion everywhere, the protection class on a real phone only.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('the encrypted database works on the device', (tester) async {
    await tester.runAsync(() async {
      const note = 'known-note-text-0123456789';
      DatabaseKey key(int seed) =>
          DatabaseKey(List.generate(32, (i) => (i * 7 + seed) % 256));
      final folder = await Directory.systemTemp.createTemp('regula_test');
      addTearDown(() => folder.delete(recursive: true));
      final file = File('${folder.path}/diary/diary.db');

      final database = await RegulaDatabase.open(file, key(1));
      final cipher = await database.customSelect('PRAGMA cipher').getSingle();
      expect(cipher.data.values.single, 'sqlcipher');
      await database.saveDayLog(
        DayLog(day: Day(2026, 12, 1), bleeding: Bleeding.light, note: note),
      );
      await database.close();

      final raw = latin1.decode(await file.readAsBytes());
      expect(raw.contains(note), isFalse);
      expect(raw.contains('SQLite format 3'), isFalse);

      await expectLater(
        RegulaDatabase.open(file, key(2)),
        throwsA(
          isA<DatabaseFailure>().having(
            (failure) => failure.kind,
            'kind',
            DatabaseFailureKind.keyRejected,
          ),
        ),
      );

      final again = await RegulaDatabase.open(file, key(1));
      final month = await again.readMonth(2026, 12);
      expect(month.dayLogs.single.note, note);
      expect(month.periods, hasLength(1));
      await again.close();
    });
  });
}
