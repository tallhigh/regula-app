import 'package:material_ui/material_ui.dart';
import 'package:regula/ui/components/regula_icon.dart';
import 'package:regula/ui/theme/regula_colors.dart';
import 'package:regula/ui/theme/regula_metrics.dart';
import 'package:regula/ui/theme/regula_text.dart';

/// Rows with a check box on one card, any number can be checked.
class RegulaCheckList extends StatelessWidget {
  const RegulaCheckList({required this.children, super.key});

  final List<RegulaCheckRow> children;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Material(
      color: colors.card,
      borderRadius: BorderRadius.circular(RegulaRadius.card),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (i, child) in children.indexed) ...[
            if (i > 0) Divider(height: 1, thickness: 1, color: colors.line),
            child,
          ],
        ],
      ),
    );
  }
}

/// Read as one check box.
class RegulaCheckRow extends StatelessWidget {
  const RegulaCheckRow({
    required this.title,
    required this.checked,
    required this.onChanged,
    this.subtitle,
    super.key,
  });

  final String title;
  final String? subtitle;
  final bool checked;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return MergeSemantics(
      child: Semantics(
        checked: checked,
        child: InkWell(
          onTap: () => onChanged(!checked),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 65),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: RegulaSpace.x16,
                vertical: RegulaSpace.x8,
              ),
              child: Row(
                spacing: 14,
                children: [
                  Container(
                    width: 26,
                    height: 26,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: checked ? colors.btn : null,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: checked ? colors.btn : colors.tick,
                        width: 2,
                      ),
                    ),
                    child: checked
                        ? RegulaIcon(
                            RegulaGlyph.check,
                            semanticLabel: null,
                            size: 18,
                            color: colors.onBtn,
                            bold: true,
                          )
                        : null,
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          title,
                          style: RegulaText.bodyLarge.copyWith(
                            fontWeight: FontWeight.w500,
                            color: colors.ink,
                          ),
                        ),
                        if (subtitle case final subtitle?)
                          Text(
                            subtitle,
                            style: RegulaText.note.copyWith(color: colors.sub),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
