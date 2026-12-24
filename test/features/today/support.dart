import 'dart:async';

import 'package:drift/drift.dart' show QueryExecutor, driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:regula/app/app.dart';
import 'package:regula/app/onboarding.dart';
import 'package:regula/data/database_failure.dart';
import 'package:regula/data/regula_database.dart';
import 'package:regula/domain/cycle.dart';
import 'package:regula/domain/day.dart';
import 'package:regula/domain/label_catalog.dart';
import 'package:regula/domain/period_rules.dart';
import 'package:regula/domain/prediction.dart';
import 'package:regula/domain/records.dart';
import 'package:regula/domain/reminder_schedule.dart';
import 'package:regula/l10n/generated/app_localizations.dart';
import 'package:regula/services/notifications/reminders.dart';
import 'package:regula/services/session/session.dart';
import 'package:regula/services/session/session_controller.dart';

import '../../support/golden.dart';

/// The day of the design.
final designDay = Day(2026, 12, 22);

final tr = lookupAppLocalizations(const Locale('tr'));

const failure = DatabaseFailure(DatabaseFailureKind.operation);

/// A diary in memory that can fail and counts what is written.
class TestDiary extends RegulaDatabase {
  TestDiary([QueryExecutor? executor])
    : super.withExecutor(executor ?? NativeDatabase.memory());

  bool readBroken = false;
  bool writeBroken = false;

  /// Reads wait for this.
  Completer<void>? gate;

  /// Writes wait for this.
  Completer<void>? writeGate;

  /// How long writes take.
  Duration writeTime = Duration.zero;

  int reads = 0;
  final logs = <DayLog>[];
  final labelWrites = <int?>[];

  @override
  Future<List<Period>> readPeriods() async {
    reads++;
    await gate?.future;
    if (readBroken) throw failure;
    return super.readPeriods();
  }

  @override
  Future<PeriodResult> saveDayLog(DayLog log, {bool confirmed = false}) async {
    logs.add(log);
    if (writeTime > Duration.zero) await Future<void>.delayed(writeTime);
    await writeGate?.future;
    if (writeBroken) throw failure;
    return super.saveDayLog(log, confirmed: confirmed);
  }

  @override
  Future<void> saveDayLabel(DayLabel record) async {
    labelWrites.add(record.severity);
    await writeGate?.future;
    if (writeBroken) throw failure;
    return super.saveDayLabel(record);
  }
}

class TodaySession extends SessionController {
  TodaySession(this.diary, {required this.locksWithPin});

  final RegulaDatabase diary;
  final bool locksWithPin;
  int locks = 0;

  @override
  SessionState build() => SessionOpen(diary);

  @override
  void lock() {
    locks++;
    if (locksWithPin) state = const SessionLocked();
  }

  void unlock() => state = SessionOpen(diary);

  @override
  void appLeft() {}

  @override
  Future<void> appReturned() async {}
}

/// Only counts what the screen says.
class CountingReminders extends Reminders {
  int noted = 0;
  int asked = 0;

  @override
  Future<void> noteLoggedToday() async => noted++;

  @override
  Future<ReminderChange> enableDailyReminder({
    required bool loggedToday,
  }) async {
    asked++;
    return ReminderChange.failed;
  }
}

class TodayApp {
  TodayApp(this.tester, this.diary, this.session, this.reminders, this.now);

  final WidgetTester tester;
  final TestDiary diary;
  final TodaySession session;
  final CountingReminders reminders;
  LocalMoment now;

  Future<void> press(String text) async {
    await tester.ensureVisible(find.text(text));
    await tester.pumpAndSettle();
    await tester.tap(find.text(text));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  }

  /// Longer than a double tap.
  Future<void> wait() => tester.pump(const Duration(milliseconds: 400));

  Future<DayLog?> log(Day day) async => (await diary.readMonth(
    day.year,
    day.month,
  )).dayLogs.where((log) => log.day == day).firstOrNull;
}

