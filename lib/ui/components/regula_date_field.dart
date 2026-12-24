import 'package:material_ui/material_ui.dart';
import 'package:regula/ui/components/regula_icon.dart';
import 'package:regula/ui/theme/regula_colors.dart';
import 'package:regula/ui/theme/regula_metrics.dart';
import 'package:regula/ui/theme/regula_text.dart';

/// A date or a time with its name above. Opens a picker, which is up to
/// [onTap]. The screen reader reads both as one button.
class RegulaDateField extends StatelessWidget {
  const RegulaDateField({
    required this.label,
    required this.value,
    required this.onTap,
    this.glyph = RegulaGlyph.calendar,
    super.key,
  });

  final String label;

  /// The date, already formatted for the user.
  final String value;

  final VoidCallback onTap;

  /// A decoration, the label says what the field is.
  final RegulaGlyph glyph;

  static const double _border = 1.5;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return MergeSemantics(
      child: Semantics(
        button: true,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          spacing: 6,
          children: [
            Text(
              label,
              style: RegulaText.note.copyWith(
                fontWeight: FontWeight.w500,
                color: colors.sub,
              ),
            ),
            Material(
              color: colors.card,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(RegulaRadius.option),
                side: BorderSide(color: colors.line, width: _border),
              ),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: onTap,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 52),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      // The border takes room in the design.
                      horizontal: 14 + _border,
                      vertical: RegulaSpace.x8,
                    ),
                    child: Row(
                      spacing: RegulaSpace.x8,
                      children: [
                        Expanded(
                          child: Text(
                            value,
                            style: RegulaText.button.copyWith(
                              color: colors.ink,
                            ),
                          ),
                        ),
                        RegulaIcon(
                          glyph,
                          semanticLabel: null,
                          size: 20,
                          color: colors.sub,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
