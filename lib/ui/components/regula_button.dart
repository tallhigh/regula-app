import 'package:material_ui/material_ui.dart';
import 'package:regula/ui/theme/regula_colors.dart';
import 'package:regula/ui/theme/regula_metrics.dart';
import 'package:regula/ui/theme/regula_text.dart';

enum _Kind { primary, secondary, text, delete, deleteText, link }

/// The text buttons of the design. As wide as its label unless the parent
/// stretches it. A null [onPressed] disables it.
class RegulaButton extends StatelessWidget {
  const RegulaButton.primary({
    required this.label,
    required this.onPressed,
    super.key,
  }) : _kind = _Kind.primary;

  const RegulaButton.secondary({
    required this.label,
    required this.onPressed,
    super.key,
  }) : _kind = _Kind.secondary;

  const RegulaButton.text({
    required this.label,
    required this.onPressed,
    super.key,
  }) : _kind = _Kind.text;

  /// Only for actions that delete data.
  const RegulaButton.delete({
    required this.label,
    required this.onPressed,
    super.key,
  }) : _kind = _Kind.delete;

  /// Red text without a fill. Only for actions that delete data.
  const RegulaButton.deleteText({
    required this.label,
    required this.onPressed,
    super.key,
  }) : _kind = _Kind.deleteText;

  /// Underlined text at the end of a row, for example beside a card heading.
  const RegulaButton.link({
    required this.label,
    required this.onPressed,
    super.key,
  }) : _kind = _Kind.link;

  final String label;
  final VoidCallback? onPressed;
  final _Kind _kind;

  static const double height = 54;
  static const double _border = 1.5;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final (background, foreground) = switch (_kind) {
      _Kind.primary => (colors.btn, colors.onBtn),
      _Kind.delete => (colors.blood, colors.onBlood),
      _Kind.deleteText => (null, colors.blood),
      _Kind.secondary || _Kind.text || _Kind.link => (null, colors.ink),
    };
    final outlined = _kind == _Kind.secondary;
    final link = _kind == _Kind.link;
    // No taller than a touch target in the design.
    final compact = link || _kind == _Kind.deleteText;
    return TextButton(
      onPressed: onPressed,
      style: TextButton.styleFrom(
        backgroundColor: background,
        foregroundColor: foreground,
        disabledBackgroundColor: background == null ? null : colors.line,
        disabledForegroundColor: colors.sub,
        textStyle: link
            ? RegulaText.bodySmall.copyWith(
                fontWeight: FontWeight.w600,
                decoration: TextDecoration.underline,
              )
            : RegulaText.button,
        minimumSize: compact
            ? Size.square(RegulaSpace.touchTarget)
            : const Size(0, height),
        // Keeps a word narrower than the touch target at the edge.
        alignment: link ? AlignmentDirectional.centerEnd : null,
        padding: EdgeInsets.symmetric(
          // The border takes room in the design.
          horizontal: link ? 0 : RegulaSpace.x20 + (outlined ? _border : 0),
          vertical: compact ? RegulaSpace.x8 : RegulaSpace.x12,
        ),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        visualDensity: VisualDensity.standard,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(RegulaRadius.button),
        ),
        side: outlined ? BorderSide(color: colors.line, width: _border) : null,
      ),
      child: Text(label, textAlign: TextAlign.center),
    );
  }
}
