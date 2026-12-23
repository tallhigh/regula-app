import 'dart:math' as math;

import 'package:flutter/widgets.dart';

/// Text whose lines are about equally long, like `text-wrap: balance`: as
/// narrow as it gets without another line.
class BalancedText extends StatelessWidget {
  const BalancedText(this.text, {required this.style, super.key});

  final String text;
  final TextStyle style;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final painter = TextPainter(
        text: TextSpan(text: text, style: style),
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context),
        locale: Localizations.maybeLocaleOf(context),
      )..layout(maxWidth: constraints.maxWidth);
      final height = painter.height;
      // The longest word has to fit.
      var low = math.min(painter.minIntrinsicWidth, constraints.maxWidth);
      var high = constraints.maxWidth;
      while (high - low > 1) {
        final middle = (low + high) / 2;
        painter.layout(maxWidth: middle);
        if (painter.height > height || painter.width > middle) {
          low = middle;
        } else {
          high = middle;
        }
      }
      painter.dispose();
      return Align(
        alignment: AlignmentDirectional.centerStart,
        child: SizedBox(
          width: high.ceilToDouble(),
          child: Text(text, style: style),
        ),
      );
    },
  );
}
