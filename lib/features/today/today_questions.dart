import 'package:material_ui/material_ui.dart';
import 'package:regula/domain/period_rules.dart';
import 'package:regula/l10n/generated/app_localizations.dart';
import 'package:regula/ui/components/regula_button.dart';
import 'package:regula/ui/theme/regula_colors.dart';
import 'package:regula/ui/theme/regula_metrics.dart';
import 'package:regula/ui/theme/regula_text.dart';

/// What bleeding on a day outside a period is.
enum BleedingMeaning { newPeriod, inBetween }

/// Null if the user leaves without an answer. Nothing may be written then.
Future<BleedingMeaning?> askBleedingMeaning(BuildContext context) {
  final l10n = AppLocalizations.of(context);
  return _ask(
    context,
    title: l10n.todayNewPeriodTitle,
    body: l10n.todayNewPeriodNoDetail,
    answers: [
      (l10n.todayNewPeriodYes, BleedingMeaning.newPeriod),
      (l10n.todayNewPeriodNo, BleedingMeaning.inBetween),
    ],
  );
}

/// Whether to go on although [needed] says that details of a period are lost.
Future<bool> askPeriodChange(
  BuildContext context,
  ConfirmationNeeded needed,
) async {
  final l10n = AppLocalizations.of(context);
  final agreed = await _ask(
    context,
    title: l10n.todayPeriodChangeTitle,
    body: [
      if (needed.removed.isNotEmpty) l10n.todayPeriodRemoved,
      if (needed.merged.isNotEmpty) l10n.todayPeriodMerged,
    ].join('\n'),
    answers: [(l10n.todayPeriodChange, true)],
  );
  return agreed ?? false;
}

/// Lies above the tab bar, and goes with everything else when the app locks.
Future<T?> _ask<T>(
  BuildContext context, {
  required String title,
  required String body,
  required List<(String, T)> answers,
}) => showModalBottomSheet<T>(
  context: context,
  useRootNavigator: true,
  isScrollControlled: true,
  useSafeArea: true,
  backgroundColor: context.colors.card,
  shape: const RoundedRectangleBorder(
    borderRadius: BorderRadius.vertical(
      top: Radius.circular(RegulaRadius.card),
    ),
  ),
  builder: (context) {
    final colors = context.colors;
    // A second tap while the sheet closes would close the screen below.
    void answer(T? value) {
      if (ModalRoute.of(context)?.isCurrent ?? false) {
        Navigator.of(context).pop(value);
      }
    }

    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          RegulaSpace.screen,
          RegulaSpace.x24,
          RegulaSpace.screen,
          RegulaSpace.x12,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          spacing: RegulaSpace.x8,
          children: [
            Semantics(
              header: true,
              child: Text(
                title,
                style: RegulaText.sectionLarge.copyWith(color: colors.ink),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(bottom: RegulaSpace.x8),
              child: Text(
                body,
                style: RegulaText.bodySmall.copyWith(color: colors.sub),
              ),
            ),
            for (final (label, value) in answers)
              RegulaButton.secondary(
                label: label,
                onPressed: () => answer(value),
              ),
            RegulaButton.lowText(
              label: AppLocalizations.of(context).cancel,
              onPressed: () => answer(null),
            ),
          ],
        ),
      ),
    );
  },
);
