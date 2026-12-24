import 'package:material_ui/material_ui.dart';
import 'package:regula/l10n/generated/app_localizations.dart';
import 'package:regula/ui/components/regula_icon.dart';
import 'package:regula/ui/components/regula_icon_button.dart';
import 'package:regula/ui/theme/regula_colors.dart';
import 'package:regula/ui/theme/regula_metrics.dart';
import 'package:regula/ui/theme/regula_text.dart';

/// A time of the day with buttons for hours and minutes.
///
/// Not the dialog of Material: its numbers are cut off or run into each other
/// with large text.
class ClockStepper extends StatelessWidget {
  const ClockStepper({
    required this.minuteOfDay,
    required this.onChanged,
    super.key,
  });

  final int minuteOfDay;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    void put(int minute) => onChanged(minute % (24 * 60));
    final (hour, rest) = (minuteOfDay ~/ 60 * 60, minuteOfDay % 60);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      spacing: RegulaSpace.x12,
      children: [
        Semantics(
          liveRegion: true,
          child: Text(
            MaterialLocalizations.of(context).formatTimeOfDay(
              TimeOfDay(hour: minuteOfDay ~/ 60, minute: rest),
              alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(
                context,
              ),
            ),
            textAlign: TextAlign.center,
            style: RegulaText.value.copyWith(color: context.colors.ink),
          ),
        ),
        _Step(
          label: l10n.logTimeHour,
          onLess: () => put(minuteOfDay - 60),
          onMore: () => put(minuteOfDay + 60),
        ),
        // To the next multiple of 5. The hour stays.
        _Step(
          label: l10n.logTimeMinute,
          onLess: () => put(hour + (rest + 59) ~/ 5 * 5 % 60),
          onMore: () => put(hour + (rest ~/ 5 + 1) * 5 % 60),
        ),
      ],
    );
  }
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
