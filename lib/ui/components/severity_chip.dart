import 'package:material_ui/material_ui.dart';
import 'package:regula/l10n/generated/app_localizations.dart';
import 'package:regula/ui/theme/regula_colors.dart';
import 'package:regula/ui/theme/regula_metrics.dart';
import 'package:regula/ui/theme/regula_text.dart';

/// A symptom. Each tap moves to the next severity: 1 mild, 2 moderate,
/// 3 strong, then null, which means nothing is recorded.
class SeverityChip extends StatelessWidget {
  const SeverityChip({
    required this.label,
    required this.severity,
    required this.onChanged,
    super.key,
  }) : assert(severity == null || (severity >= 1 && severity <= _max)),
       _presence = null;

  /// A symptom without a severity. Each tap records it or takes it away.
  SeverityChip.presence({
    required this.label,
    required bool selected,
    required ValueChanged<bool> onChanged,
    super.key,
  }) : severity = null,
       onChanged = ((_) => onChanged(!selected)),
       _presence = selected;

  static const _max = 3;

  final String label;
  final int? severity;
  final ValueChanged<int?> onChanged;

  /// Null for a symptom with a severity.
  final bool? _presence;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.colors;
    final severity = this.severity;
    final selected = _presence ?? severity != null;
    final foreground = selected ? colors.onBlue : colors.ink;
    return Semantics(
      container: true,
      button: true,
      selected: selected,
      value: switch (severity) {
        null => selected ? null : l10n.severityOff,
        1 => l10n.severityMild,
        2 => l10n.severityModerate,
        _ => l10n.severityStrong,
      },
      child: Material(
        color: selected ? colors.blue : Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(RegulaRadius.chip),
          side: selected
              ? BorderSide.none
              : BorderSide(color: colors.line, width: 1.5),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => onChanged(switch (severity) {
            null => 1,
            _max => null,
            final level => level + 1,
          }),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minWidth: RegulaSpace.touchTarget,
              minHeight: RegulaSpace.touchTarget,
            ),
            child: Padding(
              padding: EdgeInsets.symmetric(
                // The border takes room in the design.
                horizontal: selected ? 12 : 13.5,
                vertical: RegulaSpace.x8,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                spacing: RegulaSpace.x8,
                children: [
                  Flexible(
                    child: Text(
                      label,
                      style: RegulaText.bodySmall.copyWith(
                        fontWeight: FontWeight.w500,
                        color: foreground,
                      ),
                    ),
                  ),
                  if (severity != null)
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      spacing: 2,
                      children: [
                        for (var level = 1; level <= _max; level++)
                          Container(
                            width: 6,
                            height: 12,
                            decoration: BoxDecoration(
                              color: level <= severity ? foreground : null,
                              border: Border.all(color: foreground),
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                      ],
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
