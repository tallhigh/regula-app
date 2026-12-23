import 'package:flutter/widgets.dart';
import 'package:regula/l10n/generated/app_localizations.dart';
import 'package:regula/ui/components/option_grid.dart';
import 'package:regula/ui/theme/regula_colors.dart';
import 'package:regula/ui/theme/regula_metrics.dart';
import 'package:regula/ui/theme/regula_text.dart';

/// Bleeding of a day: 0 none, 1 spotting, 2 light, 3 medium, 4 heavy.
///
/// Null means nothing is recorded. Tapping the selected option goes back to
/// null.
class FlowPicker extends StatelessWidget {
  const FlowPicker({required this.value, required this.onChanged, super.key})
    : assert(value == null || (value >= 0 && value <= 4));

  final int? value;
  final ValueChanged<int?> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.colors;
    final labels = [
      l10n.flowNone,
      l10n.flowSpotting,
      l10n.flowLight,
      l10n.flowMedium,
      l10n.flowHeavy,
    ];
    final bold = RegulaText.label.copyWith(
      fontWeight: FontWeight.w600,
      color: colors.ink,
    );
    return OptionGrid(
      semanticLabel: l10n.flowLabel,
      labels: labels,
      labelStyle: bold,
      gap: 6,
      cellBuilder: (i) {
        final selected = value == i;
        return OptionCell(
          selected: selected,
          onTap: () => onChanged(selected ? null : i),
          radius: RegulaRadius.option,
          minHeight: 74,
          border: selected
              ? BorderSide(color: colors.ink, width: 2)
              : BorderSide(color: colors.line, width: 1.5),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            spacing: 6,
            children: [
              CustomPaint(
                size: const Size.square(26),
                painter: _FlowPainter(
                  i,
                  bar: colors.blood,
                  baseline: colors.tick,
                  none: colors.sub,
                ),
              ),
              Text(
                labels[i],
                textAlign: TextAlign.center,
                style: (selected ? bold : RegulaText.label).copyWith(
                  color: colors.ink,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// A bar on a baseline, higher for heavier bleeding. A dash for none.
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
