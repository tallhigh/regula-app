import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:regula/app/app.dart';
import 'package:regula/app/onboarding.dart';
import 'package:regula/data/regula_database.dart';
import 'package:regula/domain/entitlement.dart';
import 'package:regula/domain/label_catalog.dart';
import 'package:regula/domain/records.dart';
import 'package:regula/domain/reminder_schedule.dart';
import 'package:regula/features/settings/draft_text.dart';
import 'package:regula/services/device_settings.dart';
import 'package:regula/services/error_trace.dart';
import 'package:regula/services/notifications/notification_channel.dart';
import 'package:regula/services/notifications/reminders.dart';
import 'package:regula/services/outside.dart';
import 'package:regula/services/purchases/entitlement_providers.dart';
import 'package:regula/services/session/session_controller.dart';

import '../../support/device_settings.dart';
import '../patterns/support.dart';

export '../../support/device_settings.dart';
export '../patterns/support.dart';

/// Can fail in the parts that the settings use.
class SettingsDiary extends TestDiary {
  bool topicsBroken = false;
  bool settingsBroken = false;

  @override
  Future<Set<TrackingTopic>?> readTrackingTopics() async {
    if (topicsBroken) throw failure;
    return super.readTrackingTopics();
  }

  @override
  Future<void> writeShowPredictions(bool show) async {
    if (settingsBroken) throw failure;
    return super.writeShowPredictions(show);
  }

  @override
  Future<void> changeTrackingTopics(Set<TrackingTopic> topics) async {
    if (settingsBroken) throw failure;
    return super.changeTrackingTopics(topics);
  }
}

/// Answers as told, without files and a phone.
class ScriptedReminders extends Reminders {
  ScriptedReminders(this.first);

  final DailyReminder first;
  ReminderChange answer = ReminderChange.done;

  /// What the screens told about today, in order.
  final logged = <bool>[];

  @override
  DailyReminder build() => first;

  @override
  Future<void> noteLoggedToday() async {}

  @override
  Future<ReminderChange> enableDailyReminder({
    required bool loggedToday,
  }) async {
    logged.add(loggedToday);
    state = DailyReminder(
      on: answer == ReminderChange.done,
      time: state.time,
      access: switch (answer) {
        ReminderChange.done => NotificationAccess.granted,
        ReminderChange.denied => NotificationAccess.askable,
        ReminderChange.deniedForGood => NotificationAccess.refused,
        ReminderChange.switchedOff => NotificationAccess.switchedOff,
        ReminderChange.failed => state.access,
      },
    );
    return answer;
  }

  @override
  Future<bool> disableDailyReminder() async {
    if (answer != ReminderChange.done) return false;
    state = DailyReminder(time: state.time, access: state.access);
    return true;
  }

  @override
  Future<bool> setReminderTime(
    ClockTime time, {
    required bool loggedToday,
  }) async {
    logged.add(loggedToday);
    if (answer != ReminderChange.done) return false;
    state = DailyReminder(on: state.on, time: time, access: state.access);
    return true;
  }
}

/// A phone with a mail app and a store.
class FakeOutside implements OutsideApps {
  bool opens = true;
  final mails = <(String, String)>[];
  int stores = 0;

  @override
  Future<bool> canWriteMail() async => true;

  @override
  Future<bool> writeMail({
    required String subject,
    required String body,
  }) async {
    mails.add((subject, body));
    return opens;
  }

  @override
  Future<bool> canManageSubscription() async => true;

  @override
  Future<bool> manageSubscription() async {
    stores++;
    return opens;
  }
}

class FakePhone implements PhoneInfo {
  const FakePhone(this.name);

  final String? name;

  @override
  Future<String?> model() async => name;
}

const reminderOn = DailyReminder(on: true, access: NotificationAccess.granted);

