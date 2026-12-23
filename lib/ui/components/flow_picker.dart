import 'package:flutter/widgets.dart';
import 'package:regula/l10n/generated/app_localizations.dart';
import 'package:regula/ui/components/flow_bar.dart';
import 'package:regula/ui/components/option_grid.dart';
import 'package:regula/ui/theme/regula_colors.dart';
import 'package:regula/ui/theme/regula_metrics.dart';
import 'package:regula/ui/theme/regula_text.dart';

/// Bleeding of a day: 0 none, 1 spotting, 2 light, 3 medium, 4 heavy.
///
/// Null means nothing is recorded. Tapping the selected option goes back to
/// null.
class FlowPicker extends StatelessWidget {
  const FlowPicker({required this.value, required this.onChanged, super.key})
    : assert(value == null || (value >= 0 && value <= 4));

  final int? value;
  final ValueChanged<int?> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.colors;
    final labels = flowLabels(l10n);
    final bold = RegulaText.label.copyWith(
      fontWeight: FontWeight.w600,
      color: colors.ink,
    );
    return OptionGrid(
      semanticLabel: l10n.flowLabel,
      labels: labels,
      labelStyle: bold,
      gap: 6,
      cellBuilder: (i) {
        final selected = value == i;
        return OptionCell(
          selected: selected,
          onTap: () => onChanged(selected ? null : i),
          radius: RegulaRadius.option,
          minHeight: 74,
          border: selected
              ? BorderSide(color: colors.ink, width: 2)
              : BorderSide(color: colors.line, width: 1.5),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            spacing: 6,
            children: [
              FlowBar(i),
              Text(
                labels[i],
                textAlign: TextAlign.center,
                style: (selected ? bold : RegulaText.label).copyWith(
                  color: colors.ink,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
