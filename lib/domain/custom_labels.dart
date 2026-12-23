import 'package:regula/domain/records.dart';

// A label name is health data. No class here shows it in `toString`.

/// Longest name of a custom label in Unicode code points. One line of the
/// label screen holds about this much.
const maxLabelNameLength = 30;

enum LabelNameProblem { empty, tooLong }

/// The name as it is stored: no space at the ends, and every other run of
/// white space, also a line break, is one space.
String cleanLabelName(String name) =>
    name.trim().replaceAll(RegExp(r'\s+'), ' ');

/// Checks a name that went through [cleanLabelName].
LabelNameProblem? labelNameProblem(String name) {
  if (name.isEmpty) return LabelNameProblem.empty;
  if (name.runes.length > maxLabelNameLength) return LabelNameProblem.tooLong;
  return null;
}

/// Whether two clean names differ only in case.
///
/// They are the same if they match with or without the Turkish `I`, because
/// the language of a name is not known. `ılık` and `ilik` stay different.
bool isSameLabelName(String a, String b) =>
    a.toLowerCase() == b.toLowerCase() || _turkishLower(a) == _turkishLower(b);

String _turkishLower(String name) =>
    name.replaceAll('İ', 'i').replaceAll('I', 'ı').toLowerCase();

/// Result of adding or renaming a custom label.
sealed class CustomLabelResult {
  const CustomLabelResult();
}

class CustomLabelSaved extends CustomLabelResult {
  const CustomLabelSaved(this.label);

  final Label label;
}

/// The plan has no room for one more. Nothing was written.
class CustomLabelLimitReached extends CustomLabelResult {
  const CustomLabelLimitReached();
}

/// Nothing was written.
class CustomLabelNameInvalid extends CustomLabelResult {
  const CustomLabelNameInvalid(this.problem);

  final LabelNameProblem problem;
}

/// Another label has this name. Nothing was written.
class CustomLabelNameTaken extends CustomLabelResult {
  const CustomLabelNameTaken();
}

/// Result of deleting a custom label.
sealed class LabelDeletion {
  const LabelDeletion();
}

class LabelDeleted extends LabelDeletion {
  const LabelDeleted();
}

/// The label is recorded on at least one day, so it can only be closed.
/// Nothing was written.
class LabelHasRecords extends LabelDeletion {
  const LabelHasRecords();
}
