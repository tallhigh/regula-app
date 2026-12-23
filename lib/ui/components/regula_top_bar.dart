import 'package:flutter/widgets.dart';
import 'package:regula/ui/components/component_text.dart';
import 'package:regula/ui/theme/regula_colors.dart';
import 'package:regula/ui/theme/regula_metrics.dart';
import 'package:regula/ui/theme/regula_text.dart';

/// A centered screen title between two optional icon buttons.
class RegulaTopBar extends StatelessWidget {
  const RegulaTopBar({
    required this.title,
    this.subtitle,
    this.leading,
    this.trailing,
    super.key,
  });

  final String title;
  final String? subtitle;

  /// A `RegulaIconButton`, usually back.
  final Widget? leading;

  /// A `RegulaIconButton`, usually close.
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    // Keeps the title centered when one side is empty.
    final empty = SizedBox.square(dimension: RegulaSpace.touchTarget);
    return Row(
      spacing: RegulaSpace.x12,
      children: [
        leading ?? empty,
        Expanded(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Semantics(
                header: true,
                child: Text(
                  title,
                  textAlign: TextAlign.center,
                  style: RegulaText.section.tinted(colors.ink),
                ),
              ),
              if (subtitle case final subtitle?)
                Text(
                  subtitle,
                  textAlign: TextAlign.center,
                  style: RegulaText.note.tinted(colors.sub),
                ),
            ],
          ),
        ),
        trailing ?? empty,
      ],
    );
  }
}