/// The app with an open diary on the Today screen.
Future<TodayApp> pumpToday(
  WidgetTester tester, {
  Day? day,
  Future<void> Function(TestDiary diary)? prepare,
  bool hasPin = true,
  bool settle = true,
  List<Override> overrides = const [],
  TodaySession Function(TestDiary diary)? makeSession,
  TestDiary? using,
}) async {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  tester.platformDispatcher.localesTestValue = [
    tester.platformDispatcher.locale.languageCode == 'en'
        ? const Locale('tr', 'TR')
        : tester.platformDispatcher.locale,
  ];
  addTearDown(tester.platformDispatcher.clearLocalesTestValue);
  final diary = using ?? TestDiary();
  await prepare?.call(diary);
  diary.logs.clear();
  diary.labelWrites.clear();
  diary.reads = 0;
  final session =
      makeSession?.call(diary) ?? TodaySession(diary, locksWithPin: hasPin);
  final reminders = CountingReminders();
  final app = TodayApp(
    tester,
    diary,
    session,
    reminders,
    LocalMoment(day ?? designDay, const ClockTime(9, 0)),
  );
  final container = ProviderContainer(
    overrides: [
      sessionControllerProvider.overrideWith(() => session),
      onboardingDoneProvider.overrideWithValue(true),
      remindersProvider.overrideWith(() => reminders),
      localNowProvider.overrideWithValue(() => app.now),
      ...overrides,
    ],
  );
  addTearDown(container.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(container: container, child: const RegulaApp()),
  );
  if (settle) await tester.pumpAndSettle();
  expect(tester.takeException(), isNull);
  return app;
}

const designLevels = [
  Bleeding.light,
  Bleeding.heavy,
  Bleeding.medium,
  Bleeding.light,
  Bleeding.spotting,
];

Future<void> addPeriodOn(
  RegulaDatabase diary,
  Day start, [
  List<Bleeding> levels = designLevels,
]) async {
  for (final (i, level) in levels.indexed) {
    await diary.saveDayLog(DayLog(day: start.addDays(i), bleeding: level));
  }
}

/// The example of `docs/prediction.md`: 34, 41, 29, 47, 36 and 38 days, the
/// last period from 24 to 28 November 2026. [last] keeps only the newest ones.
Future<void> addExample(RegulaDatabase diary, {int last = 7}) async {
  await diary.setUpLabels({TrackingTopic.irregularCycle});
  final starts = [Day(2026, 11, 24)];
  for (final length in [38, 36, 47, 29, 41, 34]) {
    starts.insert(0, starts.first.addDays(-length));
  }
  for (final start in starts.skip(7 - last)) {
    await addPeriodOn(diary, start);
  }
}

/// The card of `Main.png`: no bleeding, cramps 2, fatigue 1, acne not recorded.
Future<void> addDesignDay(RegulaDatabase diary) async {
  final ids = {
    for (final label in await diary.readLabels()) label.key: label.id,
  };
  Future<void> add(BuiltInLabel label, int daysAgo, int severity) =>
      diary.saveDayLabel(
        DayLabel(
          day: designDay.addDays(-daysAgo),
          labelId: ids[label.name]!,
          severity: severity,
        ),
      );
  await add(BuiltInLabel.cramps, 0, 2);
  await add(BuiltInLabel.fatigue, 0, 1);
  await add(BuiltInLabel.acne, 3, 1);
  await diary.saveDayLog(DayLog(day: designDay, bleeding: Bleeding.none));
}

Future<void> addMain(RegulaDatabase diary) async {
  await addExample(diary);
  await addDesignDay(diary);
}

/// The device of the design, with its status bar.
void useDesignDevice(
  WidgetTester tester, {
  Brightness brightness = Brightness.light,
  Locale locale = const Locale('tr', 'TR'),
  double scale = 1,
}) {
  useGoldenDevice(tester, brightness: brightness, locale: locale);
  tester.platformDispatcher.textScaleFactorTestValue = scale;
  tester.view.padding = const FakeViewPadding(top: 46 * goldenPixelRatio);
}

/// A period of one day, today, that has a note.
Future<void> addPeriodWithNote(RegulaDatabase diary) async {
  await addExample(diary);
  await addPeriodOn(diary, designDay, const [Bleeding.medium]);
  await diary.savePeriodDetails(
    (await diary.readPeriods()).last.id,
    note: 'note',
    excludedFromPrediction: false,
  );
}

/// A period in June and one that starts today, with an answer about the long
/// cycle between them.
Future<void> addAnsweredToday(RegulaDatabase diary) async {
  await diary.setUpLabels({TrackingTopic.irregularCycle});
  for (final day in [Day(2026, 6, 1), designDay]) {
    await addPeriodOn(diary, day, const [Bleeding.medium]);
  }
  await diary.saveLongCycleAnswer(
    completedCycles(await diary.readPeriods()).single,
    LongCycleAnswer.include,
  );
}
