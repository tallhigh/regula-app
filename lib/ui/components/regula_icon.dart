import 'package:flutter/widgets.dart';
import 'package:regula/ui/theme/regula_colors.dart';

/// Line icons, drawn with the paths from `design/html`.
enum RegulaGlyph {
  back(mirrored: true),
  forward(mirrored: true),
  close,
  minus,
  plus,
  check,
  warning;

  const RegulaGlyph({this.mirrored = false});

  /// Follows the reading direction.
  final bool mirrored;
}

class RegulaIcon extends StatelessWidget {
  const RegulaIcon(
    this.glyph, {
    required this.semanticLabel,
    this.size = 22,
    this.color,
    super.key,
  });

  /// The arrow at the end of a list row that opens another screen.
  const RegulaIcon.chevron({super.key})
    : glyph = RegulaGlyph.forward,
      semanticLabel = null,
      size = 18,
      color = null;

  final RegulaGlyph glyph;

  /// Null only when the text or button around the icon already says it.
  final String? semanticLabel;

  final double size;

  /// Defaults to `ink`, for the chevron to `sub`.
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final fallback = glyph == RegulaGlyph.forward ? colors.sub : colors.ink;
    final icon = CustomPaint(
      size: Size.square(size),
      painter: _GlyphPainter(
        glyph,
        color ?? fallback,
        mirror:
            glyph.mirrored && Directionality.of(context) == TextDirection.rtl,
      ),
    );
    if (semanticLabel == null) return icon;
    return Semantics(label: semanticLabel, image: true, child: icon);
  }
}

class _GlyphPainter extends CustomPainter {
  const _GlyphPainter(this.glyph, this.color, {required this.mirror});

  final RegulaGlyph glyph;
  final Color color;
  final bool mirror;

  @override
  void paint(Canvas canvas, Size size) {
    if (mirror) {
      canvas
        ..translate(size.width, 0)
        ..scale(-1, 1);
    }
    canvas.scale(size.width / 24);
    final path = Path();
    void line(List<(double, double)> points, {bool close = false}) =>
        path..addPolygon([for (final (x, y) in points) Offset(x, y)], close);

    switch (glyph) {
      case RegulaGlyph.back:
        line([(15, 5), (8, 12), (15, 19)]);
      case RegulaGlyph.forward:
        line([(9, 5), (16, 12), (9, 19)]);
      case RegulaGlyph.close:
        line([(6, 6), (18, 18)]);
        line([(18, 6), (6, 18)]);
      case RegulaGlyph.minus:
        line([(5, 12), (19, 12)]);
      case RegulaGlyph.plus:
        line([(12, 5), (12, 19)]);
        line([(5, 12), (19, 12)]);
      case RegulaGlyph.check:
        line([(5, 12.5), (9.5, 17), (19, 7.5)]);
      case RegulaGlyph.warning:
        line([(12, 4), (21, 20), (3, 20)], close: true);
        line([(12, 10), (12, 14)]);
        line([(12, 17), (12, 17.5)]);
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_GlyphPainter old) =>
      old.glyph != glyph || old.color != color || old.mirror != mirror;
}
