import 'package:material_ui/material_ui.dart';
import 'package:regula/l10n/generated/app_localizations.dart';
import 'package:regula/ui/components/regula_button.dart';
import 'package:regula/ui/theme/regula_colors.dart';
import 'package:regula/ui/theme/regula_metrics.dart';
import 'package:regula/ui/theme/regula_text.dart';

/// Closes the sheet around [context] with [value]. A second tap while the sheet
/// closes would otherwise close the screen below it.
void closeSheet<T>(BuildContext context, [T? value]) {
  if (ModalRoute.of(context)?.isCurrent ?? false) {
    Navigator.of(context).pop(value);
  }
}

/// A sheet with a heading. It lies above the tab bar, and goes with everything
/// else when the app locks.
///
/// [builder] gives the part below the heading, which scrolls with it.
Future<T?> showRegulaSheet<T>(
  BuildContext context, {
  required String title,
  required WidgetBuilder builder,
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
  builder: (context) => SafeArea(
    top: false,
    child: SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        RegulaSpace.screen,
        RegulaSpace.x24,
        RegulaSpace.screen,
        // A text field in the sheet stays above the keyboard.
        RegulaSpace.x12 + MediaQuery.viewInsetsOf(context).bottom,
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
              style: RegulaText.sectionLarge.copyWith(
                color: context.colors.ink,
              ),
            ),
          ),
          builder(context),
        ],
      ),
    ),
  ),
);

/// A question with one button for each answer. Null if the user leaves without
/// one. [cancel] names the button for that. [delete] is the answer that deletes
/// data, in red below the others.
Future<T?> askQuestion<T>(
  BuildContext context, {
  required String title,
  required String body,
  required List<(String, T)> answers,
  (String, T)? delete,
  String? cancel,
}) => showRegulaSheet<T>(
  context,
  title: title,
  builder: (context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    spacing: RegulaSpace.x8,
    children: [
      Padding(
        padding: const EdgeInsets.only(bottom: RegulaSpace.x8),
        child: Text(
          body,
          style: RegulaText.bodySmall.copyWith(color: context.colors.sub),
        ),
      ),
      for (final (label, value) in answers)
        RegulaButton.secondary(
          label: label,
          onPressed: () => closeSheet(context, value),
        ),
      if (delete case (final label, final value)?)
        RegulaButton.delete(
          label: label,
          onPressed: () => closeSheet(context, value),
        ),
      RegulaButton.lowText(
        label: cancel ?? AppLocalizations.of(context).cancel,
        onPressed: () => closeSheet<T>(context),
      ),
    ],
  ),
);
