import 'package:material_ui/material_ui.dart';
import 'package:regula/ui/theme/regula_colors.dart';
import 'package:regula/ui/theme/regula_metrics.dart';
import 'package:regula/ui/theme/regula_text.dart';

enum _Kind {
  primary,
  secondary,
  text,
  lowText,
  delete,
  deleteText,
  link,
  smallLink,
}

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

  /// Like [RegulaButton.text], as low as a touch target. The second choice
  /// below a primary button, as in `Onboarding-1`.
  const RegulaButton.lowText({
    required this.label,
    required this.onPressed,
    super.key,
  }) : _kind = _Kind.lowText;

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

  /// Underlined text in a row of links, for example at the end of `Paywall`.
  const RegulaButton.smallLink({
    required this.label,
    required this.onPressed,
    super.key,
  }) : _kind = _Kind.smallLink;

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
      _Kind.secondary ||
      _Kind.text ||
      _Kind.lowText ||
      _Kind.link ||
      _Kind.smallLink => (null, colors.ink),
    };
    final outlined = _kind == _Kind.secondary;
    final link = _kind == _Kind.link;
    final smallLink = _kind == _Kind.smallLink;
    // No taller than a touch target in the design.
    final compact =
        link ||
        smallLink ||
        _kind == _Kind.deleteText ||
        _kind == _Kind.lowText;
    return TextButton(
      onPressed: onPressed,
      style: TextButton.styleFrom(
        backgroundColor: background,
        foregroundColor: foreground,
        disabledBackgroundColor: background == null ? null : colors.line,
        disabledForegroundColor: colors.sub,
        textStyle: switch (_kind) {
          _Kind.link => RegulaText.bodySmall.copyWith(
            fontWeight: FontWeight.w600,
            decoration: TextDecoration.underline,
          ),
          _Kind.smallLink => RegulaText.note.copyWith(
            fontWeight: FontWeight.w500,
            decoration: TextDecoration.underline,
          ),
          _ => RegulaText.button,
        },
        minimumSize: compact
            ? Size.square(RegulaSpace.touchTarget)
            : const Size(0, height),
        // Keeps a word narrower than the touch target at the edge.
        alignment: link ? AlignmentDirectional.centerEnd : null,
        padding: EdgeInsets.symmetric(
          // The border takes room in the design.
          horizontal: switch (_kind) {
            _Kind.link => 0,
            _Kind.smallLink => RegulaSpace.x8,
            _ => RegulaSpace.x20 + (outlined ? _border : 0),
          },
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
