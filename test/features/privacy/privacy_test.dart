import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:regula/app/router.dart';
import 'package:regula/app/routes.dart';
import 'package:regula/domain/day.dart';
import 'package:regula/domain/records.dart';
import 'package:regula/features/backup/backup_screen.dart';
import 'package:regula/features/lock/lock_screen.dart';
import 'package:regula/features/lock/waiting_screen.dart';
import 'package:regula/features/privacy/delete_all_screen.dart';
import 'package:regula/features/privacy/privacy_screen.dart';
import 'package:regula/services/notifications/reminders.dart';
import 'package:regula/services/session/session.dart';
import 'package:regula/ui/components/list_group.dart';
import 'package:regula/ui/components/regula_button.dart';

import 'support.dart';

RegulaListRow _row(WidgetTester tester, String title) =>
    tester.widget(find.widgetWithText(RegulaListRow, title));

final _word = find.byType(TextField);

RegulaButton _deleteButton(WidgetTester tester) =>
    tester.widget(find.widgetWithText(RegulaButton, tr.deleteAllConfirm));

void main() {
  group('the privacy screen', () {
    testWidgets('has these rows, and each one opens its screen', (
      tester,
    ) async {
      final app = await pumpPrivacy(tester);
      expect(
        [
          for (final row in tester.widgetList<RegulaListRow>(
            find.byType(RegulaListRow),
          ))
            row.title,
        ],
        [
          tr.screenAppLock,
          tr.screenOtherPin,
          tr.screenLockTimeout,
          tr.screenBackup,
          tr.screenRestore,
          tr.screenCsvExport,
          tr.screenDeleteAll,
        ],
      );
      final router = app.container.read(routerProvider);
      for (final (title, route) in [
        (tr.screenAppLock, AppRoute.appLock),
        (tr.screenOtherPin, AppRoute.otherPin),
        (tr.screenLockTimeout, AppRoute.lockTimeout),
        (tr.screenBackup, AppRoute.backup),
        (tr.screenRestore, AppRoute.restore),
        (tr.screenCsvExport, AppRoute.csvExport),
        (tr.screenDeleteAll, AppRoute.deleteAll),
      ]) {
        // Two taps open one screen.
        final row = find.text(title);
        await tester.ensureVisible(row);
        await tester.pumpAndSettle();
        await tester.tap(row);
        await tester.tap(row, warnIfMissed: false);
        await tester.pumpAndSettle();
        expect(router.state.uri.path, route.path);
        router.pop();
        await tester.pumpAndSettle();
        expect(find.byType(PrivacyScreen), findsOneWidget, reason: title);
      }
    });

    testWidgets('each zero is read as a whole', (tester) async {
      final handle = tester.ensureSemantics();
      await pumpPrivacy(tester);
      for (final text in ['0 hesap', '0 reklam', '0 izleyici kod']) {
        expect(find.bySemanticsLabel(text), findsOneWidget);
      }
      expect(find.bySemanticsLabel('0'), findsNothing);
      handle.dispose();
    });

    for (final (name, change, platform, value, subtitle)
        in <
          (
            String,
            void Function(ScriptedSession),
            TargetPlatform,
            String?,
            String?,
          )
        >[
          (
            'Face ID',
            (s) {},
            TargetPlatform.iOS,
            tr.settingOn,
            'PIN ve Face ID',
          ),
          (
            'biometrics on Android',
            (s) {},
            TargetPlatform.android,
            tr.settingOn,
            'PIN, parmak izi veya yüz',
          ),
          (
            'only a PIN',
            (s) => s.biometrics = BiometricState.available,
            TargetPlatform.iOS,
            tr.settingOn,
            'PIN',
          ),
          (
            'no PIN',
            (s) => s
              ..pinSet = false
              ..biometrics = BiometricState.available,
            TargetPlatform.iOS,
            tr.settingOff,
            null,
          ),
        ]) {
      testWidgets('says how the lock opens: $name', (tester) async {
        await pumpPrivacy(tester, change: (_, session) => change(session));
        final row = _row(tester, tr.screenAppLock);
        expect((row.value, row.subtitle), (value, subtitle));
      }, variant: TargetPlatformVariant.only(platform));
    }

    testWidgets('never says whether there is a second PIN', (tester) async {
      final seen = <List<String>>[];
      for (final other in [false, true]) {
        await pumpPrivacy(
          tester,
          change: (_, session) => session.other = other,
        );
        final row = _row(tester, tr.screenOtherPin);
        expect((row.value, row.subtitle), (null, null));
        seen.add(textsOn(tester));
        await tester.pumpWidget(const SizedBox());
      }
      expect(seen.last, seen.first);
    });

    testWidgets('reads the lock again after a change', (tester) async {
      final app = await pumpPrivacy(
        tester,
        change: (_, session) => session
          ..pinSet = false
          ..biometrics = BiometricState.available,
      );
      await app.press(tr.screenAppLock);
      app.session.pinSet = true;
      Navigator.pop(tester.element(find.byType(Scaffold).last));
      await tester.pumpAndSettle();
      expect(_row(tester, tr.screenAppLock).value, tr.settingOn);
    });
  });

  testWidgets('the lock time says so when it cannot be stored', (tester) async {
    // The session of this test has given it no folder.
    final app = await pumpPrivacy(tester, route: AppRoute.lockTimeout);
    for (final text in ['Hemen', '1 dakika', '5 dakika']) {
      expect(find.text(text), findsOneWidget);
    }
    await app.press('1 dakika');
    expect(find.text(tr.saveFailed), findsOneWidget);
    expect(app.container.read(lockTimeoutProvider), LockTimeout.immediately);
  });

  group('delete all data', () {
    Future<PrivacyApp> open(
      WidgetTester tester, {
      void Function(CountedDiary diary, ScriptedSession session)? change,
      DailyReminder reminder = const DailyReminder(),
      bool design = true,
    }) => pumpPrivacy(
      tester,
      route: AppRoute.deleteAll,
      prepare: design ? addDeleteDesign : null,
      change: change,
      reminder: reminder,
    );

    testWidgets('counts what is in the diary', (tester) async {
      await open(tester);
      expect(
        find.text(
          'Günlüğündeki 7 regl kaydı, 164 günlük giriş, etiketlerin ve '
          "şifreleme anahtarı silinir. PIN'in değişmez.",
        ),
        findsOneWidget,
      );
      expect(find.text(tr.deleteAllBackupsTitle), findsOneWidget);
      expect(find.text(tr.deleteAllPlanTitle), findsOneWidget);
    });

    testWidgets('leaves out what is not there', (tester) async {
      await open(tester, design: false);
      expect(
        find.text(
          'Günlüğündeki etiketlerin ve şifreleme anahtarı silinir. '
          "PIN'in değişmez.",
        ),
        findsOneWidget,
      );
    });

    testWidgets('speaks of the reminder and the PIN only if there are some', (
      tester,
    ) async {
      await open(
        tester,
        design: false,
        change: (_, session) => session.pinSet = false,
        reminder: const DailyReminder(on: true),
      );
      expect(
        find.text(
          'Günlüğündeki etiketlerin ve şifreleme anahtarı silinir. '
          'Günlük hatırlatma kapanır.',
        ),
        findsOneWidget,
      );
    });

    for (final (platform, text) in [
      (TargetPlatform.iOS, tr.deleteAllPlanAppStore),
      (TargetPlatform.android, tr.deleteAllPlanGooglePlay),
    ]) {
      testWidgets('names the store of the phone', (tester) async {
        await open(tester);
        expect(find.text(text), findsOneWidget);
      }, variant: TargetPlatformVariant.only(platform));
    }

    testWidgets('a diary that cannot be read can be deleted', (tester) async {
      final app = await open(
        tester,
        change: (diary, _) => diary.countBroken = true,
      );
      expect(find.textContaining(tr.deleteAllBodyUncounted), findsOneWidget);
      await tester.enterText(_word, 'SİL');
      await app.press(tr.deleteAllConfirm);
      expect(app.session.erasures, 1);
    });

    testWidgets('nothing can be deleted before the numbers are there', (
      tester,
    ) async {
      final gate = Completer<void>();
      final app = await open(
        tester,
        change: (diary, _) => diary.countGate = gate,
      );
      await tester.enterText(_word, 'SİL');
      await tester.pumpAndSettle();
      expect(_deleteButton(tester).onPressed, isNull);
      gate.complete();
      await tester.pumpAndSettle();
      expect(_deleteButton(tester).onPressed, isNotNull);
      expect(app.session.erasures, 0);
    });

    testWidgets('takes the word, nothing else', (tester) async {
      final app = await open(tester);
      expect(_deleteButton(tester).onPressed, isNull);
      for (final (typed, enabled) in [
        ('S', false),
        ('silme', false),
        ('DELETE', false),
        ('sil', true),
        ('', false),
        ('SİL ', true),
      ]) {
        await tester.enterText(_word, typed);
        await tester.pumpAndSettle();
        expect(
          _deleteButton(tester).onPressed,
          enabled ? isNotNull : isNull,
          reason: typed,
        );
      }
      // The key of the keyboard does not delete.
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(find.text(tr.deleteAllWordWrong('SİL')), findsNothing);
      expect(app.session.erasures, 0);
      expect(find.byType(DeleteAllScreen), findsOneWidget);
    });

    testWidgets('names the word again after a wrong one', (tester) async {
      await open(tester);
      await tester.enterText(_word, 'silme');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(find.text(tr.deleteAllWordWrong('SİL')), findsOneWidget);
      await tester.enterText(_word, 'si');
      await tester.pumpAndSettle();
      expect(find.text(tr.deleteAllWordWrong('SİL')), findsNothing);
    });

    testWidgets('the keyboard corrects, suggests and learns nothing', (
      tester,
    ) async {
      await open(tester);
      await tester.showKeyboard(_word);
      final sent = tester.testTextInput.setClientArgs!;
      expect(sent['autocorrect'], isFalse);
      expect(sent['enableSuggestions'], isFalse);
      expect(sent['enableIMEPersonalizedLearning'], isFalse);
      expect(sent['textCapitalization'], 'TextCapitalization.characters');
    });

    testWidgets('two taps delete once, then nothing old is shown', (
      tester,
    ) async {
      final app = await open(tester);
      final finish = Completer<bool>();
      app.session.erase = () {
        app.session.become(const SessionErasing());
        return finish.future;
      };
      await tester.enterText(_word, 'SİL');
      await tester.pumpAndSettle();
      final button = find.text(tr.deleteAllConfirm);
      await tester.tap(button);
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(app.session.erasures, 1);
      expect(find.byType(WaitingScreen), findsOneWidget);
      expect(find.byType(DeleteAllScreen, skipOffstage: false), findsNothing);

      final empty = CountedDiary();
      app.session.become(SessionOpen(empty, afterErasing: true));
      finish.complete(true);
      await tester.pumpAndSettle();
      expect(find.text(tr.diaryNowEmpty), findsOneWidget);
      expect(find.text(tr.todayEmptyTitle), findsOneWidget);
      expect(app.container.read(routerProvider).state.uri.path, '/');
      expect(app.container.read(routerProvider).canPop(), isFalse);

      // Closed, and gone after the next opening.
      await tester.tap(find.bySemanticsLabel(tr.close));
      await tester.pumpAndSettle();
      expect(find.text(tr.diaryNowEmpty), findsNothing);
      app.session.become(SessionOpen(CountedDiary()));
      await tester.pumpAndSettle();
      expect(find.text(tr.diaryNowEmpty), findsNothing);
    });

    testWidgets('two taps while the answer is awaited delete once', (
      tester,
    ) async {
      final app = await open(tester);
      final finish = Completer<bool>();
      app.session.erase = () => finish.future;
      await tester.enterText(_word, 'SİL');
      await tester.pumpAndSettle();
      await tester.tap(find.text(tr.deleteAllConfirm));
      await tester.pumpAndSettle();
      await tester.tap(find.text(tr.deleteAllConfirm));
      await tester.pumpAndSettle();
      expect(app.session.erasures, 1);
      finish.complete(false);
      await tester.pumpAndSettle();
    });

    testWidgets('says so when it could not begin, and can be repeated', (
      tester,
    ) async {
      final app = await open(tester);
      await tester.enterText(_word, 'SİL');
      await app.press(tr.deleteAllConfirm);
      expect(find.text(tr.deleteAllFailed), findsOneWidget);
      await app.press(tr.deleteAllConfirm);
      expect(app.session.erasures, 2);
    });

    testWidgets('a backup first, then the word from the beginning', (
      tester,
    ) async {
      final app = await open(tester);
      await tester.enterText(_word, 'SİL');
      await app.press(tr.deleteAllBackupFirst);
      expect(find.byType(BackupScreen), findsOneWidget);
      Navigator.pop(tester.element(find.byType(BackupScreen)));
      await tester.pumpAndSettle();
      expect(find.byType(DeleteAllScreen), findsOneWidget);
      expect(tester.widget<TextField>(_word).controller!.text, isEmpty);
      expect(_deleteButton(tester).onPressed, isNull);
    });

    testWidgets('a lock clears the word at once', (tester) async {
      final app = await open(tester);
      await tester.enterText(_word, 'SİL');
      await tester.pumpAndSettle();
      final field = tester.widget<TextField>(_word).controller!;
      app.session.become(const SessionLocked());
      // No frame is drawn in the background.
      app.container.read(sessionProvider);
      await tester.idle();
      expect(field.text, isEmpty);
      await tester.pumpAndSettle();
      expect(find.byType(LockScreen), findsOneWidget);
      app.session.become(SessionOpen(CountedDiary()));
      await tester.pumpAndSettle();
      expect(find.byType(DeleteAllScreen), findsNothing);
    });

    testWidgets('can be left', (tester) async {
      final app = await open(tester);
      await app.press(tr.cancel);
      expect(find.byType(DeleteAllScreen), findsNothing);
      expect(app.session.erasures, 0);
    });
  });

  testWidgets('one of each is written in the singular in English', (
    tester,
  ) async {
    tester.platformDispatcher.localesTestValue = const [Locale('en', 'US')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    // The English of the test phone is replaced by Turkish otherwise.
    tester.platformDispatcher.localeTestValue = const Locale('de');
    addTearDown(tester.platformDispatcher.clearLocaleTestValue);
    await pumpPrivacy(
      tester,
      route: AppRoute.deleteAll,
      prepare: (diary) => diary.saveDayLog(
        DayLog(day: Day(2026, 12, 9), bleeding: Bleeding.medium),
      ),
    );
    expect(
      find.text(
        'This deletes 1 period, 1 day of entries, your labels and the '
        'encryption key of your diary. Your PIN stays the same.',
      ),
      findsOneWidget,
    );
  });
}
