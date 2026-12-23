import 'package:regula/data/database_failure.dart';
import 'package:regula/data/database_key.dart';
import 'package:sqlite3/common.dart';

const _cipher = 'sqlcipher';
const _notADatabase = 26;

/// Selects the cipher and checks that the linked SQLite knows it.
///
/// Plain SQLite ignores unknown pragmas and would write readable files, so an
/// empty answer stops here.
void requireCipher(CommonDatabase database) {
  final ResultSet answer;
  try {
    database.execute("PRAGMA cipher = '$_cipher'");
    answer = database.select('PRAGMA cipher');
  } on SqliteException catch (e) {
    throw DatabaseFailure(
      DatabaseFailureKind.cipherUnavailable,
      resultCode: e.extendedResultCode,
    );
  }
  if (answer.isEmpty || answer.first.columnAt(0) != _cipher) {
    throw const DatabaseFailure(DatabaseFailureKind.cipherUnavailable);
  }
}

/// Runs right after the file is opened, before anything is read or written.
///
/// Clears [key], also on failure. The isolate of the database runs this with
/// its own copy, which nobody else could clear.
void unlock(CommonDatabase database, DatabaseKey key) {
  try {
    requireCipher(database);
    database
      ..execute('PRAGMA key = ${key.toSqlLiteral()}')
      // The key is only checked when the first page is read.
      ..select('SELECT count(*) FROM sqlite_master')
      // Temporary tables are not encrypted, so they must not reach the disk.
      ..execute('PRAGMA temp_store = MEMORY');
  } on SqliteException catch (e) {
    throw DatabaseFailure(
      e.resultCode == _notADatabase
          ? DatabaseFailureKind.keyRejected
          : DatabaseFailureKind.operation,
      resultCode: e.extendedResultCode,
    );
  } finally {
    key.clear();
  }
}
