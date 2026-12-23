import 'package:regula/domain/day.dart';

/// Whether the app shows its backup card: 30 days after the last backup.
///
/// Without a backup the days count from the first record. Without a record
/// there is nothing to back up.
bool isBackupDue({
  required Day today,
  required Day? lastBackup,
  required Day? firstRecord,
}) {
  final since = lastBackup ?? firstRecord;
  return since != null && today.difference(since) >= 30;
}
