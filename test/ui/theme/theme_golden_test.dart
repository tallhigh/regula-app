import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:regula/ui/theme/regula_theme.dart';

import '../../support/golden.dart';
import 'sample.dart';

void main() {
  setUpAll(loadAppFonts);

  final cases = {
    'light': (RegulaTheme.light, 1.0, TextDirection.ltr),
    'dark': (RegulaTheme.dark, 1.0, TextDirection.ltr),
    'light_text_200': (RegulaTheme.light, 2.0, TextDirection.ltr),
    'dark_rtl': (RegulaTheme.dark, 1.0, TextDirection.rtl),
  };

  for (final MapEntry(key: name, value: (theme, scale, direction))
      in cases.entries) {
    testWidgets('token sheet: $name', (tester) async {
      useGoldenDevice(tester, brightness: theme.brightness);
      tester.platformDispatcher.textScaleFactorTestValue = scale;

      await tester.pumpWidget(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: theme,
          home: Directionality(
            textDirection: direction,
            child: const ThemeSample(),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      await expectLater(
        captureScreen(tester),
        matchesGoldenFile('goldens/token_sheet_$name.png'),
      );
    });
  }
}
