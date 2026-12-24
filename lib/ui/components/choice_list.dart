import 'dart:ui' show SemanticsRole;

import 'package:material_ui/material_ui.dart';
import 'package:regula/ui/components/regula_icon.dart';
import 'package:regula/ui/theme/regula_colors.dart';
import 'package:regula/ui/theme/regula_metrics.dart';
import 'package:regula/ui/theme/regula_text.dart';

/// Rows on one card, one of them is chosen. For more or longer choices than a
/// `SegmentedControl` can hold.
///
/// The chosen row has a check mark and heavier text. The screen reader reads
/// the rows as radio buttons.
class RegulaChoiceList<T> extends StatelessWidget {
  const RegulaChoiceList({
    required this.semanticLabel,
    required this.choices,
    required this.value,
    required this.onChanged,
    super.key,
  });

  /// Names the group for the screen reader.
  final String semanticLabel;

  /// Each value with its text, in order.
  final List<(T, String)> choices;

  final T value;

  /// Not called for the row that is already chosen.
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Semantics(
      container: true,
      explicitChildNodes: true,
      role: SemanticsRole.radioGroup,
      label: semanticLabel,
      child: Material(
        color: colors.card,
        borderRadius: BorderRadius.circular(RegulaRadius.card),
        clipBehavior: Clip.antiAlias,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: RegulaSpace.x4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final (i, (value, text)) in choices.indexed) ...[
                if (i > 0)
                  Divider(
                    height: 1,
                    thickness: 1,
                    indent: RegulaSpace.x16,
                    endIndent: RegulaSpace.x16,
                    color: colors.line,
                  ),
                _ChoiceRow(
                  text: text,
                  selected: value == this.value,
                  onTap: () {
                    if (value != this.value) onChanged(value);
                  },
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _ChoiceRow extends StatelessWidget {
  const _ChoiceRow({
    required this.text,
    required this.selected,
    required this.onTap,
  });

  final String text;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    inMutuallyExclusiveGroup: true,
    checked: selected,
    child: InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 56),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: RegulaSpace.x16,
            vertical: RegulaSpace.x8,
          ),
          child: Row(
            spacing: 14,
            children: [
              Expanded(
                child: Text(
                  text,
                  style: RegulaText.body.copyWith(
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                    color: context.colors.ink,
                  ),
                ),
              ),
              // Keeps its place, so that no text wraps when it is chosen.
              SizedBox.square(
                dimension: 22,
                child: selected
                    ? const RegulaIcon(
                        RegulaGlyph.check,
                        semanticLabel: null,
                        bold: true,
                      )
                    : null,
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
