import 'dart:async';
import 'dart:ui' show Locale;

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:regula/app/app.dart';
import 'package:regula/app/onboarding.dart';
import 'package:regula/app/routes.dart';
import 'package:regula/data/regula_database.dart';
import 'package:regula/domain/entitlement.dart';
import 'package:regula/domain/records.dart';
import 'package:regula/domain/reminder_schedule.dart';
import 'package:regula/services/file_exchange.dart';
import 'package:regula/services/notifications/reminders.dart';
import 'package:regula/services/purchases/entitlement_providers.dart';
import 'package:regula/services/session/session.dart';
import 'package:regula/services/session/session_controller.dart';

import '../backup/support.dart' show FakeExchange;
import '../lock/support.dart' show ScriptedSession;
import '../settings/support.dart';

export '../lock/support.dart' show ScriptedSession;
export '../settings/support.dart'
    show SettingsDiary, designDay, openPath, textsOn, tr, useDesignDevice;

/// Can fail when it is counted, or wait.
class CountedDiary extends SettingsDiary {
  bool countBroken = false;
  Completer<void>? countGate;

  @override
  Future<({int periods, int days})> countRecords() async {
    await countGate?.future;
    if (countBroken) throw failure;
    return super.countRecords();
  }
}

/// The numbers of `Delete-All.png`: 7 periods, 164 days.
Future<void> addDeleteDesign(RegulaDatabase diary) async {
  await addExample(diary);
  final (periods: _, :days) = await diary.countRecords();
  for (var i = 0, left = 164 - days; left > 0; i++) {
    final day = designDay.addDays(-i);
    final records = await diary.readMonth(day.year, day.month);
    if (records.dayLogs.any((log) => log.day == day)) continue;
    await diary.saveDayLog(DayLog(day: day, mood: 3));
    left--;
  }
}

class PrivacyApp {
  PrivacyApp(this.tester, this.container, this.diary, this.session);

  final WidgetTester tester;
  final ProviderContainer container;
  final CountedDiary diary;
  final ScriptedSession session;

  Future<void> press(String text) async {
    await tester.ensureVisible(find.text(text).last);
    await tester.pumpAndSettle();
    await tester.tap(find.text(text).last);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  }
}

/// The app with an open diary in memory on [route].
Future<PrivacyApp> pumpPrivacy(
  WidgetTester tester, {
  AppRoute route = AppRoute.privacy,
  Future<void> Function(RegulaDatabase diary)? prepare,
  void Function(CountedDiary diary, ScriptedSession session)? change,
  DailyReminder reminder = const DailyReminder(),
}) async {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  if (tester.platformDispatcher.locale.languageCode == 'en') {
    tester.platformDispatcher.localesTestValue = const [Locale('tr', 'TR')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
  }
  final diary = CountedDiary();
  await prepare?.call(diary);
  final session = ScriptedSession(open: true)..first = SessionOpen(diary);
  change?.call(diary, session);
  final container = ProviderContainer(
    overrides: [
      sessionControllerProvider.overrideWith(() => session),
      onboardingDoneProvider.overrideWithValue(true),
      remindersProvider.overrideWith(() => ScriptedReminders(reminder)),
      localNowProvider.overrideWithValue(
        () => LocalMoment(designDay, const ClockTime(9, 0)),
      ),
      entitlementProvider.overrideWith(
        () => FixedEntitlement(Entitlement.free),
      ),
      fileExchangeProvider.overrideWithValue(FakeExchange()),
    ],
  );
  addTearDown(container.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(container: container, child: const RegulaApp()),
  );
  await tester.pumpAndSettle();
  await openPath(tester, route.path);
  return PrivacyApp(tester, container, diary, session);
}
