import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:regula/services/session/diary_files.dart';
import 'package:regula/services/session/lock_timeout.dart';

import 'support.dart';

void main() {
  test('an erasure that is still open is never forgotten', () {
    final files = DiaryFiles(TestPhone().root);
    expect(files.hasData(), isFalse);
    expect(files.erasing, isEmpty);
    files
      ..startErasing({0})
      ..startErasing({1});
    expect(files.erasing, {0, 1});
    // An open erasure still counts as data of this install.
    expect(files.hasData(), isTrue);
    files.finishErasing(0);
    expect(files.erasing, {1});
    files.finishErasing(1);
    // The reminders are still to be cleared.
    expect(files.erasing, isEmpty);
    expect(files.erasingReminders, isTrue);
    files.finishErasingReminders();
    expect(files.erasingReminders, isFalse);
    expect(files.hasData(), isFalse);
  });

  test('the key goes first, whatever happens to the database', () {
    for (final slot in [0, 1]) {
      final files = DiaryFiles(TestPhone().root);
      // A folder with content cannot be deleted like a file.
      File('${files.database(slot).path}/x').createSync(recursive: true);
      files.key(slot).createSync();
      expect(() => files.delete(slot), throwsA(isA<FileSystemException>()));
      expect(files.key(slot).existsSync(), isFalse);
    }
  });

  test('a missing root folder is an error, not a "no"', () {
    final phone = TestPhone();
    final root = phone.root;
    final files = DiaryFiles(root);
    root.deleteSync();
    expect(files.hasData, throwsA(anything));
    root.createSync();
  });

  test('delays are the ones of the design', () {
    expect(
      [for (final delay in LockTimeout.values) delay.duration.inMinutes],
      [0, 1, 5],
    );
  });
}
