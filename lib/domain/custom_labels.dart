import 'package:regula/domain/records.dart';

// A label name is health data. No class here shows it in `toString`.

/// Longest name of a custom label in Unicode code points. One line of the
/// label screen holds about this much.
const maxLabelNameLength = 30;

enum LabelNameProblem { empty, tooLong }

/// Characters without a look of their own: control and format characters, which
/// include the zero width and the direction ones, half surrogates, the
/// grapheme joiner, and letters and symbols that are drawn empty.
///
/// White space and U+200D stay for [cleanLabelName] to handle.
final _invisible = RegExp(
  r'(?![\t\n\v\f\r\u200D])[\p{Cc}\p{Cf}\p{Cs}'
  r'\u034F\u115F\u1160\u17B4\u17B5\u2800\u3164\uFFA0]',
  unicode: true,
);

/// U+200D joins emoji and Indic letters. At the edge of a word it does nothing.
final _looseJoiner = RegExp(r'(?<!\S)\u200D+|\u200D+(?!\S)');
final _whiteSpace = RegExp(r'\s+');
final _visible = RegExp(r'[\p{L}\p{N}\p{P}\p{S}]', unicode: true);

/// The name as it is stored: without invisible characters, no space at the
/// ends, and every other run of white space, also a line break, is one space.
/// Empty if nothing visible is left.
String cleanLabelName(String name) {
  final clean = name
      .replaceAll(_invisible, '')
      .replaceAll(_looseJoiner, '')
      .replaceAll(_whiteSpace, ' ')
      .trim();
  return _visible.hasMatch(clean) ? clean : '';
}

/// Checks a name that went through [cleanLabelName].
LabelNameProblem? labelNameProblem(String name) {
  if (name.isEmpty) return LabelNameProblem.empty;
  if (name.runes.length > maxLabelNameLength) return LabelNameProblem.tooLong;
  return null;
}

/// Whether two clean names differ only in case or in the joiners and variation
/// selectors that [cleanLabelName] keeps.
///
/// They are the same if they match with or without the Turkish `I`, because
/// the language of a name is not known. `ılık` and `ilik` stay different.
bool isSameLabelName(String a, String b) {
  final (x, y) = (labelNameFolds(a), labelNameFolds(b));
  return x.$1 == y.$1 || x.$2 == y.$2;
}

/// What [isSameLabelName] compares: two names are the same if the first or the
/// second texts are equal. For looking up one name among many.
(String, String) labelNameFolds(String name) {
  final seen = name.replaceAll(_unseen, '');
  return (seen.toLowerCase(), _turkishLower(seen));
}

/// Whether [name] has [query] in it, compared as in [isSameLabelName]. An empty
/// query is in every name.
///
/// With [turkishOnly], for an app in a language with both kinds of `I`, `I` is
/// only `ı` and `İ` is only `i`. Otherwise the language of the name is not
/// known, and both rules count.
bool labelNameContains(String name, String query, {required bool turkishOnly}) {
  final x = name.replaceAll(_unseen, '');
  final y = cleanLabelName(query).replaceAll(_unseen, '');
  return _turkishLower(x).contains(_turkishLower(y)) ||
      !turkishOnly && x.toLowerCase().contains(y.toLowerCase());
}

final _unseen = RegExp(r'[\u200D\uFE0E\uFE0F]');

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

/// The label is recorded on more days than the user agreed to lose. Nothing was
/// written.
class LabelHasRecords extends LabelDeletion {
  const LabelHasRecords();
}
