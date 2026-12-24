import 'package:flutter/widgets.dart';
import 'package:regula/ui/theme/regula_colors.dart';

/// How many steps of a row are done, as in `Onboarding-2`.
class StepProgress extends StatelessWidget {
  const StepProgress({
    required this.total,
    required this.done,
    required this.semanticLabel,
    super.key,
  }) : assert(done >= 0 && done <= total),
       _symptoms = false;

  /// Days with a symptom record, as in `Patterns-Empty`. Blue stands for
  /// symptoms, so nothing else is counted with it.
  const StepProgress.symptoms({
    required this.total,
    required this.done,
    required this.semanticLabel,
    super.key,
  }) : assert(done >= 0 && done <= total),
       _symptoms = true;

  final int total;

  /// Drawn in ink, the current one included.
  final int done;

  final String semanticLabel;
  final bool _symptoms;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final (on, off) = _symptoms
        ? (colors.blue, colors.blueSoft)
        : (colors.ink, colors.line);
    return Semantics(
      container: true,
      label: semanticLabel,
      child: Row(
        spacing: _symptoms ? 4 : 6,
        children: [
          for (var i = 0; i < total; i++)
            Expanded(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: i < done ? on : off,
                  borderRadius: BorderRadius.circular(_symptoms ? 3 : 2),
                ),
                child: SizedBox(height: _symptoms ? 22 : 4),
              ),
            ),
        ],
      ),
    );
  }
}
