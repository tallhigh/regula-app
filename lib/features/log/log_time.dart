import 'package:material_ui/material_ui.dart';
import 'package:regula/l10n/generated/app_localizations.dart';
import 'package:regula/ui/components/question_sheet.dart';
import 'package:regula/ui/components/regula_button.dart';
import 'package:regula/ui/components/regula_icon.dart';
import 'package:regula/ui/components/regula_icon_button.dart';
import 'package:regula/ui/theme/regula_colors.dart';
import 'package:regula/ui/theme/regula_metrics.dart';
import 'package:regula/ui/theme/regula_text.dart';

/// [minuteOfDay] as the phone writes times, with 12 or 24 hours.
String clockText(BuildContext context, int minuteOfDay) =>
    MaterialLocalizations.of(context).formatTimeOfDay(
      TimeOfDay(hour: minuteOfDay ~/ 60, minute: minuteOfDay % 60),
      alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context),
    );

/// Null if the user leaves without an answer. The minute in it is null for
/// "not recorded".
///
/// Not the dialog of Material: its numbers are cut off or run into each other
/// with large text.
Future<({int? minute})?> pickMinuteOfDay(
  BuildContext context, {
  required int minute,
}) {
  final l10n = AppLocalizations.of(context);
  var chosen = minute;
  return showRegulaSheet<({int? minute})>(
    context,
    title: l10n.logMedicationTime,
    builder: (context) => StatefulBuilder(
      builder: (context, setState) {
        void put(int minute) => setState(() => chosen = minute % (24 * 60));
        final (hour, rest) = (chosen ~/ 60 * 60, chosen % 60);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          spacing: RegulaSpace.x12,
          children: [
            Semantics(
              liveRegion: true,
              child: Text(
                clockText(context, chosen),
                textAlign: TextAlign.center,
                style: RegulaText.value.copyWith(color: context.colors.ink),
              ),
            ),
            _Step(
              label: l10n.logTimeHour,
              onLess: () => put(chosen - 60),
              onMore: () => put(chosen + 60),
            ),
            // To the next multiple of 5. The hour stays.
            _Step(
              label: l10n.logTimeMinute,
              onLess: () => put(hour + (rest + 59) ~/ 5 * 5 % 60),
              onMore: () => put(hour + (rest ~/ 5 + 1) * 5 % 60),
            ),
            RegulaButton.primary(
              label: l10n.done,
              onPressed: () => closeSheet(context, (minute: chosen)),
            ),
            RegulaButton.secondary(
              label: l10n.logTimeNone,
              onPressed: () =>
                  closeSheet<({int? minute})>(context, (minute: null)),
            ),
            RegulaButton.lowText(
              label: l10n.cancel,
              onPressed: () => closeSheet<({int? minute})>(context),
            ),
          ],
        );
      },
    ),
  );
}

class _Step extends StatelessWidget {
  const _Step({
    required this.label,
    required this.onLess,
    required this.onMore,
  });

  final String label;
  final VoidCallback onLess;
  final VoidCallback onMore;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Row(
      spacing: RegulaSpace.x12,
      children: [
        Expanded(
          child: Text(
            label,
            style: RegulaText.body.copyWith(color: context.colors.ink),
          ),
        ),
        RegulaIconButton(
          glyph: RegulaGlyph.minus,
          semanticLabel: l10n.logTimeLess(label),
          onCard: true,
          onPressed: onLess,
        ),
        RegulaIconButton(
          glyph: RegulaGlyph.plus,
          semanticLabel: l10n.logTimeMore(label),
          onCard: true,
          onPressed: onMore,
        ),
      ],
    );
  }
}
