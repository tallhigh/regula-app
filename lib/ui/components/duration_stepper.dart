import 'package:flutter/widgets.dart';
import 'package:regula/l10n/generated/app_localizations.dart';
import 'package:regula/ui/components/option_grid.dart';
import 'package:regula/ui/components/regula_icon.dart';
import 'package:regula/ui/components/regula_icon_button.dart';
import 'package:regula/ui/theme/regula_colors.dart';
import 'package:regula/ui/theme/regula_metrics.dart';
import 'package:regula/ui/theme/regula_text.dart';

/// A duration within one day, in steps of 15 minutes.
///
/// Null means nothing is recorded, which differs from zero. Minus on zero goes
/// back to null and plus on null gives [first].
class DurationStepper extends StatelessWidget {
  const DurationStepper({
    required this.semanticLabel,
    required this.minutes,
    required this.onChanged,
    this.first = 0,
    super.key,
  }) : assert(minutes == null || (minutes >= 0 && minutes <= _max)),
       assert(first >= 0 && first <= _max);

  static const _step = 15;
  static const _max = 24 * 60;

  /// What is measured, for example sleep.
  final String semanticLabel;

  final int? minutes;
  final ValueChanged<int?> onChanged;

  /// The value of the first tap on plus. Only a place to start counting from,
  /// nothing is recorded before that tap.
  final int first;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.colors;
    final minutes = this.minutes;

    // A value between two steps moves to the nearest step on that side.
    final int? less = minutes == null || minutes == 0
        ? null
        : (minutes - 1) ~/ _step * _step;
    final more = minutes == null ? first : (minutes ~/ _step + 1) * _step;
    final decrease = minutes == null ? null : () => onChanged(less);
    final increase = more > _max ? null : () => onChanged(more);

    String spoken(int? minutes) => minutes == null
        ? l10n.durationNotRecorded
        : l10n.durationSpoken(minutes ~/ 60, minutes % 60);

    final text = minutes == null
        ? l10n.durationNotRecorded
        : l10n.durationShort(minutes ~/ 60, minutes % 60);
    final style = RegulaText.value.copyWith(
      color: minutes == null ? colors.sub : colors.ink,
    );

    final value = Semantics(
      container: true,
      label: semanticLabel,
      value: spoken(minutes),
      decreasedValue: decrease == null ? null : spoken(less),
      increasedValue: increase == null ? null : spoken(more),
      onDecrease: decrease,
      onIncrease: increase,
      child: ExcludeSemantics(
        child: Text(text, textAlign: TextAlign.center, style: style),
      ),
    );
    final minus = RegulaIconButton(
      glyph: RegulaGlyph.minus,
      semanticLabel: l10n.durationDecrease,
      onPressed: decrease,
      onCard: true,
    );
    final plus = RegulaIconButton(
      glyph: RegulaGlyph.plus,
      semanticLabel: l10n.durationIncrease,
      onPressed: increase,
      onCard: true,
    );

    final wordWidth = longestWordWidth(context, text, style);
    return LayoutBuilder(
      builder: (context, constraints) {
        final room =
            constraints.maxWidth -
            2 * (RegulaSpace.touchTarget + RegulaSpace.x12);
        if (wordWidth <= room) {
          return Row(
            spacing: RegulaSpace.x12,
            children: [
              minus,
              Expanded(child: value),
              plus,
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          spacing: RegulaSpace.x12,
          children: [
            value,
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [minus, plus],
            ),
          ],
        );
      },
    );
  }
}
