import 'package:material_ui/material_ui.dart';
import 'package:regula/l10n/generated/app_localizations.dart';
import 'package:regula/ui/components/question_sheet.dart';

/// What bleeding on a day outside a period is.
enum BleedingMeaning { newPeriod, inBetween }

/// Null if the user leaves without an answer. Nothing may be written then.
Future<BleedingMeaning?> askBleedingMeaning(BuildContext context) {
  final l10n = AppLocalizations.of(context);
  return askQuestion(
    context,
    title: l10n.todayNewPeriodTitle,
    body: l10n.todayInBetweenDetail,
    answers: [
      (l10n.todayNewPeriodYes, BleedingMeaning.newPeriod),
      (l10n.todayNewPeriodNo, BleedingMeaning.inBetween),
    ],
  );
}
