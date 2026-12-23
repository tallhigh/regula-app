import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/golden.dart';
import '../../support/overflow.dart';
import 'support.dart';

/// Apart from the other goldens, because RG-67 changes the first question.
void main() {
  setUpAll(loadAppFonts);

  final ios = TargetPlatformVariant.only(TargetPlatform.iOS);

  for (final (variant, brightness, locale, scale) in [
    ('light', Brightness.light, const Locale('tr', 'TR'), 1.0),
    ('dark', Brightness.dark, const Locale('tr', 'TR'), 1.0),
    ('light_rtl', Brightness.light, const Locale('ar'), 1.0),
    ('light_text_200', Brightness.light, const Locale('tr', 'TR'), 2.0),
  ]) {
    Future<void> expectGolden(WidgetTester tester, String name) async {
      expect(clippedTexts(tester), isEmpty);
      await expectLater(
        captureScreen(tester),
        matchesGoldenFile('goldens/${name}_$variant.png'),
      );
    }

    String levelText(String turkish, String english) =>
        locale.languageCode == 'tr' ? turkish : english;

    testWidgets('question new period golden: $variant', (tester) async {
      useDesignDevice(
        tester,
        brightness: brightness,
        locale: locale,
        scale: scale,
      );
      final app = await pumpToday(tester, prepare: addMain);
      await app.press(levelText('Orta', 'Medium'));
      await expectGolden(tester, 'question_new_period');
    }, variant: ios);

    testWidgets('question period change golden: $variant', (tester) async {
      useDesignDevice(
        tester,
        brightness: brightness,
        locale: locale,
        scale: scale,
      );
      final app = await pumpToday(tester, prepare: addPeriodWithNote);
      await app.press(levelText('Yok', 'None'));
      await expectGolden(tester, 'question_period_change');
    }, variant: ios);
  }
}
