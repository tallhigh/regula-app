import 'package:flutter/widgets.dart';
import 'package:regula/ui/theme/regula_colors.dart';

/// How many steps of a row are done, as in `Onboarding-2`.
class StepProgress extends StatelessWidget {
  const StepProgress({
    required this.total,
    required this.done,
    required this.semanticLabel,
    super.key,
  }) : assert(done >= 0 && done <= total);

  final int total;

  /// Drawn in ink, the current one included.
  final int done;

  final String semanticLabel;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Semantics(
      container: true,
      label: semanticLabel,
      child: Row(
        spacing: 6,
        children: [
          for (var i = 0; i < total; i++)
            Expanded(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: i < done ? colors.ink : colors.line,
                  borderRadius: BorderRadius.circular(2),
                ),
                child: const SizedBox(height: 4),
              ),
            ),
        ],
      ),
    );
  }
}
