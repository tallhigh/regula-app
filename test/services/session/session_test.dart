import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:regula/data/database_failure.dart';
import 'package:regula/domain/day.dart';
import 'package:regula/domain/records.dart';
import 'package:regula/services/key_vault/vault_failure.dart';
import 'package:regula/services/notifications/notification_channel.dart';
import 'package:regula/services/notifications/reminders.dart';
import 'package:regula/services/session/session.dart';

import '../../data/support.dart' show throwsFailure;
import '../key_vault/support.dart';
import '../notifications/support.dart' show testText;
import 'support.dart';

void main() {
  late TestPhone phone;
  setUp(() => phone = TestPhone());

  group('two diaries', () {
    test('nothing of one diary is in the other, both ways', () async {
      final app = await phone.launchWithTwoPins();
      final untouched = await dump(await app.unlock(otherPin));
      app.session.lock();

      await writeEverything(await app.unlock(ownPin), 'first');
      final first = await dump(app.diary);
      expect(first, hasLength(11));
      expect(first.values, everyElement(isNotEmpty));
      expect('$first', contains('note first'));
      app.session.lock();

      final other = await app.unlock(otherPin);
      expect(await dump(other), untouched);
      expect('${await dump(other)}', isNot(contains('first')));
      expect(await other.readTrackingTopics(), isEmpty);

      await writeEverything(other, 'second');
      app.session.lock();
      expect(await dump(await app.unlock(ownPin)), first);
    });

    test('the comparison sees one changed value', () async {
      final diary = (await phone.launch()).diary;
      final day = Day(2026, 5, 1);
      await diary.saveDayLog(DayLog(day: day, pain: 2, note: 'a'));
      final before = await dump(diary);
      await diary.saveDayLog(DayLog(day: day, pain: 3, note: 'a'));
      expect(await dump(diary), isNot(before));
    });

    test('the other diary starts empty with a full label list', () async {
      final app = await phone.launchWithTwoPins();
      final other = await app.unlock(otherPin);
      final rows = await dump(other);
      final filled = {
        for (final MapEntry(:key, :value) in rows.entries)
          if (value.isNotEmpty) key,
      };
      expect(filled, {'labels', 'settings'});
      expect(rows, hasLength(11));
      final otherLabels = [for (final l in await other.readLabels()) l.key];
      app.session.lock();
      final own = await app.unlock(ownPin);
      expect(otherLabels, [for (final l in await own.readLabels()) l.key]);
    });

    test('both files exist from the first start, without any PIN', () async {
      await phone.launch();
      expect(phone.diaryFiles, bothDiaries);
    });

    test('a lost or emptied file is reported, never replaced', () async {
      final app = await phone.launchWithTwoPins();
      final kept = {
        for (final s in [0, 1]) s: phone.database(s).readAsBytesSync(),
      };
      final problems = <String, Set<SessionProblem?>>{ownPin: {}, otherPin: {}};
      for (final lost in [0, 1]) {
        for (final empty in [false, true]) {
          phone.database(lost).deleteSync();
          if (empty) phone.database(lost).createSync();
          for (final digits in problems.keys) {
            final answer = await app.session.unlockWithPin(pin(digits));
            problems[digits]!.add(
              answer is UnlockFailed ? answer.problem : null,
            );
            app.session.lock();
            // Not made again, not even by the other diary.
            expect(phone.database(lost).existsSync(), empty);
          }
          phone.database(lost).writeAsBytesSync(kept[lost]!);
        }
      }
      // Each PIN fails for its own file only, and in the same way.
      expect(problems[ownPin], {null, SessionProblem.damaged});
      expect(problems[otherPin], problems[ownPin]);
    });

    test('a lost folder is reported too', () async {
      final app = await phone.launchWithTwoPins();
      app.container.dispose();
      await Future<void>.delayed(const Duration(milliseconds: 50));
      Directory('${phone.root.path}/diary').deleteSync(recursive: true);
      final again = await phone.launch();
      final answer = await again.session.unlockWithPin(pin(ownPin));
      expect((answer as UnlockFailed).problem, SessionProblem.damaged);
    });

    test('a first start that stopped half way is finished', () async {
      final app = await phone.launch();
      app.container.dispose();
      await Future<void>.delayed(const Duration(milliseconds: 50));
      // The vault was written, then the app stopped.
      for (final name in ['diary', 'settings']) {
        final folder = Directory('${phone.root.path}/$name');
        if (folder.existsSync()) folder.deleteSync(recursive: true);
      }
      expect((await phone.launch()).state, isA<SessionOpen>());
      expect(phone.diaryFiles, bothDiaries);
    });

    test('the row of the second PIN says "off" in the other diary', () async {
      final app = await phone.launchWithTwoPins();
      await app.unlock(ownPin);
      expect(await app.session.hasOtherPin(), isTrue);
      app.session.lock();
      await app.unlock(otherPin);
      expect(await app.session.hasOtherPin(), isFalse);
    });

    test('PIN changes give the same kinds of answers in both', () async {
      final app = await phone.launchWithTwoPins();
      final answers = <List<Type>>[];
      for (final digits in [ownPin, otherPin]) {
        await app.unlock(digits);
        final s = app.session;
        if (digits == ownPin) await s.removeOtherPin(pin(ownPin));
        answers.add([
          (await s.setOtherPin(pin('111222'))).runtimeType,
          (await s.setPin(
            pin('999999'),
            currentPin: pin('000000'),
          )).runtimeType,
          (await s.removeOtherPin(pin(digits))).runtimeType,
          (await s.hasOtherPin()).runtimeType,
        ]);
        // Restores the second PIN for the second round.
        if (digits == ownPin) await s.setOtherPin(pin(otherPin));
        s.lock();
        phone.store.clock += const Duration(hours: 1);
      }
      expect(answers.first, answers.last);
    });
  });

  group('start', () {
    test('with a PIN the app starts locked, also after being killed', () async {
      final app = await phone.launchWithTwoPins();
      await app.selectTimeout(LockTimeout.fiveMinutes);
      await app.unlock(ownPin);
      app.session.appLeft();
      expect(app.state, isA<SessionOpen>());

      // No dispose: the process just ends.
      final again = await phone.launch();
      expect(again.state, isA<SessionLocked>());
      expect(
        again.container.read(lockTimeoutProvider),
        LockTimeout.fiveMinutes,
      );
    });

    test('an unreadable folder never looks like a new install', () async {
      final app = await phone.launchWithTwoPins();
      app.container.dispose();
      phone.store.marker = false;
      final vault = phone.store.items['vault'];
      final folder = '${phone.root.path}/diary';
      Process.runSync('chmod', ['000', folder]);
      addTearDown(() => Process.runSync('chmod', ['700', folder]));

      final blind = await phone.launch();
      expect(blind.state, isA<SessionFailed>());
      expect(phone.store.items['vault'], vault);

      Process.runSync('chmod', ['700', folder]);
      await blind.session.retry();
      expect(blind.state, isA<SessionLocked>());
      expect(phone.store.items['vault'], vault);
    });

    test('files without a vault are reported, not replaced', () async {
      final app = await phone.launch();
      app.container.dispose();
      phone.store.items.clear();
      final again = await phone.launch();
      expect((again.state as SessionFailed).problem, SessionProblem.keyMissing);
      expect(phone.diaryFiles, bothDiaries);
    });

    test('a vault left by a removed app is replaced', () async {
      final old = await phone.launchWithTwoPins();
      old.container.dispose();
      final next = TestPhone();
      next.store.items.addAll(phone.store.items);
      final app = await next.launch();
      expect(app.state, isA<SessionOpen>());
    });

    test('a failed start can be tried again without leaving', () async {
      phone.store.locked = true;
      final app = await phone.launch();
      expect(app.state, isA<SessionFailed>());
      await app.session.retry();
      expect(app.state, isA<SessionFailed>());
      phone.store.locked = false;
      await app.session.retry();
      final diary = app.diary;
      // Harmless when nothing has failed.
      await app.session.retry();
      expect(app.diary, same(diary));
    });

    test('a locked phone is tried again on coming back', () async {
      phone.store.locked = true;
      final app = await phone.launch();
      expect((app.state as SessionFailed).problem, SessionProblem.deviceLocked);
      phone.store.locked = false;
      app.session.appLeft();
      await app.session.appReturned();
      expect(app.state, isA<SessionOpen>());
    });
  });

  group('locking', () {
    test('closes the file and makes the old diary unusable', () async {
      final app = await phone.launchWithTwoPins();
      final old = await app.unlock(ownPin);
      expect(await openFiles(phone), isNotEmpty);

      app.session.lock();
      expect(app.state, isA<SessionLocked>());
      // Without a session no privacy control works.
      expect(await app.session.setPin(pin('123123')), isA<ChangeNotAccepted>());
      expect(await app.session.eraseData(), isFalse);

      await app.unlock(otherPin);
      await expectLater(
        old.readLabels(),
        throwsFailure(DatabaseFailureKind.operation),
      );
      app.session.lock();
      await pumpEventQueue();
      await Future<void>.delayed(const Duration(milliseconds: 100));
      expect(await openFiles(phone), isEmpty);
    });

    test('a save that was under way is whole or absent', () async {
      final app = await phone.launchWithTwoPins();
      for (var i = 1; i <= 20; i++) {
        final diary = await app.unlock(ownPin);
        final day = Day(2026, 1, i);
        final save = diary
            .saveDayLog(DayLog(day: day, bleeding: Bleeding.light, note: 'n'))
            .then((_) => true, onError: (Object _) => false);
        if (i.isOdd) await Future<void>.delayed(Duration.zero);
        app.session.lock();
        final saved = await save;
        final month = await (await app.unlock(ownPin)).readMonth(2026, 1);
        final there = month.dayLogs.any((log) => log.day == day);
        expect(there || !saved, isTrue, reason: 'reported but lost');
        expect(there, month.periods.any((p) => p.range.contains(day)));
        app.session.lock();
      }
    });

    test('a lock during the unlock wins', () async {
      final app = await phone.launchWithTwoPins();
      phone.crypto.duringStretch = app.session.lock;
      expect(
        await app.session.unlockWithPin(pin(ownPin)),
        isA<UnlockInterrupted>(),
      );
      expect(app.state, isA<SessionLocked>());
      await app.unlock(ownPin);
    });

    test('immediately: locks on leaving, not on coming back', () async {
      final app = await phone.launchWithTwoPins();
      await app.unlock(ownPin);
      app.session.appLeft();
      expect(app.state, isA<SessionLocked>());
    });

    test('with a delay the platform clock decides', () async {
      final app = await phone.launchWithTwoPins();
      await app.selectTimeout(LockTimeout.oneMinute);
      for (final (away, open) in [
        (Duration.zero, true),
        (const Duration(seconds: 59), true),
        (const Duration(minutes: 1), false),
        (const Duration(days: 2), false),
        (null, false),
      ]) {
        if (app.state is SessionLocked) await app.unlock(ownPin);
        phone.away = away;
        app.session.appLeft();
        expect(app.state, isA<SessionOpen>());
        await app.session.appReturned();
        expect(app.state is SessionOpen, open, reason: '$away');
      }
    });

    test('several absences before the decision count from the first', () async {
      final app = await phone.launchWithTwoPins();
      await app.selectTimeout(LockTimeout.oneMinute);
      await app.unlock(ownPin);
      final answers = [
        const Duration(seconds: 5),
        const Duration(hours: 1),
        const Duration(seconds: 1),
      ];
      phone.askAway = () async {
        await Future<void>.delayed(const Duration(milliseconds: 5));
        return answers.removeAt(0);
      };
      late Future<void> last;
      for (var i = 0; i < 3; i++) {
        app.session
          ..appLeft()
          ..appLeft();
        last = app.session.appReturned();
      }
      // A return without an absence waits for the same answers.
      expect(app.session.appReturned(), same(last));
      await last;
      expect(answers, isEmpty);
      expect(app.state, isA<SessionLocked>());
    });

    test('without a PIN nothing locks', () async {
      final app = await phone.launch();
      app.session.appLeft();
      await app.session.appReturned();
      expect(app.state, isA<SessionOpen>());

      await app.session.setPin(pin(ownPin));
      expect(await app.session.removePin(pin(ownPin)), isA<ChangeDone>());
      app.session.appLeft();
      expect(app.state, isA<SessionOpen>());
      app.container.dispose();
      expect((await phone.launch()).state, isA<SessionOpen>());
    });

    test('wrong PIN, waiting and biometrics', () async {
      final app = await phone.launchWithTwoPins();
      final typed = pin('000000');
      final wrong = await app.session.unlockWithPin(typed);
      expect((wrong as UnlockWrongPin).wait, Duration.zero);
      expect(typed, everyElement(0));
      for (var i = 0; i < 4; i++) {
        await app.session.unlockWithPin(pin('000000'));
      }
      expect(
        await app.session.unlockWithPin(pin(ownPin)),
        isA<UnlockMustWait>(),
      );
      expect(await app.session.remainingWait(), const Duration(seconds: 30));

      phone.store.clock += const Duration(minutes: 1);
      final own = await dump(await app.unlock(ownPin));
      await app.session.enableBiometrics(promptText);
      app.session.lock();
      expect(
        await app.session.unlockWithBiometrics(promptText),
        isA<UnlockDone>(),
      );
      expect(await dump(app.diary), own);
      app.session.lock();
      phone.store.nextBiometric = BiometricOutcome.cancelled;
      final cancelled = await app.session.unlockWithBiometrics(promptText);
      expect(
        (cancelled as UnlockNoBiometrics).outcome,
        BiometricOutcome.cancelled,
      );
    });
  });

  // `contents` holds the very buffers of the sessions, see RecordingCrypto.
  group('keys are zeroed and the file is closed', () {
    late RunningApp app;
    setUp(() async {
      app = await phone.launchWithTwoPins();
      await app.unlock(ownPin);
      expect(phone.crypto.alive, hasLength(1));
      expect(await openFiles(phone), isNotEmpty);
    });

    Future<void> expectClosed() async {
      expect(phone.crypto.contents, isNotEmpty);
      expect(phone.crypto.alive, isEmpty);
      await Future<void>.delayed(const Duration(milliseconds: 150));
      expect(await openFiles(phone), isEmpty);
    }

    test('by a lock, at once', () async {
      app.session.lock();
      expect(phone.crypto.alive, isEmpty);
      await expectClosed();
    });

    test('by changing to the other diary', () async {
      final first = phone.crypto.alive.single;
      app.session.lock();
      await app.unlock(otherPin);
      expect(first, everyElement(0));
      expect(phone.crypto.alive.single, isNot(same(first)));
      expect(await openFiles(phone), hasLength(1));
    });

    test('by the end of the app', () async {
      app.container.dispose();
      await expectClosed();
    });

    test('when the vault calls the session outdated', () async {
      app.session.lock();
      await app.unlock(otherPin);
      // Another process gives the open diary a new PIN from the first one.
      final elsewhere = await TestPhone.sharing(phone).launch();
      final before = phone.crypto;
      final keys = before.alive.toList();
      await elsewhere.unlock(ownPin);
      await elsewhere.session.setOtherPin(
        pin('555666'),
        currentPin: pin(ownPin),
      );
      elsewhere.container.dispose();

      expect(
        await app.session.setPin(pin('123123'), currentPin: pin(otherPin)),
        isA<ChangeNotAccepted>(),
      );
      expect(app.state, isA<SessionLocked>());
      expect(keys.single, everyElement(0));
      await expectClosed();
    });

    test('when the diary cannot be opened', () async {
      app.session.lock();
      await expectClosed();
      for (final slot in [0, 1]) {
        phone.database(slot).writeAsStringSync('not a database ' * 400);
      }
      for (final digits in [ownPin, otherPin]) {
        final answer = await app.session.unlockWithPin(pin(digits));
        expect((answer as UnlockFailed).problem, SessionProblem.damaged);
      }
      await expectClosed();
    });

    test('by a lock during the unlock', () async {
      app.session.lock();
      phone.crypto.duringStretch = app.session.lock;
      await app.session.unlockWithPin(pin(ownPin));
      await expectClosed();
    });

    // The PIN is right and derived, the lock comes while the diary opens.
    for (final (name, open) in [
      ('while the file is opened', false),
      ('when the file is open, before the labels', true),
    ]) {
      test('by a lock $name', () async {
        app.session.lock();
        var locks = 0;
        void lock() {
          locks++;
          app.session.lock();
        }

        if (open) {
          phone.whenOpened = (_) async => lock();
        } else {
          phone.whileOpening = lock;
        }
        for (final digits in [ownPin, otherPin, ownPin]) {
          expect(
            await app.session.unlockWithPin(pin(digits)),
            isA<UnlockInterrupted>(),
          );
          expect(app.state, isA<SessionLocked>());
        }
        expect(locks, 3);
        await expectClosed();
      });
    }

    test('the copies for the database, in every way to open one', () async {
      void expectCleared(int count) {
        expect(phone.keys, hasLength(count));
        for (final key in phone.keys) {
          expect(key.toSqlLiteral, throwsStateError);
        }
        phone.keys.clear();
      }

      // First start with both files, and one unlock.
      expectCleared(3);
      expect(await app.session.eraseData(), isTrue);
      expectCleared(2);
      app.session.lock();
      await expectClosed();
      for (final slot in [0, 1]) {
        phone.database(slot).writeAsStringSync('not a database ' * 400);
      }
      expect(await app.session.unlockWithPin(pin(ownPin)), isA<UnlockFailed>());
      expectCleared(1);
    });

    test('when an erased diary cannot be set up again', () async {
      var broken = 0;
      phone.whenOpened = (diary) async {
        broken++;
        await diary.customStatement('DROP TABLE settings');
      };
      expect(await app.session.eraseData(), isFalse);
      expect(broken, 2);
      expect(app.state, isA<SessionFailed>());
      await expectClosed();

      phone.whenOpened = null;
      await app.session.retry();
      expect((await dump(await app.unlock(ownPin)))['day_logs'], isEmpty);
    });

    test('by a lock during an erasure', () async {
      final done = app.session.eraseData();
      app.session.lock();
      expect(phone.crypto.alive, isEmpty);
      await done;
      await expectClosed();
    });

    test('by an erasure that fails', () async {
      final folder = '${phone.root.path}/diary';
      final done = app.session.eraseData();
      Process.runSync('chmod', ['500', folder]);
      addTearDown(() => Process.runSync('chmod', ['700', folder]));
      expect(await done, isFalse);
      expect(app.state, isA<SessionFailed>());
      await expectClosed();

      // The erasure was decided, so trying again ends it.
      Process.runSync('chmod', ['700', folder]);
      await app.session.retry();
      expect(app.state, isA<SessionLocked>());
      final own = await dump(await app.unlock(ownPin));
      expect(own['day_logs'], isEmpty);
    });
  });

  group('delete all data', () {
    test('has its own state and says how it ended', () async {
      final app = await phone.launchWithTwoPins();
      await app.unlock(ownPin);
      expect((app.state as SessionOpen).afterErasing, isFalse);
      final done = app.session.eraseData();
      expect(app.state, isA<SessionErasing>());
      // Neither a PIN nor a face is asked for or tried meanwhile.
      final stretches = phone.crypto.stretches;
      expect(
        await app.session.unlockWithPin(pin(ownPin)),
        isA<UnlockInterrupted>(),
      );
      expect(phone.crypto.stretches, stretches);
      expect(await done, isTrue);
      expect((app.state as SessionOpen).afterErasing, isTrue);
      app.session.lock();
      await app.unlock(ownPin);
      expect((app.state as SessionOpen).afterErasing, isFalse);
    });

    test('from the other diary touches nothing else', () async {
      final app = await phone.launchWithTwoPins();
      await writeEverything(await app.unlock(ownPin), 'first');
      final first = await dump(app.diary);
      app.session.lock();
      final empty = await dump(await app.unlock(otherPin));
      await writeEverything(app.diary, 'second');
      final vault = phone.store.items['vault'];
      final files = {
        for (final s in [0, 1]) s: phone.database(s),
      };
      final before = {
        for (final f in files.entries) f.key: f.value.readAsBytesSync(),
      };

      expect(await app.session.eraseData(), isTrue);
      expect(await dump(app.diary), empty);
      expect(phone.store.items['vault'], vault);
      expect(phone.diaryFiles, bothDiaries);
      final unchanged = [
        for (final f in files.entries)
          if (_same(before[f.key]!, f.value.readAsBytesSync())) f.key,
      ];
      expect(unchanged, hasLength(1));

      app.session.lock();
      expect(await dump(await app.unlock(otherPin)), empty);
      app.session.lock();
      expect(await dump(await app.unlock(ownPin)), first);
    });

    test('from the first diary empties both, PINs and delay stay', () async {
      final app = await phone.launchWithTwoPins();
      await app.selectTimeout(LockTimeout.oneMinute);
      await writeEverything(await app.unlock(otherPin), 'second');
      app.session.lock();
      await writeEverything(await app.unlock(ownPin), 'first');

      expect(await app.session.eraseData(), isTrue);
      final own = await dump(app.diary);
      app.session.lock();
      final other = await dump(await app.unlock(otherPin));
      // Afterwards nothing tells them apart.
      expect(own, other);
      expect(own['day_logs'], isEmpty);
      expect(app.container.read(lockTimeoutProvider), LockTimeout.oneMinute);
      expect(phone.diaryFiles, bothDiaries);
    });

    test('is finished on the next start if the app stopped', () async {
      final app = await phone.launchWithTwoPins();
      await writeEverything(await app.unlock(ownPin), 'first');
      app.session.lock();
      await writeEverything(await app.unlock(otherPin), 'second');
      app.container.dispose();
      await Future<void>.delayed(const Duration(milliseconds: 100));

      // Stopped right after the decision, with side files lying around.
      File('${phone.root.path}/diary/erasing').writeAsStringSync('01');
      for (final name in ['0.db-wal', '0.db-shm', '1.db-journal']) {
        File('${phone.root.path}/diary/$name').writeAsStringSync('left over');
      }
      final again = await phone.launch();
      expect(again.state, isA<SessionLocked>());
      expect(phone.diaryFiles, ['erasing']);

      final other = await dump(await again.unlock(otherPin));
      expect(other['day_logs'], isEmpty);
      again.session.lock();
      expect(await dump(await again.unlock(ownPin)), other);
      expect(phone.diaryFiles, bothDiaries);
    });

    for (final digits in [ownPin, otherPin]) {
      final diary = digits == ownPin ? 'first' : 'other';

      test('takes the reminders with it, $diary diary', () async {
        final app = await phone.launchWithTwoPins();
        await app.unlock(digits);
        await app.planReminders();
        expect(phone.notifications.daily, hasLength(30));
        expect(phone.notifications.subscription, hasLength(1));

        expect(await app.session.eraseData(), isTrue);
        expect(phone.notifications.isEmpty, isTrue);
        expect(phone.notifications.clears, 1);
        expect(app.container.read(remindersProvider).on, isFalse);
        expect(phone.diaryFiles, bothDiaries);
        final settings = Directory('${phone.root.path}/settings').listSync();
        expect(
          settings.map((file) => file.path.split('/').last),
          isNot(contains('reminder')),
        );

        // And the next start does not bring them back.
        app.container.dispose();
        final again = await phone.launch();
        again.reminders.useText(testText);
        await again.reminders.refresh();
        expect(phone.notifications.isEmpty, isTrue);
      });

      test('clears them later if that failed, $diary diary', () async {
        final app = await phone.launchWithTwoPins();
        await app.unlock(digits);
        await app.planReminders();
        phone.notifications.broken = true;
        expect(await app.session.eraseData(), isTrue);
        expect(phone.notifications.isEmpty, isFalse);
        expect(phone.diaryFiles, [...bothDiaries, 'erasing']);

        phone.notifications.broken = false;
        app.container.dispose();
        await phone.launch();
        expect(phone.notifications.isEmpty, isTrue);
        expect(phone.diaryFiles, bothDiaries);
      });
    }

    group('with reminders that could not be cleared', () {
      late RunningApp app;
      setUp(() async {
        app = await phone.launchWithTwoPins();
        await app.unlock(ownPin);
        await app.planReminders();
      });

      Future<void> expectNewChoiceStays() async {
        expect(
          await app.reminders.enableDailyReminder(loggedToday: false),
          ReminderChange.done,
        );
        expect(phone.notifications.daily, hasLength(30));
        expect(phone.notifications.subscription, isEmpty);
        expect(phone.diaryFiles, bothDiaries);
        app.container.dispose();
        final again = await phone.launch();
        expect(again.container.read(remindersProvider).on, isTrue);
        expect(phone.notifications.daily, hasLength(30));
      }

      test('a later choice clears them first and stays', () async {
        phone.notifications.broken = true;
        expect(await app.session.eraseData(), isTrue);
        phone.notifications.broken = false;
        await expectNewChoiceStays();
      });

      test('coming back to the app clears them, plans nothing', () async {
        phone.notifications.broken = true;
        await app.session.eraseData();
        await app.reminders.refresh();
        expect(phone.notifications.subscription, hasLength(1));
        phone.notifications
          ..broken = false
          ..bodies.clear();
        await app.reminders.refresh();
        expect(phone.notifications.isEmpty, isTrue);
        expect(phone.notifications.bodies.keys, [NotificationKind.daily]);
        expect(phone.diaryFiles, bothDiaries);
        await expectNewChoiceStays();
      });

      test('nothing is planned while they cannot be cleared', () async {
        phone.notifications.clearBroken = true;
        await app.session.eraseData();
        phone.notifications
          ..plans.clear()
          ..bodies.clear();
        await app.reminders.refresh();
        await app.reminders.planTrialEndReminder(Day(2027, 1, 20));
        expect(
          await app.reminders.enableDailyReminder(loggedToday: false),
          ReminderChange.failed,
        );
        expect(phone.notifications.bodies, isEmpty);
        expect(phone.diaryFiles, contains('erasing'));
        phone.notifications.clearBroken = false;
        await expectNewChoiceStays();
      });

      test('five seconds in all, whatever else waits for the phone', () async {
        phone.notifications.silent = true;
        unawaited(app.reminders.refresh());
        final watch = Stopwatch()..start();
        expect(await app.session.eraseData(), isTrue);
        expect(watch.elapsed.inSeconds, inInclusiveRange(4, 7));
        phone.notifications.silent = false;
      });

      test('and a phone without an answer costs five seconds', () async {
        phone.notifications.silent = true;
        final watch = Stopwatch()..start();
        expect(await app.session.eraseData(), isTrue);
        expect(watch.elapsed.inSeconds, inInclusiveRange(4, 7));
        expect(phone.diaryFiles, contains('erasing'));
        phone.notifications.silent = false;
        expect(
          await app.reminders.disableDailyReminder().timeout(
            const Duration(seconds: 7),
          ),
          isTrue,
        );
        expect(phone.notifications.isEmpty, isTrue);
        await expectNewChoiceStays();
      });
    });

    for (final mark in ['xyz', '', '0x', 'r1']) {
      test('keeps everything closed with the mark "$mark"', () async {
        final app = await phone.launchWithTwoPins();
        app.container.dispose();
        File('${phone.root.path}/diary/erasing').writeAsStringSync(mark);
        final again = await phone.launch();
        // A PIN is asked for first, so that starting over can follow.
        expect(again.state, isA<SessionLocked>());
        for (final digits in [ownPin, otherPin]) {
          final answer = await again.session.unlockWithPin(pin(digits));
          expect((answer as UnlockFailed).problem, SessionProblem.damaged);
        }
        expect(again.state, isA<SessionLocked>());
        expect(phone.diaryFiles, [...bothDiaries, 'erasing']);
      });
    }

    test('clears the reminders once, not again for a late diary', () async {
      final app = await phone.launchWithTwoPins();
      await app.unlock(ownPin);
      await app.planReminders();
      app.container.dispose();
      // Stopped right after the decision.
      File('${phone.root.path}/diary/erasing').writeAsStringSync('01r');

      final again = await phone.launch();
      expect(phone.notifications.isEmpty, isTrue);
      await again.unlock(otherPin);
      await again.planReminders();
      again.container.dispose();
      // The first diary has not been opened since, so its mark is still there.
      expect(phone.diaryFiles, contains('erasing'));
      await phone.launch();
      expect(phone.notifications.daily, hasLength(30));
      expect(phone.notifications.clears, 1);
    });

    test('goes on if the app is locked meanwhile', () async {
      final app = await phone.launchWithTwoPins();
      await writeEverything(await app.unlock(ownPin), 'first');
      final done = app.session.eraseData();
      app.session.lock();
      await done;
      expect(app.state, isA<SessionLocked>());
      expect(phone.diaryFiles, bothDiaries);
      expect((await dump(await app.unlock(ownPin)))['day_logs'], isEmpty);
    });
  });

  test('no text of the session tells anything', () async {
    final app = await phone.launchWithTwoPins();
    await app.unlock(otherPin);
    expect('${app.state}', "Instance of 'SessionOpen'");
    expect('${app.session}', "Instance of 'SessionController'");
    expect('${VaultFailure.missing}', 'VaultFailure.missing');
  });
}

bool _same(List<int> a, List<int> b) =>
    a.length == b.length &&
    Iterable<int>.generate(a.length).every((i) => a[i] == b[i]);

/// Files of the diaries this process holds open.
Future<List<String>> openFiles(TestPhone phone) async {
  final result = await Process.run('lsof', ['-p', '$pid', '-Fn']);
  return [
    for (final line in '${result.stdout}'.split('\n'))
      if (line.contains(phone.root.path.split('/').last)) line,
  ];
}
