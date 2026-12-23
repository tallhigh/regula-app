import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:regula/data/regula_database.dart';
import 'package:regula/domain/day.dart';
import 'package:regula/domain/label_catalog.dart';
import 'package:regula/services/onboarding/onboarding_store.dart';

import '../../support/golden.dart';
import '../../support/overflow.dart';
import 'support.dart';

/// What the design shows as chosen.
Future<void> _answers(RegulaDatabase diary) async {
  await diary.chooseWelcomeTopics({
    TrackingTopic.irregularCycle,
    TrackingTopic.pcos,
    TrackingTopic.migraine,
  });
  await diary.addPeriod(Day(2026, 11, 24), Day(2026, 11, 24));
}

void main() {
  setUpAll(loadAppFonts);

  // The design is drawn for iOS.
  final ios = TargetPlatformVariant.only(TargetPlatform.iOS);
  const tr = Locale('tr', 'TR');

  Future<void> open(
    WidgetTester tester,
    OnboardingProgress step, {
    Brightness brightness = Brightness.light,
    Locale locale = tr,
    double scale = 1,
  }) async {
    useGoldenDevice(tester, brightness: brightness, locale: locale);
    tester.platformDispatcher.textScaleFactorTestValue = scale;
    // The status bar of the design.
    tester.view.padding = const FakeViewPadding(top: 46 * goldenPixelRatio);
    await pumpStep(tester, step, prepare: _answers);
    expect(clippedTexts(tester), isEmpty);
  }

  Future<void> expectGolden(WidgetTester tester, String name) => expectLater(
    captureScreen(tester),
    matchesGoldenFile('goldens/$name.png'),
  );

  for (final (i, step) in [
    OnboardingProgress.intro,
    OnboardingProgress.topics,
    OnboardingProgress.lastPeriod,
    OnboardingProgress.lock,
  ].indexed) {
    for (final (variant, brightness, locale, scale) in [
      ('light', Brightness.light, tr, 1.0),
      ('dark', Brightness.dark, tr, 1.0),
      ('light_rtl', Brightness.light, const Locale('ar'), 1.0),
      ('light_text_200', Brightness.light, tr, 2.0),
    ]) {
      final name = 'welcome_${i + 1}_$variant';
      testWidgets('$name golden', (tester) async {
        await open(
          tester,
          step,
          brightness: brightness,
          locale: locale,
          scale: scale,
        );
        await expectGolden(tester, name);
      }, variant: ios);
    }
  }

  for (final brightness in Brightness.values) {
    testWidgets('PIN golden: ${brightness.name}', (tester) async {
      await open(tester, OnboardingProgress.lock, brightness: brightness);
      await tester.tap(find.text('PIN oluştur'));
      await tester.pumpAndSettle();
      await tapDigits(tester, '12');
      await tester.pumpAndSettle();
      await expectGolden(tester, 'pin_enter_${brightness.name}');
      await tapDigits(tester, '34');
      await tester.tap(find.text('Devam'));
      await tester.pumpAndSettle();
      await expectGolden(tester, 'pin_easy_${brightness.name}');
    }, variant: ios);
  }
}
