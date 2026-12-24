import 'dart:math' show pi;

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
  backspace,
  warning,
  lock,
  face,
  hidden,
  calendar,
  clock,
  export,
  import,
  document,
  trash,
  edit,
  today,
  patterns,
  guides,
  settings,
  up,
  down;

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
    this.bold = false,
    super.key,
  });

  /// The arrow at the end of a list row that opens another screen.
  const RegulaIcon.chevron({super.key})
    : glyph = RegulaGlyph.forward,
      semanticLabel = null,
      size = 18,
      color = null,
      bold = false;

  final RegulaGlyph glyph;

  /// Null only when the text or button around the icon already says it.
  final String? semanticLabel;

  final double size;

  /// Defaults to `ink`, for the chevron to `sub`.
  final Color? color;

  /// Thicker lines, for the selected tab.
  final bool bold;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final fallback = glyph == RegulaGlyph.forward ? colors.sub : colors.ink;
    final icon = CustomPaint(
      size: Size.square(size),
      painter: _GlyphPainter(
        glyph,
        color ?? fallback,
        strokeWidth: bold ? 2.4 : 1.8,
        mirror:
            glyph.mirrored && Directionality.of(context) == TextDirection.rtl,
      ),
    );
    if (semanticLabel == null) return icon;
    return Semantics(label: semanticLabel, image: true, child: icon);
  }
}

class _GlyphPainter extends CustomPainter {
  const _GlyphPainter(
    this.glyph,
    this.color, {
    required this.strokeWidth,
    required this.mirror,
  });

  final RegulaGlyph glyph;
  final Color color;
  final double strokeWidth;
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
      case RegulaGlyph.backspace:
        line([(9, 6), (20, 6), (20, 18), (9, 18), (4, 12)], close: true);
        line([(11.5, 10), (15.5, 14)]);
        line([(15.5, 10), (11.5, 14)]);
      case RegulaGlyph.warning:
        line([(12, 4), (21, 20), (3, 20)], close: true);
        line([(12, 10), (12, 14)]);
        line([(12, 17), (12, 17.5)]);
      case RegulaGlyph.lock:
        path
          ..addRRect(RRect.fromLTRBR(5, 11, 19, 20, const Radius.circular(2)))
          ..moveTo(8, 11)
          ..lineTo(8, 8)
          ..arcTo(const Rect.fromLTRB(8, 4, 16, 12), pi, pi, false)
          ..lineTo(16, 11);
      case RegulaGlyph.face:
        line([(4, 8), (4, 5), (7, 5)]);
        line([(17, 5), (20, 5), (20, 8)]);
        line([(20, 16), (20, 19), (17, 19)]);
        line([(7, 19), (4, 19), (4, 16)]);
        line([(9, 10), (9, 11)]);
        line([(15, 10), (15, 11)]);
        path
          ..moveTo(9, 15)
          ..relativeCubicTo(2, 1.4, 4, 1.4, 6, 0);
      case RegulaGlyph.hidden:
        path
          ..moveTo(3, 12)
          ..cubicTo(3, 12, 6.5, 6, 12, 6)
          ..cubicTo(17.5, 6, 21, 12, 21, 12)
          ..cubicTo(21, 12, 17.5, 18, 12, 18)
          ..cubicTo(6.5, 18, 3, 12, 3, 12)
          ..close();
        line([(4, 4), (20, 20)]);
      case RegulaGlyph.calendar:
        path.addRRect(
          RRect.fromLTRBR(3.5, 5, 20.5, 20, const Radius.circular(2)),
        );
        line([(3.5, 10), (20.5, 10)]);
        line([(8, 3), (8, 7)]);
        line([(16, 3), (16, 7)]);
      case RegulaGlyph.clock:
        path.addOval(const Rect.fromLTRB(4, 4, 20, 20));
        line([(12, 8), (12, 12), (15, 14)]);
      case RegulaGlyph.export:
        line([(12, 15), (12, 4)]);
        line([(8, 8), (12, 4), (16, 8)]);
        line([(5, 14), (5, 19), (19, 19), (19, 14)]);
      case RegulaGlyph.import:
        line([(12, 4), (12, 15)]);
        line([(8, 11), (12, 15), (16, 11)]);
        line([(5, 14), (5, 19), (19, 19), (19, 14)]);
      case RegulaGlyph.document:
        line([(7, 3), (14, 3), (18, 7), (18, 21), (7, 21)], close: true);
        line([(14, 3), (14, 7), (18, 7)]);
        line([(10, 12), (15, 12)]);
        line([(10, 16), (15, 16)]);
      case RegulaGlyph.trash:
        line([(5, 7), (19, 7)]);
        line([(10, 7), (10, 4), (14, 4), (14, 7)]);
        line([(7, 7), (8, 20), (16, 20), (17, 7)]);
      case RegulaGlyph.edit:
        line([(5, 19), (6, 15), (16, 5), (19, 8), (9, 18)], close: true);
      case RegulaGlyph.today:
        line([(4, 20), (4, 11)]);
        line([(9, 20), (9, 5)]);
        line([(14, 20), (14, 11)]);
        line([(19, 20), (19, 8)]);
      case RegulaGlyph.patterns:
        line([(4, 6), (16, 6)]);
        line([(4, 12), (20, 12)]);
        line([(4, 18), (13, 18)]);
      case RegulaGlyph.guides:
        const corner = Radius.circular(3);
        path
          ..moveTo(5, 4)
          ..lineTo(16, 4)
          ..arcToPoint(const Offset(19, 7), radius: corner)
          ..lineTo(19, 20)
          ..lineTo(8, 20)
          ..arcToPoint(const Offset(5, 17), radius: corner)
          ..close()
          ..moveTo(5, 17)
          ..arcToPoint(const Offset(8, 14), radius: corner)
          ..lineTo(19, 14);
      case RegulaGlyph.settings:
        line([(4, 7), (13, 7)]);
        line([(17, 7), (20, 7)]);
        line([(4, 17), (7, 17)]);
        line([(11, 17), (20, 17)]);
        path
          ..addOval(const Rect.fromLTRB(13, 5, 17, 9))
          ..addOval(const Rect.fromLTRB(7, 15, 11, 19));
      case RegulaGlyph.up:
        line([(5, 15), (12, 8), (19, 15)]);
      case RegulaGlyph.down:
        line([(5, 9), (12, 16), (19, 9)]);
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_GlyphPainter old) =>
      old.glyph != glyph ||
      old.color != color ||
      old.strokeWidth != strokeWidth ||
      old.mirror != mirror;
}
