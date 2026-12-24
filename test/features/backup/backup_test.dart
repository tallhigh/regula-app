import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/services.dart' show SystemChannels;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:regula/app/routes.dart';
import 'package:regula/data/database_failure.dart';
import 'package:regula/domain/backup_rules.dart';
import 'package:regula/domain/records.dart';
import 'package:regula/features/backup/backup_screen.dart';
import 'package:regula/features/backup/restore_screen.dart';
import 'package:regula/features/onboarding/welcome_screen.dart';
import 'package:regula/features/today/today_screen.dart';
import 'package:regula/services/backup/backup_failure.dart';
import 'package:regula/services/backup/backup_service.dart';
import 'package:regula/services/file_exchange.dart';
import 'package:regula/services/onboarding/onboarding_store.dart';
import 'package:regula/ui/components/regula_button.dart';

import '../../services/backup/support.dart';
import '../../support/golden.dart';
import '../lock/support.dart' show lifecycle;
import '../onboarding/support.dart' show tr;
import 'support.dart';

const _toBackground = [
  AppLifecycleState.inactive,
  AppLifecycleState.hidden,
  AppLifecycleState.paused,
];
const _toFront = [
  AppLifecycleState.hidden,
  AppLifecycleState.inactive,
  AppLifecycleState.resumed,
];