/// The choices of `Settings.png`.
Future<void> addSettingsDesign(RegulaDatabase diary) async {
  await addExample(diary);
  await diary.changeTrackingTopics({
    TrackingTopic.pcos,
    TrackingTopic.migraine,
  });
  // 14 labels, as in the design.
  final open = [
    for (final label in await diary.readLabels())
      if (label.enabled) label,
  ];
  for (final label in open.skip(14)) {
    await diary.setLabelEnabled(label.id, enabled: false);
  }
}

class SettingsApp {
  SettingsApp(
    this.tester,
    this.container,
    this.diary,
    this.device,
    this.reminders,
  );

  final WidgetTester tester;
  final ProviderContainer container;
  final SettingsDiary diary;
  final MemoryDeviceSettings device;
  final ScriptedReminders reminders;

  Future<void> press(String text) async {
    await tester.ensureVisible(find.text(text).last);
    await tester.pumpAndSettle();
    await tester.tap(find.text(text).last);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  }

  Future<void> flip(String title) async {
    final control = find.descendant(
      of: find
          .ancestor(of: find.text(title), matching: find.byType(MergeSemantics))
          .first,
      matching: find.byType(Switch),
    );
    await tester.ensureVisible(control);
    await tester.pumpAndSettle();
    await tester.tap(control);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  }
}

/// The app with an open diary on the Settings tab.
Future<SettingsApp> pumpSettings(
  WidgetTester tester, {
  Future<void> Function(RegulaDatabase diary) prepare = addSettingsDesign,
  void Function(SettingsDiary diary)? beforeOpening,
  Entitlement entitlement = Entitlement.free,
  DailyReminder reminder = reminderOn,
  MemoryDeviceSettings? device,
  OutsideApps? outside,
  String? model,
  ErrorTrace? trace,
  bool? showDrafts,
}) async {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  if (tester.platformDispatcher.locale.languageCode == 'en') {
    tester.platformDispatcher.localesTestValue = const [Locale('tr', 'TR')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
  }
  final diary = SettingsDiary();
  await prepare(diary);
  final reminders = ScriptedReminders(reminder);
  final settings = device ?? MemoryDeviceSettings();
  final container = ProviderContainer(
    overrides: [
      sessionControllerProvider.overrideWith(
        () => TodaySession(diary, locksWithPin: true),
      ),
      onboardingDoneProvider.overrideWithValue(true),
      remindersProvider.overrideWith(() => reminders),
      localNowProvider.overrideWithValue(
        () => LocalMoment(designDay, const ClockTime(9, 0)),
      ),
      entitlementProvider.overrideWith(() => FixedEntitlement(entitlement)),
      deviceSettingsProvider.overrideWithValue(settings),
      if (outside != null) outsideAppsProvider.overrideWithValue(outside),
      phoneInfoProvider.overrideWithValue(FakePhone(model)),
      if (trace != null) errorTraceProvider.overrideWithValue(trace),
      if (showDrafts != null) showDraftsProvider.overrideWithValue(showDrafts),
    ],
  );
  addTearDown(container.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(container: container, child: const RegulaApp()),
  );
  await tester.pumpAndSettle();
  beforeOpening?.call(diary);
  await openTab(tester, 4);
  return SettingsApp(tester, container, diary, settings, reminders);
}

/// What stands on the screen, in order.
List<String> textsOn(WidgetTester tester) => [
  for (final text in tester.widgetList<Text>(find.byType(Text)))
    text.data ?? '',
];

/// A label the user made.
Future<Label> addCustomLabel(RegulaDatabase diary, String name) async {
  await addCustom(diary, [name]);
  return (await diary.readLabels()).last;
}

Future<void> addCustom(RegulaDatabase diary, List<String> names) async {
  for (final name in names) {
    await diary.insertCustomLabel(
      name,
      LabelKind.presence,
      maxCustom: null,
      reservedNames: const [],
    );
  }
}

/// Leaves the topmost screen.
Future<void> goBack(WidgetTester tester) async {
  Navigator.pop(tester.element(find.byType(Scaffold).last));
  await tester.pumpAndSettle();
}
