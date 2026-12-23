import 'package:drift/drift.dart';
import 'package:drift/isolate.dart';
import 'package:regula/data/database_failure.dart';
import 'package:sqlite3/common.dart';

/// Turns every executor error into a [DatabaseFailure].
class FailureInterceptor extends QueryInterceptor {
  Future<T> _guard<T>(Future<T> Function() run) async {
    try {
      return await run();
    } on Object catch (error, stack) {
      Error.throwWithStackTrace(_clean(error), stack);
    }
  }

  static DatabaseFailure _clean(Object error) => switch (error) {
    DatabaseFailure() => error,
    DriftRemoteException(:final remoteCause) => _clean(remoteCause),
    SqliteException(:final extendedResultCode) => DatabaseFailure(
      DatabaseFailureKind.operation,
      resultCode: extendedResultCode,
    ),
    _ => const DatabaseFailure(DatabaseFailureKind.operation),
  };

  @override
  Future<bool> ensureOpen(QueryExecutor executor, QueryExecutorUser user) =>
      _guard(() => executor.ensureOpen(user));

  @override
  Future<void> commitTransaction(TransactionExecutor inner) =>
      _guard(inner.send);

  @override
  Future<void> rollbackTransaction(TransactionExecutor inner) =>
      _guard(inner.rollback);

  @override
  Future<void> runBatched(
    QueryExecutor executor,
    BatchedStatements statements,
  ) => _guard(() => executor.runBatched(statements));

  @override
  Future<void> runCustom(
    QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) => _guard(() => executor.runCustom(statement, args));

  @override
  Future<int> runInsert(
    QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) => _guard(() => executor.runInsert(statement, args));

  @override
  Future<int> runDelete(
    QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) => _guard(() => executor.runDelete(statement, args));

  @override
  Future<int> runUpdate(
    QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) => _guard(() => executor.runUpdate(statement, args));

  @override
  Future<List<Map<String, Object?>>> runSelect(
    QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) => _guard(() => executor.runSelect(statement, args));
}