void main() {
  testWidgets('the password fields teach the keyboard nothing', (tester) async {
    final app = await FilesApp.start(tester);
    await app.open(AppRoute.backup);
    for (final field in tester.widgetList<TextField>(passwordFields)) {
      expect(field.obscureText, isTrue);
      expect(field.autocorrect, isFalse);
      expect(field.enableSuggestions, isFalse);
      expect(field.enableIMEPersonalizedLearning, isFalse);
      expect(field.autofillHints, isNull);
    }
    final semantics = tester.ensureSemantics();
    await tester.enterText(passwordFields.first, goodPassword);
    await tester.pump();
    expect(find.bySemanticsLabel(RegExp(goodPassword)), findsNothing);
    expect(find.semantics.byValue(RegExp('doğru')), findsNothing);
    semantics.dispose();
  });

  group('backup', () {
    Future<void> fill(FilesApp app, String first, String second) async {
      await app.tester.enterText(passwordFields.first, first);
      await app.tester.enterText(passwordFields.last, second);
      await app.tap(tr.screenBackup);
    }

    testWidgets('asks for the password twice and gives one file', (
      tester,
    ) async {
      final app = await FilesApp.start(tester);
      await app.diary.saveDayLog(DayLog(day: day, pain: 3));
      await app.open(AppRoute.backup);
      expect(find.text(tr.backupForgetTitle), findsOneWidget);

      await fill(app, 'kısa', 'kısa');
      expect(find.text(tr.backupPasswordTooShort(8)), findsOneWidget);
      await fill(app, goodPassword, 'Doğru parola');
      expect(find.text(tr.backupPasswordMismatch), findsOneWidget);
      expect(app.exchange.sent, isEmpty);

      await tester.enterText(passwordFields.last, goodPassword);
      await tester.pump();
      final button = find.widgetWithText(RegulaButton, tr.screenBackup);
      final press = tester.widget<RegulaButton>(button).onPressed!;
      press();
      press();
      await tester.pump();
      expect(find.text(tr.backupWorking), findsOneWidget);
      press();
      // It cannot be left halfway.
      await tester.binding.handlePopRoute();
      await tester.pump();
      expect(find.text(tr.backupWorking), findsOneWidget);
      await app.until(find.text(tr.backupDone));

      final (name, bytes) = app.exchange.sent.single;
      expect(name, 'regula-2026-12-22.regula');
      expect(app.exchange.given.single, everyElement(0));
      await real(tester, () async {
        final service = await fastService();
        final other = await newDiary();
        await service.restore(
          other,
          await service.open(bytes, password(goodPassword)),
          RestoreMode.replace,
        );
        expect(await dump(other), await dump(app.diary));
      });
    });

    testWidgets('a closed share menu keeps the file for another try', (
      tester,
    ) async {
      final app = await FilesApp.start(tester);
      app.exchange.answer = FileHandover.cancelled;
      await app.open(AppRoute.backup);
      await fill(app, goodPassword, goodPassword);
      await app.until(find.text(tr.backupReady));
      app.exchange.answer = FileHandover.failed;
      await app.tap(tr.backupHandOver);
      expect(find.text(tr.fileHandOverFailed), findsOneWidget);
      app.exchange.answer = FileHandover.done;
      await app.tap(tr.backupHandOver);
      await app.until(find.text(tr.backupDone));
      expect(app.exchange.sent, hasLength(3));
      expect(app.exchange.sent.last.$2, app.exchange.sent.first.$2);
    });

    for (final (error, text) in [
      (BackupFailure.tooLarge, tr.backupTooLarge),
      (BackupFailure.outOfMemory, tr.fileOutOfMemory),
      (BackupFailure.diaryNotReadable, tr.backupNotReadable),
      (const DatabaseFailure(DatabaseFailureKind.operation), tr.backupFailed),
    ]) {
      testWidgets('says what went wrong: $text', (tester) async {
        final app = await FilesApp.start(
          tester,
          service: FailingBackups(onCreate: error),
        );
        await app.open(AppRoute.backup);
        await fill(app, goodPassword, goodPassword);
        await app.until(find.text(text));
        expect(app.exchange.sent, isEmpty);
      });
    }

    testWidgets('a lock in the background forgets the password', (
      tester,
    ) async {
      final app = await FilesApp.start(tester);
      await app.open(AppRoute.backup);
      await tester.enterText(passwordFields.first, goodPassword);
      await tester.enterText(passwordFields.last, goodPassword);
      final fields = [
        for (final field in tester.widgetList<TextField>(passwordFields))
          field.controller!,
      ];
      await lifecycle(tester, _toBackground);
      // Without a lock everything stays.
      await tester.pump(const Duration(seconds: 6));
      expect(fields.first.text, goodPassword);
      app.session.lock();
      // The listener or the end of the screen clears them, whichever is first.
      await tester.binding.delayed(const Duration(seconds: 1));
      expect([for (final field in fields) field.text], ['', '']);
      await lifecycle(tester, _toFront);
      await tester.pumpAndSettle();
      expect(find.byType(BackupScreen), findsNothing);
    });

    testWidgets('a file that is ready after a lock is not given away', (
      tester,
    ) async {
      final created = Completer<Uint8List>();
      final app = await FilesApp.start(
        tester,
        service: FailingBackups(created: created),
      );
      await app.open(AppRoute.backup);
      await fill(app, goodPassword, goodPassword);
      await app.until(find.text(tr.backupWorking));
      await lifecycle(tester, _toBackground);
      app.session.lock();
      final file = Uint8List.fromList([1, 2, 3]);
      created.complete(file);
      await tester.pump(const Duration(seconds: 1));
      expect(app.exchange.sent, isEmpty);
      expect(file, everyElement(0));
      await lifecycle(tester, _toFront);
      await tester.pumpAndSettle();
      expect(app.exchange.sent, isEmpty);
    });
  });

  group('restore', () {
    Future<FilesApp> picked(
      WidgetTester tester, {
      List<DayLog> stored = const [],
      BackupService? service,
      FilePick? pick,
    }) async {
      final file =
          pick ??
          await backupOf(tester, [DayLog(day: day, pain: 1, note: 'yedek')]);
      final app = await FilesApp.start(tester, service: service);
      for (final log in stored) {
        await app.diary.saveDayLog(log);
      }
      app.exchange.pickAnswer = file;
      await app.open(AppRoute.restore);
      await app.tap(tr.restorePick);
      return app;
    }

    Future<void> enter(FilesApp app, String text) async {
      await app.until(passwordFields);
      await app.tester.enterText(passwordFields, text);
      await app.tester.pump();
    }

    testWidgets('an empty diary takes the backup without a question', (
      tester,
    ) async {
      final app = await picked(tester);
      expect(app.exchange.maxBytes, maxBackupFileBytes);
      await app.until(passwordFields);
      expect(find.text('regula-2026-12-06.regula'), findsOneWidget);
      expect(find.textContaining('6 Aralık 2026, '), findsOneWidget);
      await enter(app, goodPassword);
      await app.tap(tr.continueAction);
      await app.until(find.text(tr.restoreDone));
      expect((await app.diary.readContent()).dayLogs.single.note, 'yedek');
      expect((await app.diary.readContent()).dayLogs.single.pain, 1);

      // Every screen starts anew, also with the back button.
      final before = tester.state(
        find.byType(TodayScreen, skipOffstage: false),
      );
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(RestoreScreen), findsNothing);
      expect(tester.state(find.byType(TodayScreen)), isNot(same(before)));
      expect(app.router.canPop(), isFalse);
    });

    testWidgets('merging is one answer, leaving changes nothing', (
      tester,
    ) async {
      final app = await picked(tester, stored: [DayLog(day: day, mood: 4)]);
      final before = await dump(app.diary);
      await enter(app, goodPassword);
      await app.tap(tr.continueAction);
      await app.until(find.text(tr.restoreModeTitle));
      expect(tr.restoreModeBody, contains('geri gelir'));
      await app.tap(tr.cancel);
      expect(find.text(tr.restoreModeTitle), findsNothing);
      expect(await dump(app.diary), before);

      await app.tap(tr.continueAction);
      await app.until(find.text(tr.restoreModeTitle));
      await app.tap(tr.restoreMerge);
      await app.until(find.text(tr.restoreDone));
      final log = (await app.diary.readContent()).dayLogs.single;
      expect((log.pain, log.mood, log.note), (1, 4, 'yedek'));
    });

    testWidgets('replacing is asked twice, in red', (tester) async {
      final app = await picked(tester, stored: [DayLog(day: day, mood: 4)]);
      final before = await dump(app.diary);
      await enter(app, goodPassword);
      for (final last in [tr.cancel, tr.restoreReplaceConfirm]) {
        await app.tap(tr.continueAction);
        await app.until(find.text(tr.restoreModeTitle));
        await app.tap(tr.restoreReplace);
        await app.until(find.text(tr.restoreReplaceTitle));
        expect(await dump(app.diary), before);
        await app.tap(last);
      }
      await app.until(find.text(tr.restoreDone));
      final log = (await app.diary.readContent()).dayLogs.single;
      expect((log.pain, log.mood), (1, null));
    });

    testWidgets('a wrong password can be corrected', (tester) async {
      final app = await picked(tester);
      await enter(app, 'yanlış parola');
      await app.tap(tr.continueAction);
      await app.until(find.text(tr.restoreWrongPassword));
      expect(find.text(tr.restoreForgotBody), findsOneWidget);
      expect(find.text(tr.restoreUnchanged), findsOneWidget);
      expect(await app.diary.hasEntries(), isFalse);
      await enter(app, goodPassword);
      await app.tap(tr.restoreTryAgain);
      await app.until(find.text(tr.restoreDone));
    });

    testWidgets('another file starts with an empty password', (tester) async {
      final app = await picked(tester);
      await enter(app, 'yanlış parola');
      await app.tap(tr.continueAction);
      await app.until(find.text(tr.restoreWrongPassword));
      final field = tester.widget<TextField>(passwordFields).controller!;
      expect(field.text, isNotEmpty);
      app.exchange.pickAnswer = await backupOf(tester, [
        DayLog(day: day, pain: 2),
      ], name: 'b.regula');
      await app.tap(tr.restorePickOther);
      await app.until(find.text('b.regula'));
      expect(field.text, isEmpty);
      expect(find.text(tr.restoreWrongPassword), findsNothing);
    });

    testWidgets('leaving the question keeps the password for the same file', (
      tester,
    ) async {
      final app = await picked(tester, stored: [DayLog(day: day, mood: 4)]);
      await enter(app, goodPassword);
      await app.tap(tr.continueAction);
      await app.until(find.text(tr.restoreModeTitle));
      await app.tap(tr.cancel);
      final field = tester.widget<TextField>(passwordFields).controller!;
      expect(field.text, goodPassword);
    });

    testWidgets('each error of a file has its own words', (tester) async {
      final seen = <String>{};
      for (final (failure, text) in [
        (BackupFailure.damaged, tr.restoreDamaged),
        (BackupFailure.truncated, tr.restoreTruncated),
        (BackupFailure.newerVersion, tr.restoreNewer),
        (BackupFailure.notABackup, tr.restoreNotABackup),
        (BackupFailure.settingsOutOfRange, tr.restoreSettings),
        (BackupFailure.tooLarge, tr.restoreTooLarge),
      ]) {
        final app = await picked(
          tester,
          stored: [DayLog(day: day, mood: 4)],
          service: FailingBackups(onCheck: failure),
          pick: PickedFile('a.regula', Uint8List(10)),
        );
        await app.until(find.text(text));
        expect(seen.add(text), isTrue);
        expect(find.text(tr.restoreUnchanged), findsOneWidget);
        expect(passwordFields, findsNothing, reason: 'before the password');
        expect((await app.diary.readContent()).dayLogs.single.mood, 4);
        await tester.pumpWidget(const SizedBox());
      }
    });

    testWidgets('a real file: cut, changed, another one', (tester) async {
      final file = await backupOf(tester, [DayLog(day: day, pain: 1)]);
      final changed = Uint8List.fromList(file.bytes)..[80] ^= 1;
      for (final (bytes, text) in [
        (Uint8List.sublistView(file.bytes, 0, 150), tr.restoreTruncated),
        (changed, tr.restoreDamaged),
        (utf8.encode('Gün;Regl'), tr.restoreNotABackup),
      ]) {
        final app = await picked(tester, pick: PickedFile(file.name, bytes));
        await app.until(find.text(text));
        await tester.pumpWidget(const SizedBox());
      }
    });

    for (final (failure, text) in [
      (BackupFailure.outOfMemory, tr.restoreMemory),
      (
        const DatabaseFailure(DatabaseFailureKind.operation),
        tr.restoreNotWritten,
      ),
    ]) {
      testWidgets('the same file can be tried again: $text', (tester) async {
        final app = await picked(
          tester,
          service: FailingBackups(onOpen: failure),
          pick: PickedFile('a.regula', Uint8List(10)),
        );
        await enter(app, goodPassword);
        await app.tap(tr.continueAction);
        await app.until(find.text(text));
        expect(find.text(tr.restoreTryAgain), findsOneWidget);
        expect(find.text(tr.restoreUnchanged), findsOneWidget);
      });
    }

    testWidgets('the picker: closed, too large, not readable', (tester) async {
      final app = await picked(tester, pick: const PickCancelled());
      expect(find.text(tr.restoreIntroTitle), findsOneWidget);
      app.exchange.pickAnswer = const PickTooLarge();
      await app.tap(tr.restorePick);
      await app.until(find.text(tr.restoreTooLarge));
      expect(find.text(tr.restoreTooLargeHint('32 MB')), findsOneWidget);
      app.exchange.pickAnswer = const PickFailed();
      await app.tap(tr.restorePickOther);
      await app.until(find.text(tr.restoreUnreadable));
    });

    testWidgets('a lock forgets the file and the password', (tester) async {
      final app = await picked(tester);
      await enter(app, goodPassword);
      final field = tester.widget<TextField>(passwordFields).controller!;
      app.session.lock();
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(find.byType(RestoreScreen), findsNothing);
      // The field is gone with everything it held.
      expect(() => field.addListener(() {}), throwsFlutterError);
      await tester.pumpAndSettle();
      app.session.unlockAgain();
      await tester.pumpAndSettle();
      expect(find.byType(RestoreScreen), findsNothing);
      await app.open(AppRoute.restore);
      expect(find.text(tr.restoreIntroTitle), findsOneWidget);
      expect(passwordFields, findsNothing);
    });

    testWidgets('from the introduction it ends the introduction', (
      tester,
    ) async {
      final file = await backupOf(tester, [DayLog(day: day, pain: 1)]);
      final app = await FilesApp.start(tester, step: OnboardingProgress.intro);
      app.exchange.pickAnswer = file;
      expect(find.byType(WelcomeScreen), findsOneWidget);
      await app.tap(tr.screenRestore);
      await app.tap(tr.restorePick);
      await enter(app, goodPassword);
      await app.tap(tr.continueAction);
      await app.until(find.text(tr.restoreDone));
      expect(await app.diary.isWelcomeOpen(), isFalse);
      await app.tap(tr.done);
      await tester.pumpAndSettle();
      expect(app.container.read(onboardingProvider), OnboardingProgress.done);
      expect(find.byType(TodayScreen), findsOneWidget);
    });
  });

  group('CSV', () {
    testWidgets('says that it is not encrypted and asks', (tester) async {
      final app = await FilesApp.start(tester);
      await app.diary.saveDayLog(
        DayLog(day: day, bleeding: Bleeding.light, pain: 0, note: 'a;b'),
      );
      await app.open(AppRoute.csvExport);
      expect(find.text(tr.csvWarningTitle), findsOneWidget);
      await app.tap(tr.csvCreate);
      await app.tap(tr.cancel);
      expect(app.exchange.sent, isEmpty);
      await app.tap(tr.csvCreate);
      await app.tap(tr.csvConfirm);
      await app.until(find.text(tr.csvDone));
      final (name, bytes) = app.exchange.sent.single;
      expect(name, 'regula-2026-12-22.csv');
      final [head, row, ...] = utf8.decode(bytes).split('\r\n');
      expect(
        head.replaceFirst('\u{FEFF}', ''),
        'Gün;Regl;Kanama;Regl değil;Ağrı;Ruh hali;Uyku (dakika);'
        'Belirti yok;Not;Regl notu;Tahmine katma',
      );
      expect(row, '2026-12-01;1;Hafif;;0;;;;"a;b";;');
      expect(app.exchange.given.single, everyElement(0));
    });
  });

  group('the bytes of a shared file', () {
    // Both screens follow one rule, see `FileExchange.handOver`.
    for (final route in [AppRoute.backup, AppRoute.csvExport]) {
      /// Up to the open share menu.
      Future<FilesApp> sharing(WidgetTester tester) async {
        final app = await FilesApp.start(tester);
        app.exchange.open = Completer();
        await app.diary.saveDayLog(DayLog(day: day, pain: 3, note: 'özel'));
        await app.open(route);
        if (route == AppRoute.backup) {
          await tester.enterText(passwordFields.first, goodPassword);
          await tester.enterText(passwordFields.last, goodPassword);
          await app.tap(tr.screenBackup);
          await app.until(find.text(tr.backupReady));
        } else {
          await app.tap(tr.csvCreate);
          await app.tap(tr.csvConfirm);
          final watch = Stopwatch()..start();
          while (app.exchange.given.isEmpty && watch.elapsed.inSeconds < 20) {
            await io(tester, () async {});
          }
        }
        expect(app.exchange.given.single, contains(isNot(0)));
        return app;
      }

      /// The app has cleared its bytes, and the phone still saves the file.
      Future<void> expectCleared(FilesApp app) async {
        expect(app.exchange.given.single, everyElement(0));
        final saved = app.exchange.sent.single.$2;
        if (route == AppRoute.csvExport) {
          expect(utf8.decode(saved), contains('özel'));
          return;
        }
        final note = await io(app.tester, () async {
          final service = await fastService();
          final other = await newDiary();
          await service.restore(
            other,
            await service.open(saved, password(goodPassword)),
            RestoreMode.replace,
          );
          return (await other.readContent()).dayLogs.single.note;
        });
        expect(note, 'özel');
      }

      testWidgets('${route.name}: cleared at a lock before the answer', (
        tester,
      ) async {
        final app = await sharing(tester);
        await lifecycle(tester, _toBackground);
        app.session.lock();
        await tester.binding.delayed(const Duration(seconds: 1));
        await expectCleared(app);
        app.exchange.open!.complete(FileHandover.done);
        await lifecycle(tester, _toFront);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      });

      testWidgets('${route.name}: cleared when the screen is left', (
        tester,
      ) async {
        final app = await sharing(tester);
        app.router.pop();
        await tester.pumpAndSettle();
        await expectCleared(app);
        app.exchange.open!.complete(FileHandover.failed);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      });

      testWidgets('${route.name}: cleared after the answer', (tester) async {
        final app = await sharing(tester);
        app.exchange.open!.complete(FileHandover.done);
        await tester.pumpAndSettle();
        await expectCleared(app);
      });
    }

    testWidgets('a CSV file does not wait for another try', (tester) async {
      for (final answer in [FileHandover.cancelled, FileHandover.failed]) {
        final app = await FilesApp.start(tester);
        app.exchange.answer = answer;
        await app.open(AppRoute.csvExport);
        await app.tap(tr.csvCreate);
        await app.tap(tr.csvConfirm);
        await app.until(find.text(tr.csvCreate));
        expect(app.exchange.given.single, everyElement(0));
        await tester.pumpWidget(const SizedBox());
      }
    });
  });

  testWidgets('without the part of the phone the screens say so', (
    tester,
  ) async {
    final app = await FilesApp.start(tester, defaultExchange: true);
    for (final (route, text) in [
      (AppRoute.backup, tr.fileShareMissingTitle),
      (AppRoute.csvExport, tr.fileShareMissingTitle),
      (AppRoute.restore, tr.filePickMissingTitle),
    ]) {
      await app.open(route);
      expect(find.text(text), findsOneWidget);
      expect(passwordFields, findsNothing);
      expect(find.byType(RegulaButton), findsNothing);
      app.router.pop();
      await tester.pumpAndSettle();
    }
  });

  testWidgets('nothing goes to the clipboard', (tester) async {
    final calls = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        calls.add(call.method);
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    final app = await FilesApp.start(tester);
    await app.open(AppRoute.csvExport);
    await app.tap(tr.csvCreate);
    await app.tap(tr.csvConfirm);
    await app.until(find.text(tr.csvDone));
    expect(calls, isNot(contains('Clipboard.setData')));
  });

  testWidgets('the field and the button stay above the keyboard', (
    tester,
  ) async {
    final file = await backupOf(tester, [DayLog(day: day, pain: 1)]);
    useGoldenDevice(tester);
    tester.view.physicalSize = const Size(320, 568) * goldenPixelRatio;
    final app = await FilesApp.start(tester);
    app.exchange.pickAnswer = file;
    const keyboard = 260.0;
    void expectVisible(Finder finder) {
      final rect = tester.getRect(finder);
      expect(rect.top, greaterThanOrEqualTo(0));
      expect(rect.bottom, lessThanOrEqualTo(568 - keyboard));
    }

    await app.open(AppRoute.restore);
    await app.tap(tr.restorePick);
    await app.until(passwordFields);
    await tester.showKeyboard(passwordFields);
    tester.view.viewInsets = const FakeViewPadding(
      bottom: keyboard * goldenPixelRatio,
    );
    await tester.pumpAndSettle();
    expectVisible(passwordFields);
    expectVisible(find.widgetWithText(RegulaButton, tr.continueAction));

    tester.view.viewInsets = FakeViewPadding.zero;
    app.router.pop();
    await tester.pumpAndSettle();
    await app.open(AppRoute.backup);
    await tester.showKeyboard(passwordFields.last);
    tester.view.viewInsets = const FakeViewPadding(
      bottom: keyboard * goldenPixelRatio,
    );
    await tester.pumpAndSettle();
    expectVisible(passwordFields.last);
    expectVisible(find.widgetWithText(RegulaButton, tr.screenBackup));
  });
}
