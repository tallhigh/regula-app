enum DatabaseFailureKind {
  /// The linked SQLite cannot encrypt. Nothing was written.
  cipherUnavailable,

  /// The folder could not be created or protected. Nothing was written.
  storageUnavailable,

  /// The key does not open the file, or the file is not a database.
  keyRejected,

  /// The file was written by a newer app version, or a migration is missing.
  unsupportedSchema,

  /// The call named a period, a label or a long cycle that does not exist, an
  /// end before the start, or label values that do not fit the kind of the
  /// label.
  invalidInput,

  /// Any other error while reading or writing.
  operation,
}

/// The only error that leaves the data layer.
///
/// SQLite errors carry the statement and its parameters, which can be the key
/// or a note. This class keeps the numeric result code and drops the rest.
class DatabaseFailure implements Exception {
  const DatabaseFailure(this.kind, {this.resultCode});

  final DatabaseFailureKind kind;

  /// SQLite extended result code, see https://sqlite.org/rescode.html.
  final int? resultCode;

  @override
  String toString() => 'DatabaseFailure(${kind.name}, code: $resultCode)';
}
