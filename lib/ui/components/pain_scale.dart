import 'package:flutter/widgets.dart';
import 'package:regula/l10n/generated/app_localizations.dart';
import 'package:regula/ui/components/option_grid.dart';
import 'package:regula/ui/theme/regula_colors.dart';
import 'package:regula/ui/theme/regula_metrics.dart';
import 'package:regula/ui/theme/regula_text.dart';

/// Pain of a day, 0 to 5. Every level up to [value] is filled.
///
/// Null means nothing is recorded and leaves all levels empty. Tapping the
/// selected level goes back to null.
class PainScale extends StatelessWidget {
  const PainScale({required this.value, required this.onChanged, super.key})
    : assert(value == null || (value >= 0 && value <= _max));

  static const _max = 5;

  final int? value;
  final ValueChanged<int?> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.colors;
    final digits = RegulaText.body.copyWith(
      fontWeight: FontWeight.w600,
      color: colors.ink,
    );
    final ends = RegulaText.label.copyWith(
      fontWeight: FontWeight.w400,
      color: colors.sub,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      spacing: RegulaSpace.x12,
      children: [
        OptionGrid(
          semanticLabel: l10n.painLabel,
          labels: [for (var i = 0; i <= _max; i++) '$i'],
          labelStyle: digits,
          gap: 5,
          cellBuilder: (i) {
            final selected = value == i;
            final filled = i <= (value ?? -1);
            return OptionCell(
              selected: selected,
              onTap: () => onChanged(selected ? null : i),
              radius: RegulaRadius.cell,
              color: filled ? colors.blue : colors.blueSoft,
              semanticLabel: l10n.painLevel(i),
              child: Text(
                '$i',
                style: digits.copyWith(
                  color: filled ? colors.onBlue : colors.ink,
                ),
              ),
            );
          },
        ),
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          spacing: RegulaSpace.x12,
          children: [
            Text(l10n.painNone, style: ends),
            Text(l10n.painWorst, style: ends),
          ],
        ),
      ],
    );
  }
}
