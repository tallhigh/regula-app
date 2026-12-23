import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:regula/domain/day.dart';
import 'package:regula/domain/reminder_schedule.dart';
import 'package:regula/services/notifications/notification_channel.dart';
import 'package:regula/services/notifications/reminders.dart';

import 'support.dart';

void main() {
  setUpAll(answerFileProtection);

  late Directory root;
  late FakeNotifications phone;
  late LocalMoment now;
  late ProviderContainer container;

  File file() => File('${root.path}/settings/reminder');
  Reminders reminders() => container.read(remindersProvider.notifier);
  DailyReminder state() => container.read(remindersProvider);

  /// Starts the app in a new process on the same phone.
  Future<void> launch({bool load = true}) async {
    container = ProviderContainer(
      overrides: [
        notificationChannelProvider.overrideWithValue(phone),
        localNowProvider.overrideWithValue(() => now),
      ],
    );
    addTearDown(container.dispose);
    reminders().useText(testText);
    if (load) reminders().load(root);
    await reminders().refresh();
  }

  setUp(() async {
    root = Directory.systemTemp.createTempSync('regula_reminders');
    addTearDown(() => root.deleteSync(recursive: true));
    phone = FakeNotifications()..current = NotificationAccess.askable;
    now = at('2026-12-23T10:00');
    await launch();
  });

  Future<void> enable({bool loggedToday = false}) async => expect(
    await reminders().enableDailyReminder(loggedToday: loggedToday),
    ReminderChange.done,
  );

  test('off at 21:00 by default, and the start asks for nothing', () {
    expect(state().on, isFalse);
    expect(state().time, const ClockTime(21, 0));
    expect(phone.questions, 0);
    expect(phone.isEmpty, isTrue);
    expect(file().existsSync(), isFalse);
  });

  group('turning it on', () {
    test('asks, stores and plans 30 days', () async {
      await enable();
      expect(phone.questions, 1);
      expect(state().on, isTrue);
      expect(state().access, NotificationAccess.granted);
      expect(phone.daily, hasLength(30));
      expect('${phone.daily.first}', '2026-12-23T21:00');
      expect(file().readAsStringSync(), 'on 21:00');
    });

    test('starts tomorrow if today has a record', () async {
      await enable(loggedToday: true);
      expect('${phone.daily.first}', '2026-12-24T21:00');
    });

    for (final (answer, change) in [
      (NotificationAccess.askable, ReminderChange.denied),
      (NotificationAccess.refused, ReminderChange.deniedForGood),
      (NotificationAccess.switchedOff, ReminderChange.switchedOff),
    ]) {
      test('stays off after ${answer.name}', () async {
        phone.answer = answer;
        expect(
          await reminders().enableDailyReminder(loggedToday: false),
          change,
        );
        expect(state().on, isFalse);
        expect(state().access, answer);
        expect(phone.isEmpty, isTrue);
        expect(file().existsSync(), isFalse);
      });
    }

    test('does not ask again once it is allowed', () async {
      phone.current = NotificationAccess.granted;
      await enable();
      expect(phone.questions, 0);
    });

    test('changes nothing if the phone fails', () async {
      phone.broken = true;
      expect(
        await reminders().enableDailyReminder(loggedToday: false),
        ReminderChange.failed,
      );
      expect(state().on, isFalse);
    });

    test('changes nothing before the stored choice is known', () async {
      await launch(load: false);
      expect(
        await reminders().enableDailyReminder(loggedToday: false),
        ReminderChange.failed,
      );
      expect(phone.isEmpty, isTrue);
    });
  });

  test('turning it off drops the plan and keeps the time', () async {
    await enable();
    await reminders().setReminderTime(
      const ClockTime(8, 5),
      loggedToday: false,
    );
    expect(await reminders().disableDailyReminder(), isTrue);
    expect(phone.isEmpty, isTrue);
    await launch();
    expect(state().on, isFalse);
    expect(state().time, const ClockTime(8, 5));
    expect(phone.isEmpty, isTrue);
  });

  group('another time', () {
    test('moves the plan', () async {
      await enable();
      await reminders().setReminderTime(
        const ClockTime(9, 0),
        loggedToday: false,
      );
      expect('${phone.daily.first}', '2026-12-24T09:00');
      expect(phone.daily, hasLength(30));
      expect(file().readAsStringSync(), 'on 09:00');
    });

    test('can still come today if the old one was over', () async {
      now = at('2026-12-23T22:30');
      await enable();
      expect('${phone.daily.first}', '2026-12-24T21:00');
      await reminders().setReminderTime(
        const ClockTime(22, 45),
        loggedToday: false,
      );
      expect('${phone.daily.first}', '2026-12-23T22:45');
    });

    test('does not bring back a day with a record', () async {
      await enable();
      await reminders().noteLoggedToday();
      await reminders().setReminderTime(
        const ClockTime(23, 0),
        loggedToday: false,
      );
      expect('${phone.daily.first}', '2026-12-24T23:00');
    });

    test('is refused if it cannot be planned, the old one stays', () async {
      await enable();
      phone.broken = true;
      expect(
        await reminders().setReminderTime(
          const ClockTime(9, 0),
          loggedToday: false,
        ),
        isFalse,
      );
      expect(state().time, const ClockTime(21, 0));
      expect(file().readAsStringSync(), 'on 21:00');
    });
  });

  group('a record for today', () {
    test('drops only today, also after a new start', () async {
      await enable();
      await reminders().noteLoggedToday();
      expect('${phone.daily.first}', '2026-12-24T21:00');
      expect(phone.daily, hasLength(30));

      now = at('2026-12-23T20:00');
      await launch();
      expect('${phone.daily.first}', '2026-12-24T21:00');

      // Tomorrow is a day like any other.
      now = at('2026-12-24T08:00');
      await launch();
      expect('${phone.daily.first}', '2026-12-24T21:00');
      expect('${phone.daily.last}', '2027-01-22T21:00');
    });

    test('leaves the same plan as a start after the time', () async {
      await enable();
      await reminders().noteLoggedToday();
      final logged = phone.daily;
      now = at('2026-12-23T21:30');
      phone.plans.clear();
      await reminders().refresh();
      expect(phone.daily, logged);
    });

    test('plans nothing if the reminder is off', () async {
      await reminders().noteLoggedToday();
      expect(phone.isEmpty, isTrue);
      expect(file().existsSync(), isFalse);
    });
  });

  group('coming back to the app', () {
    test('moves the window', () async {
      await enable();
      now = at('2027-01-10T10:00');
      await reminders().refresh();
      expect('${phone.daily.first}', '2027-01-10T21:00');
      expect('${phone.daily.last}', '2027-02-08T21:00');
    });

    test('starts again after more than 30 days', () async {
      await enable();
      now = at('2027-03-01T10:00');
      phone.plans.clear();
      await launch();
      expect('${phone.daily.first}', '2027-03-01T21:00');
    });

    test('sees that the permission was taken away and given back', () async {
      await enable();
      phone.current = NotificationAccess.refused;
      await reminders().refresh();
      expect(state().on, isTrue);
      expect(state().access, NotificationAccess.refused);
      phone.current = NotificationAccess.granted;
      await reminders().refresh();
      expect(state().access, NotificationAccess.granted);
      expect(phone.questions, 1);
    });

    test('drops a plan that nobody asked for', () async {
      phone.plans[NotificationKind.daily] = [at('2026-12-23T21:00')];
      await reminders().refresh();
      expect(phone.isEmpty, isTrue);
    });

    test('leaves the plan alone while the choice is unknown', () async {
      await enable();
      await launch(load: false);
      expect(phone.daily, hasLength(30));
    });

    test('a damaged choice means off', () async {
      file()
        ..parent.createSync()
        ..writeAsStringSync('on 25:00');
      await launch();
      expect(state().on, isFalse);
      expect(phone.isEmpty, isTrue);
    });
  });

  group('a record for today is remembered in this process', () {
    test('when the time was over and then is to come again', () async {
      now = at('2026-12-23T21:30');
      await enable();
      await reminders().noteLoggedToday();
      await reminders().setReminderTime(
        const ClockTime(23, 0),
        loggedToday: false,
      );
      expect('${phone.daily.first}', '2026-12-24T23:00');
    });

    for (final (name, log) in [
      ('noted', () => reminders().noteLoggedToday()),
      ('told while turning it on', () => enable(loggedToday: true)),
    ]) {
      test('when it is turned off and on, $name', () async {
        await enable();
        await log();
        await reminders().disableDailyReminder();
        await enable();
        expect('${phone.daily.first}', '2026-12-24T21:00');
      });
    }

    test('when it was off at the time of the record', () async {
      await reminders().noteLoggedToday();
      await enable();
      expect('${phone.daily.first}', '2026-12-24T21:00');
    });

    test('when the plan is lost', () async {
      await enable();
      await reminders().noteLoggedToday();
      phone.plans.clear();
      await reminders().refresh();
      expect('${phone.daily.first}', '2026-12-24T21:00');
    });

    test('when an earlier process noted it', () async {
      await enable();
      await reminders().noteLoggedToday();
      await launch();
      await reminders().disableDailyReminder();
      await enable();
      expect('${phone.daily.first}', '2026-12-24T21:00');
    });

    test('until tomorrow, or until all data is deleted', () async {
      await enable();
      await reminders().noteLoggedToday();
      now = at('2026-12-24T09:00');
      await reminders().refresh();
      expect('${phone.daily.first}', '2026-12-24T21:00');

      await reminders().noteLoggedToday();
      await reminders().clear();
      await enable();
      expect('${phone.daily.first}', '2026-12-24T21:00');
    });
  });

  group('an alarm that is due but has not come yet', () {
    setUp(() async {
      await enable();
      now = at('2026-12-23T21:20');
    });

    test('stays when the app comes to the front', () async {
      await reminders().refresh();
      expect('${phone.daily.first}', '2026-12-23T21:00');
      expect(phone.daily, hasLength(30));
    });

    test('does not come back once it was shown', () async {
      phone.plans[NotificationKind.daily] = phone.daily.sublist(1);
      await reminders().refresh();
      expect('${phone.daily.first}', '2026-12-24T21:00');
    });

    test('goes with a record for today', () async {
      await reminders().noteLoggedToday();
      expect('${phone.daily.first}', '2026-12-24T21:00');
      await reminders().refresh();
      expect('${phone.daily.first}', '2026-12-24T21:00');
    });

    test('goes tomorrow', () async {
      now = at('2026-12-24T00:10');
      await reminders().refresh();
      expect('${phone.daily.first}', '2026-12-24T21:00');
    });
  });

  group('a choice that cannot be read means off', () {
    for (final (name, breakIt) in <(String, void Function())>[
      ('not UTF-8', () => file().writeAsBytesSync([0xff, 0xfe, 0x80])),
      ('no right to read', () => Process.runSync('chmod', ['0', file().path])),
      (
        'a folder in its place',
        () {
          file().deleteSync();
          Directory(file().path).createSync();
          File('${file().path}/inside').createSync();
        },
      ),
      ('not a choice', () => file().writeAsStringSync('on 25:00')),
    ]) {
      test(name, () async {
        await enable();
        breakIt();
        await launch();
        expect(state().on, isFalse);
        expect(phone.isEmpty, isTrue);
        expect(
          FileSystemEntity.typeSync(file().path),
          FileSystemEntityType.notFound,
        );
        expect(await reminders().disableDailyReminder(), isTrue);
        await enable();
        expect(file().readAsStringSync(), 'on 21:00');
      });
    }
  });

  test('a call without an answer does not block the next ones', () async {
    await enable();
    phone.silent = true;
    final watch = Stopwatch()..start();
    expect(await reminders().disableDailyReminder(), isFalse);
    expect(watch.elapsed.inSeconds, inInclusiveRange(4, 7));
    phone.silent = false;
    expect(await reminders().disableDailyReminder(), isTrue);
    expect(phone.isEmpty, isTrue);
  });

  test('another language plans both kinds again', () async {
    await enable();
    await reminders().planTrialEndReminder(Day(2027, 1, 1));
    expect(phone.subscription.map((m) => '$m'), ['2026-12-30T12:00']);
    reminders().useText(
      const NotificationText(
        title: 't',
        channel: 'c',
        daily: 'günlük',
        subscription: 'plan',
      ),
    );
    await reminders().refresh();
    expect(phone.bodies, {
      NotificationKind.daily: 'günlük',
      NotificationKind.subscription: 'plan',
    });
    expect(phone.subscription, hasLength(1));
  });

  test('a trial that ends too soon gets no reminder', () async {
    await reminders().planTrialEndReminder(Day(2026, 12, 24));
    expect(phone.isEmpty, isTrue);
    expect(phone.questions, 0);
  });

  test('clearing leaves nothing, not even the time', () async {
    await enable();
    await reminders().setReminderTime(
      const ClockTime(8, 0),
      loggedToday: false,
    );
    await reminders().planTrialEndReminder(Day(2027, 1, 1));
    await reminders().clear();
    expect(phone.isEmpty, isTrue);
    expect(file().existsSync(), isFalse);
    expect(state().on, isFalse);
    expect(state().time, const ClockTime(21, 0));
    await launch();
    expect(phone.isEmpty, isTrue);
  });
}
