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

/// The name to suggest for a CSV file. It says nothing about the content.
String csvFileName(Day today) => 'regula-${today.iso}.csv';
