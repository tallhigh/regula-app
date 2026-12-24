import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:regula/app/routes.dart';
import 'package:regula/features/lock/lock_screen.dart';
import 'package:regula/l10n/generated/app_localizations.dart';
import 'package:regula/services/session/session.dart';

import '../../support/golden.dart';
import '../../support/overflow.dart';
import '../lock/support.dart' show pumpScripted;
import '../onboarding/support.dart' show tapDigits;
import 'support.dart';

Future<PrivacyApp> _delete(WidgetTester tester, String word) async {
  final app = await pumpPrivacy(
    tester,
    route: AppRoute.deleteAll,
    prepare: addDeleteDesign,
  );
  if (word.isEmpty) return app;
  await tester.enterText(find.byType(TextField), word);
  await tester.pumpAndSettle();
  return app;
}

Future<void> _lost(WidgetTester tester) async {
  await pumpScripted(
    tester,
    ScriptedSession(open: false)
      ..biometrics = BiometricState.available
      ..unlock = const UnlockFailed(SessionProblem.damaged),
  );
  await tapDigits(tester, '4829');
  final l10n = AppLocalizations.of(tester.element(find.byType(LockScreen)));
  await tester.tap(find.bySemanticsLabel(l10n.lockConfirm));
  await tester.pumpAndSettle();
}

/// The red button at the end, whatever the language.
Future<void> _pressLast(WidgetTester tester) async {
  final button = find.byType(TextButton).last;
  await tester.ensureVisible(button);
  await tester.pumpAndSettle();
  await tester.tap(button);
  await tester.pumpAndSettle();
}

final _states = <String, Future<void> Function(WidgetTester tester)>{
  'privacy': pumpPrivacy,
  'lock_timeout': (tester) => pumpPrivacy(tester, route: AppRoute.lockTimeout),
  'delete_empty': (tester) => _delete(tester, ''),
  'delete_wrong': (tester) async {
    await _delete(tester, 'evet');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
  },
  // `Delete-All.png`.
  'delete_right': (tester) async {
    final word = switch (tester.platformDispatcher.locale.languageCode) {
      'tr' => 'SİL',
      _ => 'DELETE',
    };
    await _delete(tester, word);
  },
  'delete_failed': (tester) async {
    final app = await _delete(tester, 'SİL');
    if (tester.platformDispatcher.locale.languageCode != 'tr') return;
    await app.press(tr.deleteAllConfirm);
  },
  'delete_running': (tester) async {
    final app = await _delete(tester, 'SİL');
    app.session.become(const SessionErasing());
    await tester.pumpAndSettle();
  },
  'now_empty': (tester) async {
    final app = await _delete(tester, '');
    app.session.become(SessionOpen(CountedDiary(), afterErasing: true));
    await tester.pumpAndSettle();
  },
  'start_over': _lost,
  'start_over_question': (tester) async {
    await _lost(tester);
    await _pressLast(tester);
  },
  'start_over_pin': (tester) async {
    await _lost(tester);
    await _pressLast(tester);
    // Above `Vazgeç`.
    final buttons = find.byType(TextButton);
    await tester.ensureVisible(buttons.at(buttons.evaluate().length - 2));
    await tester.pumpAndSettle();
    await tester.tap(buttons.at(buttons.evaluate().length - 2));
    await tester.pumpAndSettle();
    await tapDigits(tester, '48');
  },
};

void main() {
  setUpAll(loadAppFonts);

  // The design is drawn for iOS.
  final ios = TargetPlatformVariant.only(TargetPlatform.iOS);

  Future<void> expectGolden(WidgetTester tester, String name) async {
    expect(tester.takeException(), isNull);
    expect(clippedTexts(tester), isEmpty);
    await expectLater(
      captureScreen(tester),
      matchesGoldenFile('goldens/$name.png'),
    );
  }

  // The whole screen at once, as the design shows it.
  for (final brightness in Brightness.values) {
    testWidgets('design golden: ${brightness.name}', (tester) async {
      useDesignDevice(tester, brightness: brightness);
      tester.view.physicalSize = const Size(390, 950) * goldenPixelRatio;
      await pumpPrivacy(tester);
      await expectGolden(tester, 'design_${brightness.name}');
    }, variant: ios);
  }

  for (final (variant, brightness, locale, scale, small) in [
    ('light', Brightness.light, const Locale('tr', 'TR'), 1.0, false),
    ('dark', Brightness.dark, const Locale('tr', 'TR'), 1.0, false),
    // Hebrew writes the digits of the pad as they are found here.
    ('light_rtl', Brightness.light, const Locale('he'), 1.0, false),
    ('light_text_200', Brightness.light, const Locale('tr', 'TR'), 2.0, false),
    ('small', Brightness.light, const Locale('tr', 'TR'), 1.0, true),
    ('small_text_200', Brightness.light, const Locale('tr', 'TR'), 2.0, true),
  ]) {
    for (final MapEntry(key: name, value: show) in _states.entries) {
      testWidgets('$name golden: $variant', (tester) async {
        useDesignDevice(
          tester,
          brightness: brightness,
          locale: locale,
          scale: scale,
        );
        if (small) {
          tester.view
            ..physicalSize = const Size(320, 568) * goldenPixelRatio
            ..padding = FakeViewPadding.zero;
        }
        await show(tester);
        await expectGolden(tester, '${name}_$variant');
        final long = name == 'privacy' || name.startsWith('delete');
        if (long && name != 'delete_running' && (small || scale == 2)) {
          await tester.drag(
            find.byType(SingleChildScrollView).last,
            const Offset(0, -9000),
          );
          await tester.pumpAndSettle();
          await expectGolden(tester, '${name}_${variant}_end');
        }
      }, variant: ios);
    }
  }
}
