import 'package:regula/domain/day.dart';

/// Shortest backup password, in Unicode code points.
const minBackupPasswordLength = 8;

/// Whether a password in UTF-8 is long enough. It works on the bytes, because a
/// `String` cannot be cleared from memory.
bool isBackupPasswordLongEnough(List<int> utf8Password) =>
    // Every byte but the continuation bytes starts a code point.
    utf8Password.where((byte) => byte & 0xC0 != 0x80).length >=
    minBackupPasswordLength;

/// The name to suggest for a backup. It says nothing about the content.
String backupFileName(Day today) => 'regula-${today.iso}.regula';

/// The day in a name from [backupFileName]. Null if the file was renamed. A
/// copy like `regula-2026-12-06 (1).regula` still counts.
Day? dayOfBackupFile(String name) {
  final match = RegExp(r'^regula-(\d{4}-\d{2}-\d{2})\b').firstMatch(name);
  if (match == null) return null;
  try {
    return Day.parse(match[1]!);
  } on FormatException {
    return null;
  }
}

/// Larger files are refused before they are read. Five years with something on
/// every day need less than 0.5 MB.
const maxBackupFileBytes = 32 * 1024 * 1024;

/// The name to suggest for a CSV file. It says nothing about the content.
String csvFileName(Day today) => 'regula-${today.iso}.csv';
