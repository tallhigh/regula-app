import 'package:flutter/widgets.dart';
import 'package:regula/l10n/generated/app_localizations.dart';
import 'package:regula/ui/theme/regula_colors.dart';

/// The names of the bleeding values, by their number from 0 to 4.
List<String> flowLabels(AppLocalizations l10n) => [
  l10n.flowNone,
  l10n.flowSpotting,
  l10n.flowLight,
  l10n.flowMedium,
  l10n.flowHeavy,
];

/// A bar on a baseline, higher for heavier bleeding. A dash for none.
///
/// A decoration, the name of the value stands beside it.
class FlowBar extends StatelessWidget {
  const FlowBar(this.flow, {this.size = 26, super.key})
    : assert(flow >= 0 && flow <= 4);

  /// See [flowLabels].
  final int flow;

  final double size;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return CustomPaint(
      size: Size.square(size),
      painter: _FlowPainter(
        flow,
        bar: colors.blood,
        baseline: colors.tick,
        none: colors.sub,
      ),
    );
  }
}

class _FlowPainter extends CustomPainter {
  const _FlowPainter(
    this.flow, {
    required this.bar,
    required this.baseline,
    required this.none,
  });

  final int flow;
  final Color bar;
  final Color baseline;
  final Color none;

  static const _floor = 23.0;
  static const _step = 4.6;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 26);
    final line = Paint()..style = PaintingStyle.stroke;
    if (flow == 0) {
      canvas.drawLine(
        const Offset(7, _floor),
        const Offset(19, _floor),
        line
          ..color = none
          ..strokeWidth = 2
          ..strokeCap = StrokeCap.round,
      );
      return;
    }
    canvas
      ..drawLine(
        const Offset(5, 24),
        const Offset(21, 24),
        line
          ..color = baseline
          ..strokeWidth = 1.5,
      )
      ..drawRRect(
        RRect.fromLTRBR(
          9,
          _floor - 3 - flow * _step,
          17,
          _floor,
          const Radius.circular(2),
        ),
        Paint()..color = bar,
      );
  }

  @override
  bool shouldRepaint(_FlowPainter old) =>
      old.flow != flow ||
      old.bar != bar ||
      old.baseline != baseline ||
      old.none != none;
}
