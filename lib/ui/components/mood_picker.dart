import 'package:flutter/widgets.dart';
import 'package:regula/l10n/generated/app_localizations.dart';
import 'package:regula/ui/components/option_grid.dart';
import 'package:regula/ui/theme/regula_colors.dart';
import 'package:regula/ui/theme/regula_metrics.dart';
import 'package:regula/ui/theme/regula_text.dart';

/// Mood of a day, 1 very bad to 5 very good.
///
/// Null means nothing is recorded. Tapping the selected option goes back to
/// null.
class MoodPicker extends StatelessWidget {
  const MoodPicker({required this.value, required this.onChanged, super.key})
    : assert(value == null || (value >= 1 && value <= 5));

  final int? value;
  final ValueChanged<int?> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.colors;
    final labels = [
      l10n.moodVeryBad,
      l10n.moodBad,
      l10n.moodMedium,
      l10n.moodGood,
      l10n.moodVeryGood,
    ];
    final bold = RegulaText.label.copyWith(
      fontWeight: FontWeight.w600,
      color: colors.ink,
    );
    return OptionGrid(
      semanticLabel: l10n.moodLabel,
      labels: labels,
      labelStyle: bold,
      gap: 5,
      cellBuilder: (i) {
        final selected = value == i + 1;
        return OptionCell(
          selected: selected,
          onTap: () => onChanged(selected ? null : i + 1),
          radius: RegulaRadius.option,
          minHeight: 48,
          border: selected
              ? BorderSide(color: colors.ink, width: 2)
              : BorderSide(color: colors.line, width: 1.5),
          child: Text(
            labels[i],
            textAlign: TextAlign.center,
            style: (selected ? bold : RegulaText.label).copyWith(
              color: colors.ink,
            ),
          ),
        );
      },
    );
  }
}
