import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:regula/domain/backup_rules.dart';
import 'package:regula/domain/day.dart';

void main() {
  test('a password has at least eight characters', () {
    for (final (text, enough) in [
      ('', false),
      ('1234567', false),
      ('12345678', true),
      ('şşşşşşş', false),
      ('şşşşşşşş', true),
      ('🩸🩸🩸🩸🩸🩸🩸', false),
      ('🩸🩸🩸🩸🩸🩸🩸🩸', true),
    ]) {
      expect(isBackupPasswordLongEnough(utf8.encode(text)), enough);
    }
  });

  test('a file name has the app and the day, nothing else', () {
    expect(backupFileName(Day(2026, 12, 6)), 'regula-2026-12-06.regula');
    expect(csvFileName(Day(2028, 2, 29)), 'regula-2028-02-29.csv');
  });

  test('the day comes from the name of the app only', () {
    expect(dayOfBackupFile(backupFileName(Day(2024, 2, 29))), Day(2024, 2, 29));
    expect(dayOfBackupFile('regula-2026-12-06 (1).regula'), Day(2026, 12, 6));
    for (final name in [
      '',
      'regula-2026-02-29.regula',
      'a-2026-12-06.regula',
    ]) {
      expect(dayOfBackupFile(name), isNull);
    }
  });
}
