import 'package:regula/data/regula_database.dart';
import 'package:regula/domain/period_rules.dart';
import 'package:regula/domain/records.dart';

/// Records bleeding that is no period, after the user said so. [log] is the
/// stored record of the day, everything else in it stays.
Future<PeriodResult> saveBleedingInBetween(
  RegulaDatabase diary,
  DayLog log,
  Bleeding level, {
  required bool confirmed,
}) => diary.saveDayLog(
  log.copyWith(bleeding: () => level, notPeriod: true),
  confirmed: confirmed,
);
