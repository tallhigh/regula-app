import 'package:material_ui/material_ui.dart';
import 'package:regula/ui/theme/regula_colors.dart';
import 'package:regula/ui/theme/regula_metrics.dart';
import 'package:regula/ui/theme/regula_text.dart';

enum _Kind { primary, secondary, text, delete }

/// The four buttons of the design. As wide as its label unless the parent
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
      _Kind.secondary || _Kind.text => (null, colors.ink),
    };
    final outlined = _kind == _Kind.secondary;
    return TextButton(
      onPressed: onPressed,
      style: TextButton.styleFrom(
        backgroundColor: background,
        foregroundColor: foreground,
        disabledBackgroundColor: background == null ? null : colors.line,
        disabledForegroundColor: colors.sub,
        textStyle: RegulaText.button,
        minimumSize: const Size(0, height),
        padding: EdgeInsets.symmetric(
          // The border takes room in the design.
          horizontal: RegulaSpace.x20 + (outlined ? _border : 0),
          vertical: RegulaSpace.x12,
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
