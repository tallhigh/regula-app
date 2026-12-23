import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:regula/app/routes.dart';

import '../support/golden.dart';
import '../support/overflow.dart';
import 'support.dart';

void main() {
  setUpAll(loadAppFonts);

  // The design is drawn for iOS.
  final ios = TargetPlatformVariant.only(TargetPlatform.iOS);
  const tr = Locale('tr', 'TR');

  for (final (name, route) in [
    // `Main.png` and `Dark-Home.png`, `Settings.png`, `Period-Edit.png`.
    ('today', AppRoute.today),
    ('settings', AppRoute.settings),
    ('period_edit', AppRoute.periodEdit),
  ]) {
    for (final (variant, brightness, locale, scale) in [
      ('light', Brightness.light, tr, 1.0),
      ('dark', Brightness.dark, tr, 1.0),
      ('light_rtl', Brightness.light, const Locale('ar'), 1.0),
      ('light_text_200', Brightness.light, tr, 2.0),
    ]) {
      testWidgets('$name golden: $variant', (tester) async {
        useGoldenDevice(tester, brightness: brightness, locale: locale);
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        // The status bar of the design.
        tester.view.padding = const FakeViewPadding(top: 46 * goldenPixelRatio);
        final app = await pumpNavigation(tester);
        app.session.open();
        await tester.pumpAndSettle();
        final path = locationOf(route);
        await (route.place == RoutePlace.covering
            ? app.push(path)
            : app.go(path));
        expect(tester.takeException(), isNull);
        expect(clippedTexts(tester), isEmpty);
        await expectLater(
          captureScreen(tester),
          matchesGoldenFile('goldens/${name}_$variant.png'),
        );
      }, variant: ios);
    }
  }
}
