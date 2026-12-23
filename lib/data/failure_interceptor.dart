import 'package:drift/drift.dart';
import 'package:drift/isolate.dart';
import 'package:regula/data/database_failure.dart';
import 'package:sqlite3/common.dart';

/// Runs [run] and turns every error into a [DatabaseFailure].
Future<T> guardFailures<T>(Future<T> Function() run) async {
  try {
    return await run();
  } on Object catch (error, stack) {
    Error.throwWithStackTrace(_clean(error), stack);
  }
}

DatabaseFailure _clean(Object error) => switch (error) {
  DatabaseFailure() => error,
  DriftRemoteException(:final remoteCause) => _clean(remoteCause),
  SqliteException(:final extendedResultCode) => DatabaseFailure(
    DatabaseFailureKind.operation,
    resultCode: extendedResultCode,
  ),
  _ => const DatabaseFailure(DatabaseFailureKind.operation),
};

/// Turns every executor error into a [DatabaseFailure].
class FailureInterceptor extends QueryInterceptor {
  @override
  Future<bool> ensureOpen(QueryExecutor executor, QueryExecutorUser user) =>
      guardFailures(() => executor.ensureOpen(user));

  @override
  Future<void> commitTransaction(TransactionExecutor inner) =>
      guardFailures(inner.send);

  @override
  Future<void> rollbackTransaction(TransactionExecutor inner) =>
      guardFailures(inner.rollback);

  @override
  Future<void> runBatched(
    QueryExecutor executor,
    BatchedStatements statements,
  ) => guardFailures(() => executor.runBatched(statements));

  @override
  Future<void> runCustom(
    QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) => guardFailures(() => executor.runCustom(statement, args));

  @override
  Future<int> runInsert(
    QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) => guardFailures(() => executor.runInsert(statement, args));

  @override
  Future<int> runDelete(
    QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) => guardFailures(() => executor.runDelete(statement, args));

  @override
  Future<int> runUpdate(
    QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) => guardFailures(() => executor.runUpdate(statement, args));

  @override
  Future<List<Map<String, Object?>>> runSelect(
    QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) => guardFailures(() => executor.runSelect(statement, args));
}
