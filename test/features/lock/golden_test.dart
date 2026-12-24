import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:regula/features/lock/broken_change.dart';
import 'package:regula/features/lock/lock_screen.dart';
import 'package:regula/features/settings/settings_screen.dart';
import 'package:regula/l10n/generated/app_localizations.dart';
import 'package:regula/services/session/session.dart';
import 'package:regula/ui/components/list_group.dart';

import '../../support/golden.dart';
import '../../support/overflow.dart';
import '../onboarding/support.dart' show tapDigits;
import 'support.dart';

void main() {
  setUpAll(loadAppFonts);

  // The design is drawn for iOS.
  final ios = TargetPlatformVariant.only(TargetPlatform.iOS);
  const tr = Locale('tr', 'TR');

  Future<void> openRow(
    WidgetTester tester,
    List<String> Function(AppLocalizations l10n) titles,
  ) async {
    final shown = titles(
      AppLocalizations.of(tester.element(find.byType(SettingsScreen))),
    );
    final row = find.byWidgetPredicate(
      (widget) => widget is RegulaListRow && shown.contains(widget.title),
    );
    await tester.ensureVisible(row);
    await tester.pumpAndSettle();
    await tester.tap(row);
    await tester.pumpAndSettle();
  }

  List<String> firstPin(AppLocalizations l10n) => [l10n.pinSet, l10n.pinChange];
  List<String> otherPin(AppLocalizations l10n) => [l10n.screenOtherPin];

  Future<void> confirm(WidgetTester tester, String digits) async {
    // The digits of Arabic look different, their order is the same.
    await tapDigits(tester, digits);
    await tester.tap(confirmKey);
    await tester.pumpAndSettle();
  }

  final screens = <String, Future<void> Function(WidgetTester tester)>{
    'lock': (tester) async {
      await pumpScripted(tester, ScriptedSession(open: false));
      await tapDigits(tester, '12');
    },
    'lock_confirm': (tester) async {
      await pumpScripted(tester, ScriptedSession(open: false));
      await tapDigits(tester, '12345');
    },
    'lock_error': (tester) async {
      await pumpScripted(
        tester,
        ScriptedSession(open: false)..face = BiometricOutcome.lockedOut,
      );
    },
    'lock_change_broken': (tester) async {
      await pumpScripted(tester, ScriptedSession(open: false));
      ProviderScope.containerOf(tester.element(find.byType(LockScreen)))
          .read(brokenChangeProvider.notifier)
          .happened();
      await tester.pumpAndSettle();
    },
    'lock_wait': (tester) async {
      await pumpScripted(
        tester,
        ScriptedSession(open: false)..left = const Duration(seconds: 272),
      );
    },
    'decoy': (tester) async {
      await pumpScripted(tester, ScriptedSession(open: true));
      await openRow(tester, otherPin);
    },
    'decoy_needs_pin': (tester) async {
      await pumpScripted(
        tester,
        ScriptedSession(open: true)
          ..pinSet = false
          ..biometrics = BiometricState.available,
      );
      await openRow(tester, otherPin);
    },
    'first_pin': (tester) async {
      await pumpScripted(
        tester,
        ScriptedSession(open: true)
          ..pinSet = false
          ..biometrics = BiometricState.available,
      );
      await openRow(tester, firstPin);
    },
    'change_pin': (tester) async {
      await pumpScripted(tester, ScriptedSession(open: true));
      await openRow(tester, firstPin);
    },
  };

  for (final MapEntry(key: name, value: show) in screens.entries) {
    for (final (variant, brightness, locale, scale) in [
      ('light', Brightness.light, tr, 1.0),
      ('dark', Brightness.dark, tr, 1.0),
      // Hebrew writes the digits of the pad as they are found here.
      ('light_rtl', Brightness.light, const Locale('he'), 1.0),
      ('light_text_200', Brightness.light, tr, 2.0),
    ]) {
      testWidgets('${name}_$variant golden', (tester) async {
        useGoldenDevice(tester, brightness: brightness, locale: locale);
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        // The status bar of the design.
        tester.view.padding = const FakeViewPadding(top: 46 * goldenPixelRatio);
        await show(tester);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(clippedTexts(tester), isEmpty);
        await expectLater(
          captureScreen(tester),
          matchesGoldenFile('goldens/${name}_$variant.png'),
        );
      }, variant: ios);
    }
  }

  for (final brightness in Brightness.values) {
    testWidgets('setup steps golden: ${brightness.name}', (tester) async {
      useGoldenDevice(tester, brightness: brightness);
      tester.view.padding = const FakeViewPadding(top: 46 * goldenPixelRatio);
      Future<void> golden(String name) => expectLater(
        captureScreen(tester),
        matchesGoldenFile('goldens/${name}_${brightness.name}.png'),
      );
      final session = ScriptedSession(open: true)
        ..change = const ChangeNotAccepted(Duration.zero);
      await pumpScripted(tester, session);
      await openRow(tester, otherPin);
      await tester.tap(find.text('Sahte PIN belirle'));
      await tester.pumpAndSettle();
      await confirm(tester, '1234');
      await golden('setup_easy');
      await tester.tap(find.text('Yine de kullan'));
      await tester.pumpAndSettle();
      await confirm(tester, '1234');
      await golden('setup_refused');
      session.change = const ChangeDone();
      await confirm(tester, '4829');
      await confirm(tester, '4829');
      await golden('setup_done');
    }, variant: ios);
  }

  testWidgets('nothing is cut off at 320x568', (tester) async {
    for (final scale in [1.0, 2.0]) {
      for (final locale in const [tr, Locale('en'), Locale('he')]) {
        for (final MapEntry(key: name, value: show) in screens.entries) {
          useGoldenDevice(tester, locale: locale);
          tester.view.physicalSize = const Size(320, 568) * goldenPixelRatio;
          tester.platformDispatcher.textScaleFactorTestValue = scale;
          await show(tester);
          final where = '$name $scale $locale';
          expect(tester.takeException(), isNull, reason: where);
          expect(clippedTexts(tester), isEmpty, reason: where);
          await tester.pumpWidget(const SizedBox());
        }
      }
    }
  });

  testWidgets('the whole pad is visible at 320x568', (tester) async {
    useGoldenDevice(tester);
    tester.view
      ..physicalSize = const Size(320, 568) * goldenPixelRatio
      ..padding = const FakeViewPadding(top: 20 * goldenPixelRatio);
    await pumpScripted(tester, ScriptedSession(open: false));
    await tester.pumpAndSettle();
    expect(tester.getBottomLeft(find.text('0')).dy, lessThan(568));
  }, variant: ios);
}
