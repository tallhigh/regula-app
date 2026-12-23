import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:regula/ui/theme/regula_theme.dart';

import 'load_app_fonts.dart';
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
      tester.view
        ..physicalSize = const Size(780, 1688)
        ..devicePixelRatio = 2;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: theme,
          home: MediaQuery(
            data: MediaQueryData(
              size: const Size(390, 844),
              devicePixelRatio: 2,
              textScaler: TextScaler.linear(scale),
            ),
            child: Directionality(
              textDirection: direction,
              child: const ThemeSample(),
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      await expectLater(
        find.byType(ThemeSample),
        matchesGoldenFile('goldens/token_sheet_$name.png'),
      );
    });
  }
}
