import 'package:material_ui/material_ui.dart';
import 'package:regula/ui/theme/regula_colors.dart';
import 'package:regula/ui/theme/regula_metrics.dart';
import 'package:regula/ui/theme/regula_text.dart';

/// A card with a heading, an optional action beside it and the content below.
///
/// Without a [title] when the content names itself, like the note in `Log`.
class RegulaSectionCard extends StatelessWidget {
  const RegulaSectionCard({
    required this.child,
    this.title,
    this.action,
    super.key,
  }) : assert(title != null || action == null);

  final String? title;

  /// Usually a `RegulaButton.link`. Moves below the title when both do not
  /// fit.
  final Widget? action;

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Material(
      color: colors.card,
      borderRadius: BorderRadius.circular(RegulaRadius.card),
      child: Padding(
        padding: const EdgeInsets.all(RegulaSpace.card),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          spacing: RegulaSpace.x12,
          children: [
            if (title case final title?)
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: RegulaSpace.x12,
                children: [
                  Semantics(
                    header: true,
                    child: Text(
                      title,
                      style: RegulaText.button.copyWith(color: colors.ink),
                    ),
                  ),
                  ?action,
                ],
              ),
            child,
          ],
        ),
      ),
    );
  }
}
