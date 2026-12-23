import 'package:material_ui/material_ui.dart';
import 'package:regula/l10n/generated/app_localizations.dart';
import 'package:regula/ui/theme/regula_colors.dart';

/// The sign of the app, drawn with the numbers from `design/html/Lock.dc.html`.
/// Light on dark and the other way round, so that it stands out in both modes.
class RegulaMark extends StatelessWidget {
  const RegulaMark({this.size = 56, super.key});

  final double size;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Semantics(
      container: true,
      image: true,
      label: AppLocalizations.of(context).appTitle,
      child: CustomPaint(
        size: Size.square(size),
        painter: _MarkPainter(
          ground: context.colors.btn,
          ticks: context.colors.onBtn,
          // The ground has the color of the other mode, so its red fits.
          bars: (dark ? RegulaColors.light : RegulaColors.dark).blood,
        ),
      ),
    );
  }
}

class _MarkPainter extends CustomPainter {
  const _MarkPainter({
    required this.ground,
    required this.ticks,
    required this.bars,
  });

  final Color ground;
  final Color ticks;
  final Color bars;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 100);
    void box(double left, double top, double width, double radius, Color c) =>
        canvas.drawRRect(
          RRect.fromLTRBR(left, top, left + width, 74, Radius.circular(radius)),
          Paint()..color = c,
        );
    canvas.drawRRect(
      RRect.fromLTRBR(0, 0, 100, 100, const Radius.circular(23)),
      Paint()..color = ground,
    );
    box(17, 40, 8, 2, bars);
    box(28.6, 22, 8, 2, bars);
    box(40.2, 34, 8, 2, bars);
    for (final left in [51.8, 63.4, 75.0]) {
      box(left, 56, 4, 1.5, ticks);
    }
  }

  @override
  bool shouldRepaint(_MarkPainter old) =>
      old.ground != ground || old.ticks != ticks || old.bars != bars;
}
