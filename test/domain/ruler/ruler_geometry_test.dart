import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:regula/domain/ruler/ruler_data.dart';
import 'package:regula/domain/ruler/ruler_geometry.dart';

const _fiveDays = [
  RulerBleeding.light,
  RulerBleeding.heavy,
  RulerBleeding.medium,
  RulerBleeding.light,
  RulerBleeding.spotting,
];

CycleRulerData _main() => CycleRulerData(
  dayCount: 42,
  bleeding: _fiveDays,
  today: 29,
  expectedRange: const RulerExpectedRange(35, 42),
);

/// The SVG values are rounded to one decimal.
Matcher _svg(double value) => closeTo(value, 0.0501);

void _expectRect(RulerRect rect, double x, double y, double w, double h) {
  expect(rect.left, _svg(x));
  expect(rect.top, _svg(y));
  expect(rect.width, _svg(w));
  expect(rect.height, _svg(h));
}

void main() {
  group('matches the SVG in design/html', () {
    test('Main, 350 x 108', () {
      final g = RulerGeometry(data: _main(), width: 350, height: 108);

      _expectRect(g.bars[0].rect, 5.1, 34.7, 5.9, 53.3);
      _expectRect(g.bars[1].rect, 13.3, 6, 5.9, 82);
      _expectRect(g.bars[2].rect, 21.4, 20.4, 5.9, 67.6);
      _expectRect(g.bars[4].rect, 37.7, 49.1, 5.9, 38.9);
      _expectRect(g.ticks[0].rect, 48, 66.7, 1.5, 21.3);
      _expectRect(g.ticks[1].rect, 56.2, 55.2, 1.5, 32.8);
      _expectRect(g.ticks.last.rect, 276, 66.7, 1.5, 21.3);
      _expectRect(g.hatch!.rect, 280.9, 42.6, 65.1, 45.4);
      _expectRect(g.today!.line, 234.6, 8, 3, 80);
      expect(g.today!.dot.x, _svg(236.1));
      expect(g.today!.dot.y, 7);
      expect(g.today!.dot.radius, 6);
      expect(g.labels.map((l) => l.day), [7, 14, 21, 28, 35, 42]);
      expect(g.labels.first.centerX, _svg(56.9));
      expect(g.labels.last.centerX, _svg(341.9));
      expect(g.labels.first.baseline, 105);
    });

    test('System, 1136 x 190', () {
      final g = RulerGeometry(data: _main(), width: 1136, height: 190);

      _expectRect(g.bars[0].rect, 7.8, 63.4, 19.3, 106.6);
      _expectRect(g.ticks[1].rect, 177.8, 104.4, 1.5, 65.6);
      _expectRect(g.hatch!.rect, 917.1, 90.2, 214.9, 79.8);
      _expectRect(g.today!.line, 767.9, 8, 3, 162);
      expect(g.labels.first.baseline, 187);
    });

    test('Patterns row, 268 x 38 on a 47 day scale', () {
      final g = RulerGeometry(
        data: CycleRulerData(
          dayCount: 38,
          bleeding: _fiveDays,
          symptoms: const {
            27: RulerSymptomLevel.mild,
            33: RulerSymptomLevel.moderate,
            34: RulerSymptomLevel.strong,
          },
        ),
        width: 268,
        height: 38,
        scaleDays: 47,
        labels: null,
      );

      _expectRect(g.bars[0].rect, 4.8, 15.2, 4, 20.8);
      _expectRect(g.ticks[1].rect, 39.2, 23.2, 1.5, 12.8);
      _expectRect(g.ticks.last.rect, 210.7, 27.7, 1.5, 8.3);
      expect(g.symptoms[0].x, _svg(150.6));
      expect(g.symptoms[0].y, _svg(13));
      expect(g.symptoms[1].x, _svg(183.8));
      expect(g.symptoms.map((s) => s.radius), [2.2, 3, 3.8]);
      expect(g.labels, isEmpty);
    });

    test('Widget, 130 x 54, bars keep a minimum width', () {
      final g = RulerGeometry(
        data: _main(),
        width: 130,
        height: 54,
        labels: null,
      );

      _expectRect(g.bars[0].rect, 4, 20.8, 3, 31.2);
      expect(g.bars[0].rect.radius, 1.5);
      _expectRect(g.hatch!.rect, 102.8, 29.3, 23.2, 22.7);
    });
  });

  test('no record and no bleeding stay apart', () {
    final g = RulerGeometry(
      data: CycleRulerData(
        dayCount: 28,
        bleeding: const [RulerBleeding.light, RulerBleeding.none, null],
      ),
      width: 350,
      height: 108,
    );

    expect(g.bars.map((b) => b.day), [1]);
    expect(g.ticks[0].isRecorded, isTrue);
    expect(g.ticks[1].isRecorded, isFalse);
    expect(g.ticks.last.isRecorded, isFalse);
  });

  test('right to left mirrors every position', () {
    final ltr = RulerGeometry(data: _main(), width: 350, height: 108);
    final rtl = RulerGeometry(
      data: _main(),
      width: 350,
      height: 108,
      rightToLeft: true,
    );

    expect(rtl.bars.first.rect.right, closeTo(350 - 5.14, 0.01));
    for (var i = 0; i < ltr.ticks.length; i++) {
      expect(
        rtl.ticks[i].rect.centerX,
        closeTo(350 - ltr.ticks[i].rect.centerX, 1e-9),
      );
    }
    expect(rtl.hatch!.rect.right, closeTo(350 - ltr.hatch!.rect.left, 1e-9));
    expect(rtl.hatch!.rect.width, closeTo(ltr.hatch!.rect.width, 1e-9));
    expect(rtl.today!.dot.x, closeTo(350 - ltr.today!.dot.x, 1e-9));
    expect(rtl.labels.last.centerX, closeTo(350 - 341.93, 0.01));
  });

  group('day numbers at 320 px', () {
    for (final (days, step) in [
      (15, 7),
      (28, 7),
      (45, 7),
      (60, 7),
      (61, 14),
      (90, 14),
      (120, 14),
    ]) {
      for (final rtl in [false, true]) {
        test('$days days, ${rtl ? 'right to left' : 'left to right'}', () {
          final g = RulerGeometry(
            data: CycleRulerData(dayCount: days),
            width: 320,
            height: 108,
            rightToLeft: rtl,
          );

          expect(g.labels.map((l) => l.day), [
            for (var day = step; day <= days; day += step) day,
          ]);
          _expectNoOverlap(g, 320);
          expect(g.ticks, hasLength(days));
        });
      }
    }

    test('no length from 15 to 120 overlaps at any text size', () {
      for (var days = 15; days <= 120; days++) {
        for (final fontSize in [12.0, 24.0, 36.0]) {
          final g = RulerGeometry(
            data: CycleRulerData(dayCount: days),
            width: 320,
            height: 108,
            labels: RulerLabelStyle(fontSize: fontSize),
          );
          expect(g.labels, isNotEmpty);
          if (fontSize == 12) expect(g.labels.first.day, days > 60 ? 14 : 7);
          _expectNoOverlap(g, 320);
        }
      }
    });
  });

  test('one scale gives one day width', () {
    double pitchOf(int days) => RulerGeometry(
      data: CycleRulerData(dayCount: days),
      width: 268,
      height: 38,
      scaleDays: 120,
      labels: null,
    ).pitch;

    expect(pitchOf(15), pitchOf(120));
  });

  test('a single expected day is refused', () {
    expect(() => RulerExpectedRange(35, 35), throwsAssertionError);
  });

  test('summary counts recorded bleeding days only', () {
    final summary = CycleRulerData(
      dayCount: 42,
      bleeding: const [
        RulerBleeding.heavy,
        RulerBleeding.none,
        null,
        RulerBleeding.spotting,
      ],
      today: 29,
      expectedRange: const RulerExpectedRange(35, 42),
    ).summary;

    expect(summary.bleedingDays, 2);
    expect(summary.today, 29);
    expect(summary.expectedRange!.startDay, 35);
    expect(summary.expectedRange!.endDay, 42);
  });

  test('geometry imports no Flutter library', () {
    final imports = [
      for (final file in Directory('lib/domain/ruler').listSync())
        ...File(file.path)
            .readAsLinesSync()
            .where((line) => line.startsWith('import ')),
    ];

    expect(imports.toSet(), {
      "import 'dart:math' as math;",
      "import 'package:regula/domain/ruler/ruler_data.dart';",
    });
  });
}

void _expectNoOverlap(RulerGeometry g, double width) {
  final boxes = [...g.labels]..sort((a, b) => a.left.compareTo(b.left));
  for (var i = 0; i < boxes.length; i++) {
    expect(boxes[i].left, greaterThanOrEqualTo(0));
    expect(boxes[i].right, lessThanOrEqualTo(width));
    if (i > 0) expect(boxes[i].left, greaterThan(boxes[i - 1].right));
  }
}
