import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:regula/app/app.dart';
import 'package:regula/app/router.dart';
import 'package:regula/app/routes.dart';
import 'package:regula/data/regula_database.dart';
import 'package:regula/domain/records.dart';
import 'package:regula/domain/reminder_schedule.dart';
import 'package:regula/services/backup/backup_service.dart';
import 'package:regula/services/file_exchange.dart';
import 'package:regula/services/notifications/notification_channel.dart';
import 'package:regula/services/notifications/reminders.dart';
import 'package:regula/services/session/session.dart';
import 'package:regula/services/session/session_controller.dart';
import 'package:regula/ui/components/regula_button.dart';

import '../../services/backup/support.dart';
import '../../services/key_vault/support.dart' show pin;
import '../../services/session/support.dart';
import '../lock/support.dart' show textsOn;
import '../onboarding/support.dart' show today, tr;
import 'support.dart';

/// Rule 7: with the real session, vault and files.
void main() {
  late TestPhone phone;
  late ProviderContainer container;
  late FakeExchange exchange;

  RegulaDatabase diary() =>
      (container.read(sessionProvider) as SessionOpen).diary;

  Future<void> unlock(WidgetTester tester, String code) async {
    await io(tester, () async {
      container.read(lockControlsProvider).lock();
      await container.read(lockControlsProvider).unlockWithPin(pin(code));
    });
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
  }

  Future<void> start(WidgetTester tester) async {
    phone = TestPhone();
    exchange = FakeExchange();
    await tester.runAsync(() async {
      final first = await phone.launchWithTwoPins();
      first.container.dispose();
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    tester.platformDispatcher.localesTestValue = const [Locale('tr', 'TR')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    container = ProviderContainer(
      overrides: [
        sessionDeviceProvider.overrideWithValue(phone.device),
        notificationChannelProvider.overrideWithValue(phone.notifications),
        localNowProvider.overrideWithValue(
          () => LocalMoment(today, const ClockTime(9, 0)),
        ),
        fileExchangeProvider.overrideWithValue(exchange),
        backupLoaderProvider.overrideWithValue(fastService),
      ],
    );
    addTearDown(container.dispose);
    await tester.runAsync(() async {
      container.read(sessionProvider);
      while (container.read(sessionProvider) is SessionStarting) {
        await Future<void>.delayed(const Duration(milliseconds: 1));
      }
    });
    await tester.pumpWidget(
      UncontrolledProviderScope(container: container, child: const RegulaApp()),
    );
    await tester.pump(const Duration(seconds: 1));
  }

  Future<void> open(WidgetTester tester, AppRoute route) async {
    container.read(routerProvider).go(route.path);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
  }

  testWidgets('both diaries show the same and give only themselves', (
    tester,
  ) async {
    await start(tester);
    final file = await backupOf(tester, [DayLog(day: day, pain: 1)]);
    final seen = <List<List<String>>>[];
    for (final (code, note) in [(ownPin, 'first'), (otherPin, 'second')]) {
      await unlock(tester, code);
      await io(
        tester,
        () => diary().saveDayLog(DayLog(day: day, mood: 3, note: note)),
      );
      final texts = <List<String>>[];
      void look() => texts.add(textsOn(tester));

      await open(tester, AppRoute.backup);
      look();
      await tester.enterText(passwordFields.first, goodPassword);
      await tester.enterText(passwordFields.last, goodPassword);
      await tapText(tester, tr.screenBackup);
      await waitFor(tester, find.text(tr.backupDone));
      look();
      final kept = await io(tester, () async {
        final service = await fastService();
        final other = await newDiary();
        await service.restore(
          other,
          await service.open(exchange.sent.last.$2, password(goodPassword)),
          RestoreMode.replace,
        );
        return (await other.readContent()).dayLogs.single.note;
      });
      expect(kept, note);

      await open(tester, AppRoute.csvExport);
      look();
      await tapText(tester, tr.csvCreate);
      look();
      await tapText(tester, tr.csvConfirm);
      await waitFor(tester, find.text(tr.csvDone));
      look();
      final csv = String.fromCharCodes(exchange.sent.last.$2);
      expect(csv.contains('first'), note == 'first');
      expect(csv.contains('second'), note == 'second');

      await open(tester, AppRoute.restore);
      look();
      exchange.pickAnswer = PickedFile(file.name, file.bytes);
      await tapText(tester, tr.restorePick);
      await waitFor(tester, passwordFields);
      look();
      await tester.enterText(passwordFields, 'yanlış parola');
      await tapText(tester, tr.continueAction);
      await waitFor(tester, find.text(tr.restoreWrongPassword));
      look();
      await tester.enterText(passwordFields, goodPassword);
      await tapText(tester, tr.restoreTryAgain);
      await waitFor(tester, find.text(tr.restoreModeTitle));
      look();
      await tapText(tester, tr.restoreReplace);
      await waitFor(tester, find.text(tr.restoreReplaceTitle));
      look();
      await tapText(tester, tr.restoreReplaceConfirm);
      await waitFor(tester, find.text(tr.restoreDone));
      look();
      seen.add(texts);
    }
    expect(seen.first, hasLength(11));
    expect(seen.last, seen.first);
    final words = seen.first.expand((texts) => texts).join(' ').toLowerCase();
    for (final word in ['sahte', 'ikinci', 'gerçek', 'başka günlük']) {
      expect(words, isNot(contains(word)));
    }
  });

  testWidgets('a lock in the middle of writing: all of it or nothing', (
    tester,
  ) async {
    await start(tester);
    final file = await backupOf(tester, [
      for (var i = 0; i < 40; i++) DayLog(day: day.addDays(-i), pain: i % 6),
    ]);
    var written = 0;
    for (final rounds in [0, 1, 2, 4, 8, 500]) {
      await unlock(tester, ownPin);
      await io(tester, () async {
        final content = await diary().readContent();
        for (final log in content.dayLogs) {
          await diary().saveDayLog(DayLog(day: log.day), confirmed: true);
        }
        await diary().saveDayLog(DayLog(day: day, mood: 3));
      });
      await open(tester, AppRoute.restore);
      exchange.pickAnswer = PickedFile(file.name, file.bytes);
      await tapText(tester, tr.restorePick);
      await waitFor(tester, passwordFields);
      await tester.enterText(passwordFields, goodPassword);
      await tapText(tester, tr.continueAction);
      await waitFor(tester, find.text(tr.restoreModeTitle));
      await tapText(tester, tr.restoreReplace);
      await waitFor(tester, find.text(tr.restoreReplaceTitle));
      tester
          .widget<RegulaButton>(
            find.widgetWithText(RegulaButton, tr.restoreReplaceConfirm),
          )
          .onPressed!();
      for (var i = 0; i < rounds; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 2)),
        );
        await tester.idle();
        await tester.pump(const Duration(milliseconds: 50));
        if (find.text(tr.restoreDone).evaluate().isNotEmpty) break;
      }
      container.read(lockControlsProvider).lock();
      await tester.pump();
      await unlock(tester, ownPin);
      final logs = await io(
        tester,
        () async => (await diary().readContent()).dayLogs,
      );
      if (logs.length == 1) {
        expect(logs.single.mood, 3);
      } else {
        expect(logs, hasLength(40));
        written++;
      }
      expect(find.text(tr.restoreDone), findsNothing);
      expect(tester.takeException(), isNull);
    }
    // The last one had all the time it needs.
    expect(written, greaterThan(0));
  });
}
