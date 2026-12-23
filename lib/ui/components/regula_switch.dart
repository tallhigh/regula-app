import 'package:material_ui/material_ui.dart';
import 'package:regula/ui/theme/regula_colors.dart';
import 'package:regula/ui/theme/regula_metrics.dart';

class RegulaSwitch extends StatelessWidget {
  const RegulaSwitch({
    required this.semanticLabel,
    required this.value,
    required this.onChanged,
    super.key,
  });

  /// Null only inside a row that already reads its title with the switch.
  final String? semanticLabel;

  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return MergeSemantics(
      child: Semantics(
        label: semanticLabel,
        child: SizedBox(
          width: 52,
          height: RegulaSpace.touchTarget,
          child: Switch(
            value: value,
            onChanged: onChanged,
            padding: EdgeInsets.zero,
            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
            // An empty icon keeps the thumb the same size when off.
            thumbIcon: const WidgetStatePropertyAll(Icon(null)),
            thumbColor: WidgetStatePropertyAll(colors.card),
            trackColor: WidgetStateProperty.resolveWith(
              (states) => states.contains(WidgetState.selected)
                  ? colors.btn
                  : colors.tick,
            ),
            trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
          ),
        ),
      ),
    );
  }
}
