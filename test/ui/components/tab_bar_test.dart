import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:regula/ui/components/regula_icon.dart';
import 'package:regula/ui/components/regula_tab_bar.dart';

import '../../support/golden.dart';
import '../../support/overflow.dart';
import 'harness.dart';

const _turkish = ['Bugün', 'Takvim', 'Örüntüler', 'Rehber', 'Ayarlar'];

void main() {
  setUpAll(loadAppFonts);

  Future<List<int>> pumpBar(
    WidgetTester tester, {
    List<String> labels = _turkish,
    double textScale = 1,
    double width = 390,
  }) async {
    final taps = <int>[];
    await pumpComponent(
      tester,
      OverflowBox(
        // Between the edges of the screen, as in the app.
        maxWidth: width,
        alignment: Alignment.topCenter,
        child: Align(
          alignment: Alignment.topCenter,
          heightFactor: 1,
          child: RegulaTabBar(
            semanticLabel: 'bar',
            tabs: [
              for (final (i, label) in labels.indexed)
                RegulaTab(RegulaGlyph.values[i], label),
            ],
            selected: 1,
            onSelected: taps.add,
          ),
        ),
      ),
      size: Size(width, 844),
      textScale: textScale,
    );
    expect(clippedTexts(tester), isEmpty);
    return taps;
  }

  List<Rect> rects(WidgetTester tester) => [
    for (var i = 0; i < 5; i++)
      tester.getRect(find.byType(RegulaTabButton).at(i)),
  ];

  testWidgets('has the size of the design and equal tabs', (tester) async {
    final taps = await pumpBar(tester);
    expect(tester.getSize(find.byType(RegulaTabBar)), const Size(390, 84));
    for (final rect in rects(tester)) {
      expect(rect.width, moreOrLessEquals(74.8, epsilon: 0.01));
      expect(rect.height, 56);
    }
    for (final label in _turkish) {
      await tester.tap(find.text(label));
    }
    expect(taps, [0, 1, 2, 3, 4]);
  });

  testWidgets('a long label takes room from the others', (tester) async {
    await pumpBar(
      tester,
      labels: ['Heute', 'Kalender', 'Muster', 'Ratgeber', 'Einstellungen'],
    );
    final tabs = rects(tester);
    expect({for (final tab in tabs) tab.top}, hasLength(1));
    expect(tabs.last.width, greaterThan(tabs.first.width));
  });

  testWidgets('large text moves tabs to more rows', (tester) async {
    await pumpBar(tester, textScale: 2);
    expect({for (final tab in rects(tester)) tab.top}, hasLength(2));
  });

  testWidgets('the selected tab differs without color', (tester) async {
    await pumpBar(tester);
    bool bold(int index) => tester
        .widget<RegulaIcon>(
          find.descendant(
            of: find.byType(RegulaTabButton).at(index),
            matching: find.byType(RegulaIcon),
          ),
        )
        .bold;
    FontWeight? weight(String label) =>
        tester.widget<Text>(find.text(label)).style!.fontWeight;
    expect(
      [for (var i = 0; i < 5; i++) bold(i)],
      [false, true, false, false, false],
    );
    expect(weight('Takvim'), FontWeight.w600);
    expect(weight('Bugün'), FontWeight.w500);
  });

  testWidgets('stays above the bar of the system', (tester) async {
    tester.view.padding = const FakeViewPadding(bottom: 48 * goldenPixelRatio);
    tester.view.viewPadding = tester.view.padding;
    await pumpBar(tester);
    final bar = tester.getRect(find.byType(RegulaTabBar));
    expect(bar.bottom - rects(tester).first.bottom, 48);
  });
}
