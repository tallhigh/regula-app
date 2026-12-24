/// SQL that keeps `day_edits`: when the record of a day last changed.
///
/// The time moves only if the content of the day is another one afterwards. A
/// change often deletes rows and writes them again, sometimes over several
/// steps, so single statements cannot tell. Triggers note which days a
/// transaction touches, and [settleDayEdits] compares them at its end.
///
/// The notes are in a temporary table. It is in memory only, and no other
/// connection sees it: the file never tells that something was deleted.
library;

import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:regula/data/database_failure.dart';

/// Refuses to write to a day outside a transaction.
///
/// Only the end of a transaction sets the time of the day. If the app was
/// closed before the next one, the change would have none, and a merge could
/// put an older record in its place. So a method that forgets the transaction
/// fails the first time it runs, and nothing is written.
class DayWriteGuard extends QueryInterceptor {
  /// A space or a comment.
  static const _gap = r'(?:\s|--[^\n]*(?:\n|$)|/\*.*?\*/)';

  /// A statement that writes and names one of the tables as its target. `WITH`
  /// can also begin a query, which has no target. Deleting an entry deletes its
  /// marks.
  static final _writesDay = RegExp(
    '^$_gap*(?=(?:INSERT|UPDATE|DELETE|REPLACE|WITH)\\b)(?:.*\\b)?'
    '(?:INTO|UPDATE(?:$_gap+OR$_gap+\\w+)?|DELETE$_gap+FROM)$_gap*'
    '(?:["`\\[]?main["`\\]]?$_gap*\\.$_gap*)?["`\\[]?'
    r'(?:day_logs|day_labels|medication_logs|period_days|period_entries)\b',
    caseSensitive: false,
    dotAll: true,
  );

  @visibleForTesting
  static bool writesDay(String statement) => _writesDay.hasMatch(statement);

  static void _check(QueryExecutor executor, String statement) {
    if (executor is! TransactionExecutor && writesDay(statement)) {
      throw const DatabaseFailure(DatabaseFailureKind.operation);
    }
  }

  @override
  Future<int> runInsert(
    QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) async {
    _check(executor, statement);
    return executor.runInsert(statement, args);
  }

  @override
  Future<int> runUpdate(
    QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) async {
    _check(executor, statement);
    return executor.runUpdate(statement, args);
  }

  @override
  Future<int> runDelete(
    QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) async {
    _check(executor, statement);
    return executor.runDelete(statement, args);
  }

  @override
  Future<void> runCustom(
    QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) async {
    _check(executor, statement);
    return executor.runCustom(statement, args);
  }

  /// `RETURNING` makes a write a query.
  @override
  Future<List<Map<String, Object?>>> runSelect(
    QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) async {
    _check(executor, statement);
    return executor.runSelect(statement, args);
  }

  @override
  Future<void> runBatched(
    QueryExecutor executor,
    BatchedStatements statements,
  ) async {
    for (final statement in statements.statements) {
      _check(executor, statement);
    }
    return executor.runBatched(statements);
  }
}

/// The columns of `noted_days`:
///
/// - `first`, `first_at`: content and time when a backup last read the diary,
///   or when it was opened. A day that goes back to this content also gets the
///   time back, for example after "undo". Nobody has seen the state between.
/// - `last`: content at the end of the last transaction.
/// - `touched`: whether the running transaction wrote to the day.
final setUpDayEdits = [
  'CREATE TEMP TABLE IF NOT EXISTS noted_days ("day" TEXT PRIMARY KEY, '
      'first TEXT NOT NULL, first_at INTEGER, last TEXT NOT NULL, '
      'touched INTEGER NOT NULL)',
  // Only filled while [settleDayEdits] runs.
  'CREATE TEMP TABLE IF NOT EXISTS settled_days ("day" TEXT PRIMARY KEY, '
      'content TEXT NOT NULL)',
  for (final table in [
    'day_logs',
    'day_labels',
    'medication_logs',
    'period_days',
  ])
    for (final (event, rows) in [
      ('INSERT', ['NEW']),
      ('UPDATE', ['OLD', 'NEW']),
      ('DELETE', ['OLD']),
    ])
      'CREATE TEMP TRIGGER IF NOT EXISTS ${table}_${event.toLowerCase()}_noted '
          'BEFORE $event ON main.$table BEGIN '
          '${[for (final row in rows) _note('$row."day"')].join()} END',
];

