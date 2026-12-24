import 'package:flutter/widgets.dart';
import 'package:regula/ui/components/option_grid.dart';
import 'package:regula/ui/theme/regula_colors.dart';
import 'package:regula/ui/theme/regula_metrics.dart';
import 'package:regula/ui/theme/regula_text.dart';

/// Two or more choices side by side. One is always selected.
class SegmentedControl<T extends Object> extends StatelessWidget {
  const SegmentedControl({
    required this.semanticLabel,
    required this.segments,
    required this.value,
    required this.onChanged,
    super.key,
  });

  /// Names the group for the screen reader.
  final String semanticLabel;

  /// The text of each choice, in order.
  final Map<T, String> segments;

  final T value;

  /// Null disables the control.
  final ValueChanged<T>? onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final onChanged = this.onChanged;
    final entries = segments.entries.toList();
    final style = RegulaText.body.copyWith(
      fontWeight: FontWeight.w600,
      color: colors.ink,
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(RegulaRadius.button),
      ),
      child: Padding(
        padding: const EdgeInsets.all(RegulaSpace.x4),
        child: OptionGrid(
          semanticLabel: semanticLabel,
          labels: [for (final entry in entries) entry.value],
          labelStyle: style,
          gap: RegulaSpace.x4,
          cellBuilder: (i) {
            final MapEntry(:key, value: label) = entries[i];
            final selected = key == value;
            return OptionCell(
              selected: selected,
              clearable: false,
              onTap: onChanged == null
                  ? null
                  : () {
                      if (!selected) onChanged(key);
                    },
              radius: RegulaRadius.cell,
              color: !selected
                  ? colors.card
                  : onChanged == null
                  ? colors.line
                  : colors.btn,
              child: Text(
                label,
                textAlign: TextAlign.center,
                style: style.copyWith(
                  color: onChanged == null
                      ? colors.sub
                      : selected
                      ? colors.onBtn
                      : colors.ink,
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
