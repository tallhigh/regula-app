import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:regula/data/regula_database.dart';
import 'package:regula/domain/day.dart';
import 'package:regula/domain/records.dart';

// What the Patterns screen needs to know about a pattern, and the one place
// where the engine gets connected. See `docs/patterns-screen.md`.
//
// These classes hold health data and have no `toString` on purpose, see
// `records.dart`.

/// One of the two things that tend to change together.
sealed class PatternSubject {}

enum PatternTopic implements PatternSubject { sleep, cycleDay, pain, mood }

class PatternLabelSubject implements PatternSubject {
  const PatternLabelSubject(this.label);

  final Label label;
}

class PatternMedicationSubject implements PatternSubject {
  const PatternMedicationSubject(this.name);

  /// As the user wrote it.
  final String name;
}

/// A tendency that was really found in the records. Never an example.
class FoundPattern {
  const FoundPattern({
    required this.number,
    required this.first,
    required this.second,
    required this.days,
  });

  /// For `AppRoute.patternOf`. It says nothing about the pattern.
  final int number;

  final PatternSubject first;
  final PatternSubject second;

  /// Days of records it is based on.
  final int days;
}

/// Looks for patterns in the diary, the clearest first.
typedef FindPatterns = Future<List<FoundPattern>> Function(
  RegulaDatabase diary,
  Day today,
);

/// Finds nothing until the engine is connected, so the app never shows a made
/// up pattern.
final findPatternsProvider = Provider<FindPatterns>(
  (ref) =>
      (diary, today) async => const [],
);