String _note(String day) =>
    'INSERT INTO noted_days SELECT $day, content, '
    '(SELECT edited_at FROM day_edits WHERE "day" = $day), content, 1 '
    'FROM (SELECT ${_content(day)} AS content) '
    'WHERE NOT EXISTS (SELECT 1 FROM noted_days WHERE "day" = $day); '
    'UPDATE noted_days SET touched = 1 WHERE "day" = $day;';

const _empty = "'///'";

/// Everything recorded on a day as one text, [_empty] without a record. `hex`
/// also keeps what comes after a zero character.
String _content(String day) =>
    "ifnull((SELECT quote(bleeding) || ',' || not_period || ',' || "
    "quote(pain) || ',' || quote(mood) || ',' || quote(sleep_minutes) || ',' "
    "|| quote(no_symptoms) || ',' || "
    // `hex(NULL)` is an empty text, the same as that of an empty note.
    "CASE WHEN note IS NULL THEN '-' ELSE hex(note) END "
    'FROM day_logs WHERE "day" = $day), \'\') || \'/\' || '
    "ifnull((SELECT group_concat(label_id || ',' || quote(severity) || ',' || "
    "quote(duration_minutes), ';') FROM (SELECT * FROM day_labels "
    'WHERE "day" = $day ORDER BY label_id)), \'\') || \'/\' || '
    "ifnull((SELECT group_concat(medication_id || ',' || "
    "quote(minute_of_day), ';') FROM (SELECT * FROM medication_logs "
    'WHERE "day" = $day ORDER BY medication_id, minute_of_day)), \'\') '
    "|| '/' || CASE WHEN EXISTS (SELECT 1 FROM period_days "
    'WHERE "day" = $day) THEN \'x\' ELSE \'\' END';

/// Finds a touched day, if there is one.
const anyTouchedDay = 'SELECT 1 FROM noted_days WHERE touched LIMIT 1';

/// Brings `day_edits` in line with the touched days.
///
/// With [stamp] a changed day gets a new time, which is always after its old
/// one, even if the clock of the phone was set back. Without it a day keeps its
/// time, for changes that are not about the day.
List<String> settleDayEdits({required bool stamp}) => [
  'INSERT INTO settled_days SELECT "day", ${_content('noted_days."day"')} '
      'FROM noted_days WHERE touched',
  if (stamp)
    'INSERT INTO day_edits ("day", edited_at) '
        'SELECT n."day", CASE WHEN s.content = n.first '
        'AND n.first_at IS NOT NULL THEN n.first_at '
        'ELSE min($maxEditTime, max(unixepoch(), ifnull(1 + (SELECT edited_at '
        'FROM day_edits WHERE "day" = n."day"), 0))) END '
        'FROM noted_days n JOIN settled_days s ON s."day" = n."day" '
        'WHERE s.content <> n.last '
        'ON CONFLICT ("day") DO UPDATE SET edited_at = excluded.edited_at',
  'DELETE FROM day_edits WHERE "day" IN '
      '(SELECT "day" FROM settled_days WHERE content = $_empty)',
  'UPDATE noted_days SET touched = 0, last = s.content'
      '${stamp ? '' : ', first = CASE WHEN first = last THEN s.content ELSE first END'} '
      'FROM settled_days s WHERE s."day" = noted_days."day"',
  'DELETE FROM settled_days',
];

/// After a backup has read the diary or a restore has written it.
const forgetNotedDays = 'DELETE FROM noted_days';

/// The last second of the year 9999.
const maxEditTime = 253402300799;
