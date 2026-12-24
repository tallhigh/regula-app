import 'dart:isolate';

import 'package:regula/data/regula_database.dart';
import 'package:regula/domain/day.dart';
import 'package:regula/domain/patterns.dart';

/// Reads [diary] and looks for tendencies in it without blocking the screen.
///
/// The result belongs to this diary only. Nothing is stored. Errors of the
/// reading are `DatabaseFailure`s, as in every other method of the diary.
Future<PatternReport> computePatterns(RegulaDatabase diary, Day today) async =>
    findPatternsInIsolate(await diary.readPatternRecords(), today);

/// A function of its own, so that the closure holds nothing but its arguments.
/// An open database cannot be sent to an isolate.
Future<PatternReport> findPatternsInIsolate(
  PatternRecords records,
  Day today,
) => Isolate.run(() => findPatterns(records, today));
