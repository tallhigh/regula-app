import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:regula/core/app_locales.dart';
import 'package:regula/l10n/generated/app_localizations.dart';
import 'package:regula/ui/theme/regula_metrics.dart';
import 'package:regula/ui/theme/regula_theme.dart';

import '../../support/golden.dart';

/// Shows [child] between the screen edges, the way a screen does.
Future<void> pumpComponent(
  WidgetTester tester,
  Widget child, {
  Size size = goldenSize,
  Brightness brightness = Brightness.light,
  Locale locale = const Locale('tr'),
  double textScale = 1,
}) async {
  useGoldenDevice(tester, brightness: brightness, locale: locale);
  tester.view.physicalSize = size * goldenPixelRatio;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: RegulaTheme.light,
      darkTheme: RegulaTheme.dark,
      locale: locale,
      supportedLocales: AppLocales.supported,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      builder: (context, child) => Theme(
        data: RegulaTheme.localized(Theme.of(context), locale),
        child: child!,
      ),
      home: Scaffold(
        body: Padding(
          padding: const EdgeInsets.all(RegulaSpace.screen),
          child: Align(alignment: AlignmentDirectional.topStart, child: child),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  expect(tester.takeException(), isNull);
}
