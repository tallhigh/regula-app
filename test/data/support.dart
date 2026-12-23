import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:regula/data/database_failure.dart';
import 'package:regula/data/database_key.dart';

/// Fixed key for tests. [seed] gives a different key.
DatabaseKey testKey([int seed = 1]) =>
    DatabaseKey(List.generate(32, (i) => (i * 7 + seed) % 256));

/// A path in a new folder that is removed after the test.
File tempDatabaseFile() {
  final directory = Directory.systemTemp.createTempSync('regula_test');
  addTearDown(() => directory.deleteSync(recursive: true));
  return File('${directory.path}/diary/diary.db');
}

Matcher throwsFailure(DatabaseFailureKind kind) => throwsA(
  isA<DatabaseFailure>().having((failure) => failure.kind, 'kind', kind),
);
