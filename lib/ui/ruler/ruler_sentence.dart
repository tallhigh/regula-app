import 'package:regula/domain/ruler/ruler_data.dart';
import 'package:regula/l10n/generated/app_localizations.dart';

/// The screen reader sentence for a ruler, in the app language.
///
/// [startDate] is the formatted first day of a finished cycle. Rows of a stack
/// need it to be told apart.
String rulerSentence(
  AppLocalizations l10n,
  CycleRulerSummary summary, {
  String? startDate,
}) {
  final bleedingDays = summary.bleedingDays;
  if (summary.today case final today?) {
    assert(startDate == null, 'a running cycle has no length yet');
    return switch (summary.expectedRange) {
      null => l10n.rulerRunning(today, bleedingDays),
      final range => l10n.rulerRunningExpected(
        today,
        bleedingDays,
        range.startDay,
        range.endDay,
      ),
    };
  }
  final length = l10n.dayCount(summary.dayCount);
  return startDate == null
      ? l10n.rulerFinished(length, bleedingDays)
      : l10n.rulerFinishedFrom(startDate, length, bleedingDays);
}
