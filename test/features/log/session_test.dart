import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:regula/app/routes.dart';
import 'package:regula/data/regula_database.dart';
import 'package:regula/features/log/log_screen.dart';
import 'package:regula/services/session/session.dart';
import 'package:regula/services/session/session_controller.dart';
import 'package:regula/ui/components/regula_tab_bar.dart';

import '../../services/key_vault/support.dart';
import '../../services/session/support.dart';
import '../onboarding/support.dart' hide tr;
import 'support.dart';

/// The whole app with the real session, vault, files and two diaries.
Future<WelcomeApp> _start(WidgetTester tester) async {
  final phone = TestPhone();
  File('${phone.root.path}/settings/onboarding')
    ..createSync(recursive: true)
    ..writeAsStringSync('done');
  await tester.runAsync(phone.launchWithTwoPins);
  return WelcomeApp.start(tester, phone);
}

extension on WelcomeApp {
  Future<void> unlock(String digits) async {
    await io(
      () => container
          .read(sessionControllerProvider.notifier)
          .unlockWithPin(pin(digits)),
    );
    await expectScreen(RegulaTabBar);
    await settle();
  }

  Future<void> openDay() async {
    unawaited(
      GoRouter.of(tester.element(find.byType(RegulaTabBar)))
          .push<void>(AppRoute.logOf(today)),
    );
    await settle();
    await until(
      () => find.text(tr.logNote).evaluate().isNotEmpty,
      'the record screen',
    );
  }

  /// The home button. The app locks at once, as it does by default.
  Future<void> leaveApp() async {
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    expect(container.read(sessionProvider), isA<SessionLocked>());
    for (final state in [
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await settle();
    expect(find.byType(LogScreen), findsNothing);
  }

  RegulaDatabase get open =>
      (container.read(sessionProvider) as SessionOpen).diary;

  Finder get note => find.byWidgetPredicate(
    (widget) => widget is TextField && (widget.maxLines ?? 0) != 1,
  );
}

void main() {
  const word = 'half a sentence';

  testWidgets('a lock keeps the draft in its own diary', (tester) async {
    final app = await _start(tester);
    await app.unlock(otherPin);
    final other = await app.io(() => dump(app.open));
    await app.leaveApp();

    await app.unlock(ownPin);
    await app.openDay();
    await tester.ensureVisible(app.note);
    await tester.enterText(app.note, word);
    // Right after the last letter: no time for the delay of the draft.
    await tester.pump();
    await app.leaveApp();

    await app.unlock(otherPin);
    await app.openDay();
    expect(find.text(tr.logDraftBack), findsNothing);
    expect(find.text(word), findsNothing);
    expect(await app.io(() => dump(app.open)), other);
    await app.leaveApp();

    await app.unlock(ownPin);
    expect(await app.io(() => app.open.readLastRecordedDay()), isNull);
    await app.openDay();
    expect(find.text(tr.logDraftBack), findsOneWidget);
    expect(find.text(word), findsOneWidget);
    await app.press(tr.save);
    await app.until(
      () => find.byType(LogScreen).evaluate().isEmpty,
      'saved and closed',
    );
    final stored = await app.io(() => dump(app.open));
    expect('${stored['day_logs']}', contains(word));
    expect('${stored['settings']}', isNot(contains('log_draft')));

    // Only the encrypted diaries hold files with something of the user in it.
    for (final file in app.phone.root.listSync(recursive: true)) {
      if (file is! File) continue;
      expect(file.path, isNot(contains('draft')));
      expect(
        String.fromCharCodes(file.readAsBytesSync()),
        isNot(contains(word)),
      );
    }
  });
}
