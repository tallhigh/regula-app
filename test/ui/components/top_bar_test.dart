import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:regula/ui/components/regula_top_bar.dart';
import 'package:regula/ui/theme/regula_theme.dart';

import '../../support/golden.dart';

void main() {
  setUpAll(loadAppFonts);

  Future<RenderParagraph> pump(
    WidgetTester tester,
    String title,
    double scale,
  ) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(320, 568);
    tester.platformDispatcher.textScaleFactorTestValue = scale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(
      MaterialApp(
        theme: RegulaTheme.light,
        home: Scaffold(
          body: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: RegulaTopBar(title: title),
          ),
        ),
      ),
    );
    return tester.renderObject<RenderParagraph>(
      find.descendant(of: find.text(title), matching: find.byType(RichText)),
    );
  }

  testWidgets('no word breaks and there are at most two lines', (tester) async {
    for (final scale in [1.0, 1.5, 2.0, 3.1]) {
      for (final title in [
        'Dil',
        'Hatırlatma saati',
        'Kaynaklar ve tıbbi uyarı',
        'Yedekten geri yükle',
      ]) {
        final paragraph = await pump(tester, title, scale);
        final where = '$title $scale';
        expect(
          paragraph.getMinIntrinsicWidth(double.infinity),
          lessThanOrEqualTo(paragraph.constraints.maxWidth),
          reason: where,
        );
        final tops = {
          for (final box in paragraph.getBoxesForSelection(
            TextSelection(baseOffset: 0, extentOffset: title.length),
          ))
            box.top.round(),
        };
        expect(tops.length, lessThanOrEqualTo(2), reason: where);
      }
    }
  });

  testWidgets('a title that fits keeps the size the user chose', (
    tester,
  ) async {
    final paragraph = await pump(tester, 'Dil', 2);
    expect(paragraph.textScaler.scale(10), 20);
  });
}
