import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:regula/domain/day.dart';
import 'package:regula/domain/records.dart';
import 'package:regula/features/lock/lock_screen.dart';
import 'package:regula/services/session/session.dart';
import 'package:regula/ui/components/regula_button.dart';
import 'package:regula/ui/components/regula_icon_button.dart';

import '../../services/session/support.dart';
import '../lock/support.dart';
import '../onboarding/support.dart' show WelcomeApp, tr;

/// Everything below the folder of the app.
Map<String, Uint8List> _files(TestPhone phone) => {
  for (final entry in phone.root.listSync(recursive: true))
    if (entry is File)
      entry.path.substring(phone.root.path.length + 1): entry.readAsBytesSync(),
};

/// Whether a piece of [old] is anywhere in [bytes]. Encrypted pieces are found
/// by chance practically never.
bool _holdsPieceOf(Uint8List old, Uint8List bytes) {
  const length = 32;
  final text = String.fromCharCodes(bytes);
  for (var at = 0; at + length <= old.length; at += 512) {
    final piece = old.sublist(at, at + length);
    if (piece.toSet().length < 8) continue;
    if (text.contains(String.fromCharCodes(piece))) return true;
  }
  return false;
}

void main() {
  // All rows at once: the tree leaves out what is scrolled away.
  void showAll(WidgetTester tester) {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(400, 3000);
    addTearDown(tester.view.reset);
  }

  List<String> seen(WidgetTester tester) => [
    ...settingsTexts(tester),
    ...settingsNodes(tester),
  ];

  final delete = find.widgetWithText(RegulaButton, tr.deleteAllConfirm);
  bool canDelete(WidgetTester tester) =>
      tester.widget<RegulaButton>(delete).onPressed != null;

  Future<void> openDelete(WidgetTester tester, WelcomeApp app) async {
    await app.openPrivacy();
    await app.press(tr.screenDeleteAll);
    await app.until(
      () => find.textContaining('Günlüğündeki').evaluate().isNotEmpty,
      'the numbers',
    );
  }

  Future<void> confirm(WidgetTester tester) async {
    await tester.enterText(find.byType(TextField), 'sil');
    await tester.pumpAndSettle();
    expect(canDelete(tester), isTrue);
    await tester.tap(delete);
    await tester.pump();
  }

  bool isOpen(WelcomeApp app) =>
      app.container.read(sessionProvider) is SessionOpen;

  testWidgets('the privacy screens are the same in both diaries', (
    tester,
  ) async {
    showAll(tester);
    final handle = tester.ensureSemantics();
    final app = await startWithTwoPins(tester);
    final screens = <String, List<List<String>>>{};
    for (final digits in [ownPin, otherPin]) {
      final found = screens[digits] = [];
      await app.unlock(digits);
      // As much in each, so that also the numbers have to be the same.
      await app.io(() => writeEverything(app.diary, digits));
      await app.openPrivacy();
      found.add(seen(tester));
      await app.press(tr.screenLockTimeout);
      await app.settle();
      found.add(seen(tester));
      await app.tap(find.byType(RegulaIconButton).last);
      await app.press(tr.screenDeleteAll);
      await app.until(
        () => find.textContaining('Günlüğündeki').evaluate().isNotEmpty,
        'the numbers',
      );
      found.add(seen(tester));
      await tester.enterText(find.byType(TextField), 'sil');
      await tester.pumpAndSettle();
      found.add(seen(tester));
      await app.lockNow();
    }
    expect(screens[otherPin], screens[ownPin]);

    // The comparison does see the rows.
    for (final title in [
      tr.screenAppLock,
      tr.screenOtherPin,
      tr.screenDeleteAll,
    ]) {
      expect(
        screens[ownPin]!.first,
        contains(allOf(startsWith('node $title'), contains('tap'))),
      );
    }
    handle.dispose();
  });

  testWidgets('each diary counts only itself', (tester) async {
    showAll(tester);
    final app = await startWithTwoPins(tester);
    await app.unlock(ownPin);
    await app.io(() async {
      await app.diary.addPeriod(Day(2026, 8, 1), Day(2026, 8, 4));
      await app.diary.addPeriod(Day(2026, 9, 1), Day(2026, 9, 4));
      for (var i = 0; i < 5; i++) {
        await app.diary.saveDayLog(DayLog(day: Day(2026, 10, 1 + i), mood: 3));
      }
    });
    await openDelete(tester, app);
    expect(
      find.textContaining('Günlüğündeki 2 regl kaydı, 5 günlük giriş,'),
      findsOneWidget,
    );
    await app.lockNow();
    await app.unlock(otherPin);
    await openDelete(tester, app);
    expect(find.textContaining('Günlüğündeki etiketlerin'), findsOneWidget);
    await app.lockNow();
    await app.unlock(otherPin);
    await app.io(
      () => app.diary.saveDayLog(DayLog(day: Day(2026, 7, 1), mood: 3)),
    );
    await openDelete(tester, app);
    expect(find.textContaining('Günlüğündeki 1 günlük giriş,'), findsOneWidget);
  });

  for (final digits in [ownPin, otherPin]) {
    final name = digits == ownPin ? 'first' : 'other';

    testWidgets('deleted from the screen, nothing old is left, $name diary', (
      tester,
    ) async {
      showAll(tester);
      final app = await startWithTwoPins(tester);
      for (final each in [digits == ownPin ? otherPin : ownPin, digits]) {
        await app.unlock(each);
        await app.io(() => writeEverything(app.diary, 'secret'));
        if (each != digits) await app.lockNow();
      }
      final slot = app.phone.openings.last.$1;
      final gone = [slot, if (digits == ownPin) 1 - slot];
      await openDelete(tester, app);
      final before = _files(app.phone);
      final old = [
        for (final s in gone)
          for (final end in ['db', 'key']) before['diary/$s.$end']!,
      ];
      // The search does find them while they are there.
      for (final bytes in old) {
        expect(
          before.values.where((file) => _holdsPieceOf(bytes, file)),
          isNotEmpty,
        );
      }

      await confirm(tester);
      await app.until(() => isOpen(app), 'the empty diary');
      await app.settle();
      expect(find.text(tr.diaryNowEmpty), findsOneWidget);
      await app.until(
        () => find.text(tr.todayEmptyTitle).evaluate().isNotEmpty,
        'an empty Today',
      );
      expect(app.path, '/');
      expect(app.phone.diaryFiles, bothDiaries);
      final after = _files(app.phone);
      expect(
        after.keys.where(
          (path) =>
              RegExp(r'(-wal|-shm|-journal|\.new|erasing)$').hasMatch(path),
        ),
        isEmpty,
      );
      for (final MapEntry(key: path, value: file) in after.entries) {
        for (final bytes in old) {
          expect(_holdsPieceOf(bytes, file), isFalse, reason: path);
        }
      }
      expect(
        '${await app.io(() => dump(app.diary))}',
        isNot(contains('secret')),
      );

      // The PIN is still the same, and the message was for that opening.
      await app.lockNow();
      await app.unlock(digits);
      expect(find.text(tr.diaryNowEmpty), findsNothing);
      await app.lockNow();
      await app.unlock(digits == ownPin ? otherPin : ownPin);
      expect(find.text(tr.diaryNowEmpty), findsNothing);
      expect(
        '${await app.io(() => dump(app.diary))}'.contains('secret'),
        digits == otherPin,
      );
    });

    testWidgets('stopped while it deletes, finished next time, $name diary', (
      tester,
    ) async {
      showAll(tester);
      final app = await startWithTwoPins(tester);
      await app.unlock(digits);
      await app.io(() => writeEverything(app.diary, 'secret'));
      await openDelete(tester, app);
      TestPhone? stopped;
      app.phone.whileOpening = () => stopped ??= TestPhone.stopped(app.phone);
      await confirm(tester);
      await app.until(() => isOpen(app), 'the empty diary');
      app.phone.whileOpening = null;
      expect(stopped!.diaryFiles, contains('erasing'));

      final again = await WelcomeApp.start(tester, stopped!);
      expect(find.byType(LockScreen), findsOneWidget);
      await again.unlock(digits);
      expect(
        '${await again.io(() => dump(again.diary))}',
        isNot(contains('secret')),
      );
      expect(again.phone.diaryFiles, bothDiaries);
    });
  }

  testWidgets('starting over from the lock screen is the same for both PINs', (
    tester,
  ) async {
    showAll(tester);
    final app = await startWithTwoPins(tester);
    final screens = <String, List<List<String>>>{};
    for (final digits in [ownPin, otherPin]) {
      final found = screens[digits] = [];
      await app.unlock(digits);
      await app.lockNow();
      await app.settle();
      app.phone.database(app.phone.openings.last.$1).deleteSync();
      await app.enter(digits);
      await app.until(
        () => find.text(tr.startOverTitle).evaluate().isNotEmpty,
        'the page',
      );
      found.add(textsOn(tester));
      await app.press(tr.startOver);
      found.add(textsOn(tester));
      await app.press(tr.startOverConfirm);
      found.add(textsOn(tester));
      await app.enter(digits);
      await app.until(() => isOpen(app), 'the empty diary');
      await app.settle();
      expect(find.text(tr.diaryNowEmpty), findsOneWidget);
      found.add(textsOn(tester));
      await app.lockNow();
    }
    expect(screens[otherPin], screens[ownPin]);
  });
}
