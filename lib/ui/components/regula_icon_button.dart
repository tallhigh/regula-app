import 'package:material_ui/material_ui.dart';
import 'package:regula/ui/components/regula_icon.dart';
import 'package:regula/ui/theme/regula_colors.dart';
import 'package:regula/ui/theme/regula_metrics.dart';

/// A square button with an icon. A null [onPressed] disables it.
class RegulaIconButton extends StatelessWidget {
  const RegulaIconButton({
    required this.glyph,
    required this.semanticLabel,
    required this.onPressed,
    this.onCard = false,
    super.key,
  });

  final RegulaGlyph glyph;
  final String semanticLabel;
  final VoidCallback? onPressed;

  /// Sits on a card, so it takes the screen color to stand out.
  final bool onCard;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Semantics(
      container: true,
      button: true,
      enabled: onPressed != null,
      label: semanticLabel,
      child: Material(
        color: onCard ? colors.bg : colors.card,
        borderRadius: BorderRadius.circular(RegulaRadius.option),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onPressed,
          child: SizedBox.square(
            dimension: RegulaSpace.touchTarget,
            child: Center(
              child: RegulaIcon(
                glyph,
                semanticLabel: null,
                color: onPressed == null ? colors.tick : colors.ink,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
