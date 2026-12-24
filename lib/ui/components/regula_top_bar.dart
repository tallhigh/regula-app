import 'dart:math' as math;

import 'package:flutter/widgets.dart';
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
                child: _Title(
                  title,
                  style: RegulaText.section.copyWith(color: colors.ink),
                ),
              ),
              if (subtitle case final subtitle?)
                Text(
                  subtitle,
                  textAlign: TextAlign.center,
                  style: RegulaText.note.copyWith(color: colors.sub),
                ),
            ],
          ),
        ),
        trailing ?? empty,
      ],
    );
  }
}

/// Large text is made a little smaller when a word would break or the title
/// would need a third line. Never smaller than without large text.
class _Title extends StatelessWidget {
  const _Title(this.text, {required this.style});

  final String text;
  final TextStyle style;

  static const _step = 0.05;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final scaler = MediaQuery.textScalerOf(context);
      final full = scaler.scale(style.fontSize!) / style.fontSize!;
      final painter = TextPainter(
        text: TextSpan(
          text: text,
          style: DefaultTextStyle.of(context).style.merge(style),
        ),
        textAlign: TextAlign.center,
        textDirection: Directionality.of(context),
        locale: Localizations.maybeLocaleOf(context),
        textScaler: scaler,
      );
      bool fits() {
        painter.layout(maxWidth: constraints.maxWidth);
        return painter.minIntrinsicWidth <= constraints.maxWidth &&
            painter.computeLineMetrics().length <= 2;
      }

      var used = scaler;
      for (var scale = full; !fits() && scale > 1; scale -= _step) {
        used = TextScaler.linear(math.max(1, scale - _step));
        painter.textScaler = used;
      }
      painter.dispose();
      return Text(
        text,
        textAlign: TextAlign.center,
        textScaler: used,
        style: style,
      );
    },
  );
}
