import 'package:material_ui/material_ui.dart';
import 'package:regula/ui/components/regula_icon.dart';
import 'package:regula/ui/components/regula_switch.dart';
import 'package:regula/ui/theme/regula_colors.dart';
import 'package:regula/ui/theme/regula_metrics.dart';
import 'package:regula/ui/theme/regula_text.dart';

/// Rows on one card, with an optional heading above it.
class RegulaListGroup extends StatelessWidget {
  const RegulaListGroup({required this.children, this.title, super.key});

  final String? title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      spacing: RegulaSpace.x8,
      children: [
        if (title case final title?)
          Semantics(
            header: true,
            child: Text(
              title,
              style: RegulaText.note.copyWith(
                fontWeight: FontWeight.w600,
                color: colors.sub,
              ),
            ),
          ),
        Material(
          color: colors.card,
          borderRadius: BorderRadius.circular(RegulaRadius.card),
          clipBehavior: Clip.antiAlias,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: RegulaSpace.x4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final (i, child) in children.indexed) ...[
                  if (i > 0)
                    Divider(
                      height: 1,
                      thickness: 1,
                      indent: RegulaSpace.x16,
                      endIndent: RegulaSpace.x16,
                      color: colors.line,
                    ),
                  child,
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// A row of a [RegulaListGroup]. Read as one item, as a button with [onTap].
class RegulaListRow extends StatelessWidget {
  const RegulaListRow({
    required this.title,
    this.icon,
    this.subtitle,
    this.value,
    this.trailing,
    this.onTap,
    super.key,
  });

  final String title;

  /// Before the text. A decoration, the title says what the row is.
  final RegulaGlyph? icon;

  final String? subtitle;

  /// The current setting, at the end of the row. Moves below the title when
  /// both do not fit.
  final String? value;

  /// An icon or a switch after the text.
  final Widget? trailing;

  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return MergeSemantics(
      child: Semantics(
        button: onTap != null,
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
                  if (icon case final icon?)
                    RegulaIcon(icon, semanticLabel: null),
                  Expanded(
                    child: Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 14,
                      runSpacing: 2,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          spacing: 2,
                          children: [
                            Text(
                              title,
                              style: RegulaText.body.copyWith(
                                fontWeight: FontWeight.w500,
                                color: colors.ink,
                              ),
                            ),
                            if (subtitle case final subtitle?)
                              Text(
                                subtitle,
                                style: RegulaText.note.copyWith(
                                  color: colors.sub,
                                ),
                              ),
                          ],
                        ),
                        if (value case final value?)
                          Text(
                            value,
                            style: RegulaText.bodySmall.copyWith(
                              color: colors.sub,
                            ),
                          ),
                      ],
                    ),
                  ),
                  ?trailing,
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A row with a switch. The screen reader reads both as one switch.
class RegulaSwitchRow extends StatelessWidget {
  const RegulaSwitchRow({
    required this.title,
    required this.value,
    required this.onChanged,
    this.icon,
    this.subtitle,
    super.key,
  });

  final String title;

  /// See [RegulaListRow.icon].
  final RegulaGlyph? icon;

  final String? subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return RegulaListRow(
      title: title,
      icon: icon,
      subtitle: subtitle,
      trailing: RegulaSwitch(
        semanticLabel: null,
        value: value,
        onChanged: onChanged,
      ),
    );
  }
}
