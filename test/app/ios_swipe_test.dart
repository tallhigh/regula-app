/// The swipe from the edge on iOS. Alone in its file: the theme keeps the
/// platform on which it was first built, and the page transition follows it.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:regula/app/routes.dart';
import 'package:regula/features/lock/lock_screen.dart';
import 'package:regula/features/log/log_screen.dart';
import 'package:regula/features/privacy/privacy_screen.dart';
import 'package:regula/features/settings/settings_screen.dart';
import 'package:regula/ui/components/placeholder_screen.dart';

import 'support.dart';

final _anyScreen = find.byType(PlaceholderScreen, skipOffstage: false);

void main() {
  final ios = TargetPlatformVariant.only(TargetPlatform.iOS);

  testWidgets('leaves a pushed screen, not a tab', (tester) async {
    final app = await pumpNavigation(tester);
    app.session.open();
    await tester.pumpAndSettle();
    await app.tab(4);
    await app.push(AppRoute.privacy.path);
    await app.push('/log/2026-12-22');
    await _swipe(tester);
    expect(find.byType(LogScreen), findsNothing);
    expect(find.byType(PrivacyScreen), findsOneWidget);
    await _swipe(tester);
    expect(find.byType(SettingsScreen), findsOneWidget);
    await _swipe(tester);
    expect(find.byType(SettingsScreen), findsOneWidget);
    expect(app.selectedTab, 4);
  }, variant: ios);

  testWidgets('starts at the other edge from right to left', (tester) async {
    tester.platformDispatcher.localesTestValue = const [Locale('ar')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    final app = await pumpNavigation(tester);
    app.session.open();
    await tester.pumpAndSettle();
    await app.go(AppRoute.privacy.path);
    await _swipe(tester);
    expect(find.byType(PrivacyScreen), findsOneWidget);
    await _swipe(tester, fromRight: true);
    expect(find.byType(SettingsScreen), findsOneWidget);
  }, variant: ios);
  testWidgets('does nothing on the lock screen', (tester) async {
    final app = await pumpNavigation(tester);
    app.session.open();
    await tester.pumpAndSettle();
    await app.push('/log/2026-12-22');
    app.session.lock();
    await tester.pumpAndSettle();
    await _swipe(tester);
    expect(find.byType(LockScreen), findsOneWidget);
    expect(_anyScreen, findsNothing);
  }, variant: ios);
}

/// Drags from the edge across the screen, as iOS does to go back.
Future<void> _swipe(WidgetTester tester, {bool fromRight = false}) async {
  expect(
    Theme.of(tester.element(find.byType(Navigator).first)).platform,
    TargetPlatform.iOS,
  );
  final width = tester.view.physicalSize.width / tester.view.devicePixelRatio;
  final gesture = await tester.startGesture(
    Offset(fromRight ? width - 5 : 5, 300),
  );
  for (var i = 0; i < 10; i++) {
    await gesture.moveBy(Offset((fromRight ? -1 : 1) * width * 0.07, 0));
    await tester.pump(const Duration(milliseconds: 16));
  }
  await gesture.up();
  await tester.pumpAndSettle();
}
