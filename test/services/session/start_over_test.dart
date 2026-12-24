import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:regula/domain/day.dart';
import 'package:regula/domain/records.dart';
import 'package:regula/services/session/diary_files.dart';
import 'package:regula/services/session/session.dart';

import '../key_vault/support.dart';
import 'support.dart';

/// Going on with an empty diary after one is lost. Design: `docs/session.md`,
/// Baştan başlama.
void main() {
  late TestPhone phone;
  setUp(() => phone = TestPhone());

  /// Every way to lose the diary in a slot.
  final losses = <String, void Function(TestPhone phone, int slot)>{
    'a lost database': (p, s) => p.database(s).deleteSync(),
    'an empty database': (p, s) => p.database(s).writeAsBytesSync([]),
    'a database of one byte': (p, s) => p.database(s).writeAsBytesSync([83]),
    for (final length in [2, 15, 16, 17])
      'a database of $length bytes': (p, s) => p
          .database(s)
          .writeAsBytesSync(p.database(s).readAsBytesSync().sublist(0, length)),
    'a broken database': (p, s) =>
        p.database(s).writeAsStringSync('not a database ' * 400),
    'a changed database': (p, s) => _flip(p.database(s), 50),
    'a cut database': (p, s) {
      final bytes = p.database(s).readAsBytesSync();
      p.database(s).writeAsBytesSync(bytes.sublist(0, bytes.length ~/ 2));
    },
    'a lost key': (p, s) => p.sealedKey(s).deleteSync(),
    'an empty key': (p, s) => p.sealedKey(s).writeAsBytesSync([]),
    'a broken key': (p, s) => _flip(p.sealedKey(s), 40),
    'a key of version 0': (p, s) => _setVersion(p.sealedKey(s), 0),
    'a lost pair': (p, s) {
      p.database(s).deleteSync();
      p.sealedKey(s).deleteSync();
    },
    'a broken pair': (p, s) {
      _flip(p.database(s), 50);
      _flip(p.sealedKey(s), 40);
    },
  };

  /// Two filled diaries, both PINs, locked. The slots by PIN.
  Future<(RunningApp, Map<String, int>)> filled() async {
    final app = await phone.launchWithTwoPins();
    final slots = <String, int>{};
    for (final digits in [ownPin, otherPin]) {
      await writeEverything(await app.unlock(digits), 'secret');
      slots[digits] = phone.openings.last.$1;
      app.session.lock();
    }
    await _settled();
    return (app, slots);
  }

  for (final MapEntry(key: name, value: lose) in losses.entries) {
    test('$name: empty again, the same in both diaries', () async {
      final (first, slots) = await filled();
      first.container.dispose();
      final sound = TestPhone.stopped(phone);
      final seen = <String>[];
      for (final MapEntry(key: digits, value: slot) in slots.entries) {
        phone = TestPhone.stopped(sound);
        lose(phone, slot);
        final before = _files(phone);
        final app = await phone.launch();
        expect(app.state, isA<SessionLocked>());

        final failed = await app.session.unlockWithPin(pin(digits));
        // Opening alone changes nothing.
        expect(_files(phone), before);
        phone.openings.clear();
        final vault = {...phone.store.items};
        final stretches = phone.crypto.stretches;
        final typed = pin(digits);
        final answer = await app.session.startOver(typed);
        expect(typed, everyElement(0));

        final rows = await dump(app.diary);
        expect('$rows', isNot(contains('secret')));
        // The introduction stays closed.
        expect(await app.diary.isWelcomeOpen(), isFalse);
        final after = _files(phone);
        for (final end in ['db', 'key']) {
          final other = '${1 - slot}.$end';
          expect(after[other], before[other], reason: other);
          expect(after['$slot.$end'], isNot(sound.bytes('$slot.$end')));
        }
        expect(phone.store.items['vault'], vault['vault']);
        expect(phone.notifications.clears, 0);
        seen.add(
          [
            (failed as UnlockFailed).problem,
            answer.runtimeType,
            (app.state as SessionOpen).afterErasing,
            phone.crypto.stretches - stretches,
            // Only the own slot is opened: at most one try and the new file.
            for (final (at, _) in phone.openings) at == slot,
            for (final MapEntry(:key, :value) in after.entries)
              if (key.startsWith('$slot'))
                '${key.substring(1)} ${value.length}',
            phone.diaryFiles.length,
            for (final MapEntry(:key, :value) in rows.entries)
              '$key ${value.length}',
          ].join(', '),
        );

        // It stays usable, and the other diary knows nothing of all this.
        await app.diary.saveDayLog(DayLog(day: Day(2026, 12, 1), note: 'new'));
        app.session.lock();
        await _settled();
        app.container.dispose();
        final again = await phone.launch();
        final other = digits == ownPin ? otherPin : ownPin;
        final text = '${await dump(await again.unlock(other))}';
        expect(text, contains('note secret'));
        expect((again.state as SessionOpen).afterErasing, isFalse);
        again.session.lock();
        expect('${await dump(await again.unlock(digits))}', contains('new'));
        expect(phone.diaryFiles, bothDiaries);
        expect(phone.crypto.contents, isNotEmpty);
        expect(phone.keyCrypto.alive, isEmpty);
      }
      expect(seen.first, seen.last);
      expect(
        seen.first,
        startsWith('SessionProblem.damaged, UnlockDone, true'),
      );
    });

    test('$name: without a PIN', () async {
      final app = await phone.launch();
      await writeEverything(app.diary, 'secret');
      // The first opening on the first start is the one of the open diary.
      final slot = phone.openings.first.$1;
      app.container.dispose();
      await _settled();
      lose(phone, slot);
      final other = phone.bytes('${1 - slot}.db');

      final again = await phone.launch();
      expect((again.state as SessionFailed).problem, SessionProblem.damaged);
      expect(await again.session.startOver(), isA<UnlockDone>());
      expect((again.state as SessionOpen).afterErasing, isTrue);
      expect('${await dump(again.diary)}', isNot(contains('secret')));
      expect(phone.bytes('${1 - slot}.db'), other);
      expect(phone.diaryFiles, bothDiaries);
      again.container.dispose();
      expect((await phone.launch()).state, isA<SessionOpen>());
    });
  }

  test('a lost folder: each PIN brings back its own diary only', () async {
    for (final digits in [ownPin, otherPin]) {
      phone = TestPhone();
      final (app, slots) = await filled();
      Directory('${phone.root.path}/diary').deleteSync(recursive: true);
      expect(await app.session.startOver(pin(digits)), isA<UnlockDone>());
      final slot = slots[digits]!;
      expect(phone.diaryFiles, ['$slot.db', '$slot.key']);
      app.session.lock();
      // The other one fails as before, until its own PIN starts over.
      final other = digits == ownPin ? otherPin : ownPin;
      expect(await _problem(app, other), SessionProblem.damaged);
      expect(await app.session.startOver(pin(other)), isA<UnlockDone>());
      expect(phone.diaryFiles, bothDiaries);
    }
  });

  group('a sound diary is never erased', () {
    late RunningApp app;
    late Map<String, int> slots;
    late Map<String, Uint8List> before;
    setUp(() async {
      (app, slots) = await filled();
      before = _files(phone);
    });

    Future<void> expectUntouched() async {
      app.session.lock();
      await _settled();
      expect(_files(phone), before);
    }

    test('while it is open', () async {
      for (final digits in slots.keys) {
        final diary = await app.unlock(digits);
        for (final typed in [pin(digits), null]) {
          expect(await app.session.startOver(typed), isA<UnlockInterrupted>());
        }
        expect(app.diary, same(diary));
        await expectUntouched();
      }
    });

    test('while it is locked: it just opens', () async {
      for (final digits in slots.keys) {
        expect(await app.session.startOver(pin(digits)), isA<UnlockDone>());
        expect((app.state as SessionOpen).afterErasing, isFalse);
        expect('${await dump(app.diary)}', contains('note secret'));
        await expectUntouched();
      }
    });

    test('if the file is back before the call or during it', () async {
      for (final MapEntry(key: digits, value: slot) in slots.entries) {
        for (final late in [false, true]) {
          void bringBack() =>
              phone.database(slot).writeAsBytesSync(before['$slot.db']!);
          _flip(phone.database(slot), 50);
          expect(await _problem(app, digits), SessionProblem.damaged);
          if (late) {
            phone.whileOpening = bringBack;
          } else {
            bringBack();
          }
          expect(await app.session.startOver(pin(digits)), isA<UnlockDone>());
          phone.whileOpening = null;
          expect((app.state as SessionOpen).afterErasing, isFalse);
          await expectUntouched();
        }
      }
    });

    test('with the PIN of the diary that is not damaged', () async {
      for (final digits in slots.keys) {
        final other = digits == ownPin ? otherPin : ownPin;
        final file = phone.database(slots[other]!);
        _flip(file, 50);
        final now = _files(phone);
        expect(await app.session.startOver(pin(digits)), isA<UnlockDone>());
        expect((app.state as SessionOpen).afterErasing, isFalse);
        app.session.lock();
        await _settled();
        expect(_files(phone), now);
        _flip(file, 50);
      }
    });

    test('for any other problem', () async {
      for (final MapEntry(key: digits, value: slot) in slots.entries) {
        // Written by a newer version.
        final diary = await app.unlock(digits);
        await diary.customStatement('PRAGMA user_version = 99');
        app.session.lock();
        await _settled();
        final newer = _files(phone);
        final answer = await app.session.startOver(pin(digits));
        expect((answer as UnlockFailed).problem, SessionProblem.newerVersion);
        expect(_files(phone), newer);
        phone.database(slot).writeAsBytesSync(before['$slot.db']!);

        // Cannot be read now. Not the same as lost.
        final folder = '${phone.root.path}/diary';
        for (final path in [folder, '$folder/$slot.db', '$folder/$slot.key']) {
          final mode = path == folder ? '700' : '600';
          Process.runSync('chmod', ['000', path]);
          final blind = await app.session.startOver(pin(digits));
          Process.runSync('chmod', [mode, path]);
          expect(
            (blind as UnlockFailed).problem,
            SessionProblem.storage,
            reason: path,
          );
          await expectUntouched();
        }

        // The vault is what cannot be read.
        phone.store.damagedItem = 'vault';
        final shut = await app.session.startOver(pin(digits));
        expect((shut as UnlockFailed).problem, SessionProblem.damaged);
        phone.store.damagedItem = null;
        phone.store.locked = true;
        final asleep = await app.session.startOver(pin(digits));
        expect((asleep as UnlockFailed).problem, SessionProblem.deviceLocked);
        phone.store.locked = false;
        await expectUntouched();
      }
    });
  });

  test('a key of a newer version is not damaged, its diary stays', () async {
    final (app, slots) = await filled();
    for (final MapEntry(key: digits, value: slot) in slots.entries) {
      final file = phone.sealedKey(slot);
      final old = file.readAsBytesSync();
      for (final length in [1, old.length, 120]) {
        file.writeAsBytesSync(Uint8List(length)..[0] = 2);
        final before = _files(phone);
        expect(await _problem(app, digits), SessionProblem.newerVersion);
        final answer = await app.session.startOver(pin(digits));
        expect((answer as UnlockFailed).problem, SessionProblem.newerVersion);
        expect(_files(phone), before);
      }
      file.writeAsBytesSync(old);
    }
  });

  // A link into a closed folder: it is listed, but `stat` fails, and
  // `existsSync` answers "no".
  test('a file whose state cannot be read is not a lost one', () async {
    final (app, slots) = await filled();
    final hidden = Directory('${phone.root.path}/hidden')..createSync();
    void close(String mode) => Process.runSync('chmod', [mode, hidden.path]);
    addTearDown(() => close('700'));
    for (final MapEntry(key: digits, value: slot) in slots.entries) {
      for (final (path, content) in [
        ('diary/$slot.db', null),
        ('diary/$slot.key', null),
        ('diary/erasing', '$slot'),
        ('settings/diaries_made', ''),
      ]) {
        final file = File('${phone.root.path}/$path');
        final lost = phone.database(slot);
        final sound = lost.readAsBytesSync();
        if (content != null) file.writeAsStringSync(content);
        final target = file.renameSync('${hidden.path}/file').path;
        Link(file.path).createSync(target);
        // Only then the mark of the files is asked for.
        if (path.startsWith('settings')) lost.deleteSync();
        close('000');
        expect(file.existsSync(), isFalse);
        final names = phone.diaryFiles;

        // The name alone is the mark. It is there, so the diary is lost and
        // not made again in silence.
        final made = path.startsWith('settings');
        expect(
          await _problem(app, digits),
          made ? SessionProblem.damaged : SessionProblem.storage,
          reason: path,
        );
        if (!made) {
          final answer = await app.session.startOver(pin(digits));
          expect(
            (answer as UnlockFailed).problem,
            SessionProblem.storage,
            reason: path,
          );
        }
        expect(phone.diaryFiles, names, reason: path);
        expect(FileSystemEntity.isLinkSync(file.path), isTrue, reason: path);

        close('700');
        Link(file.path).deleteSync();
        File(target).renameSync(file.path);
        if (path == 'diary/erasing') file.deleteSync();
        if (!lost.existsSync()) lost.writeAsBytesSync(sound);
        expect('${await dump(await app.unlock(digits))}', contains('secret'));
        app.session.lock();
        await _settled();
      }
    }
  });

  test('the PIN is zeroed however it ends', () async {
    final (app, slots) = await filled();
    Future<void> expectZeroed(
      String digits,
      TypeMatcher<UnlockAttempt> answer,
    ) async {
      final typed = pin(digits);
      expect(await app.session.startOver(typed), answer);
      expect(typed, everyElement(0), reason: '$answer');
    }

    for (final digits in slots.keys) {
      await app.unlock(digits);
      await expectZeroed(digits, isA<UnlockInterrupted>());
      app.session.lock();
      // Locked again while it still waits for its turn.
      final typed = pin(digits);
      final answer = app.session.startOver(typed);
      app.session.lock();
      expect(await answer, isA<UnlockInterrupted>());
      expect(typed, everyElement(0));
    }
    phone.store.damagedItem = 'vault';
    await expectZeroed(ownPin, isA<UnlockFailed>());
    phone.store.damagedItem = null;
    for (var i = 0; i < 5; i++) {
      await expectZeroed('000000', isA<UnlockWrongPin>());
    }
    await expectZeroed(ownPin, isA<UnlockMustWait>());
  });

  test('a failed erasure can be "damaged" while a PIN is set', () async {
    for (final digits in [ownPin, otherPin]) {
      phone = TestPhone();
      final (app, _) = await filled();
      await app.unlock(digits);
      phone.whileOpening = () => throw SessionProblem.damaged;
      expect(await app.session.eraseData(), isFalse);
      phone.whileOpening = null;
      expect((app.state as SessionFailed).problem, SessionProblem.damaged);
      expect(await app.session.startOver(), isA<UnlockInterrupted>());
      expect(app.state, isA<SessionFailed>());
      await app.session.retry();
      expect(app.state, isA<SessionLocked>());
      final text = '${await dump(await app.unlock(digits))}';
      expect(text, isNot(contains('secret')));
    }
  });

  test('a damaged diary stays without the right PIN', () async {
    final (app, slots) = await filled();
    _flip(phone.database(slots[ownPin]!), 50);
    _flip(phone.database(slots[otherPin]!), 50);
    final before = _files(phone);
    final wrong = await app.session.startOver(pin('000000'));
    expect((wrong as UnlockWrongPin).wait, Duration.zero);
    expect(await app.session.startOver(), isA<UnlockInterrupted>());
    for (var i = 0; i < 4; i++) {
      await app.session.startOver(pin('000000'));
    }
    // The same counter as the lock screen.
    for (final digits in slots.keys) {
      expect(await app.session.startOver(pin(digits)), isA<UnlockMustWait>());
    }
    expect(app.state, isA<SessionLocked>());
    expect(_files(phone), before);
  });

  test('a lock before the decision keeps the file, after it ends it', () async {
    final (app, slots) = await filled();
    for (final MapEntry(key: digits, value: slot) in slots.entries) {
      _flip(phone.database(slot), 50);
      final before = _files(phone);
      phone.crypto.duringStretch = app.session.lock;
      expect(
        await app.session.startOver(pin(digits)),
        isA<UnlockInterrupted>(),
      );
      phone.whileOpening = app.session.lock;
      expect(await app.session.startOver(pin(digits)), isA<UnlockFailed>());
      expect(_files(phone), before);

      phone
        ..whileOpening = null
        ..whenOpened = (_) async => app.session.lock();
      expect(
        await app.session.startOver(pin(digits)),
        isA<UnlockInterrupted>(),
      );
      phone.whenOpened = null;
      expect(app.state, isA<SessionLocked>());
      expect(phone.crypto.alive, isEmpty);
      final text = '${await dump(await app.unlock(digits))}';
      expect(text, isNot(contains('secret')));
      app.session.lock();
      await _settled();
      expect(phone.diaryFiles, bothDiaries);
    }
  });

  test('a phone that cannot write keeps what is there', () async {
    final (app, slots) = await filled();
    final folder = '${phone.root.path}/diary';
    addTearDown(() => Process.runSync('chmod', ['700', folder]));
    for (final MapEntry(key: digits, value: slot) in slots.entries) {
      phone.database(slot).writeAsBytesSync([]);
      final before = _files(phone);
      Process.runSync('chmod', ['500', folder]);
      final answer = await app.session.startOver(pin(digits));
      Process.runSync('chmod', ['700', folder]);
      expect((answer as UnlockFailed).problem, SessionProblem.storage);
      expect(_files(phone), before);
      expect(await _problem(app, digits), SessionProblem.damaged);
      expect(await app.session.startOver(pin(digits)), isA<UnlockDone>());
      app.session.lock();
    }
  });

  group('starting over that stops', () {
    for (final digits in [ownPin, otherPin]) {
      final diary = digits == ownPin ? 'first' : 'other';

      test('anywhere is damaged as before or empty, $diary diary', () async {
        final (app, slots) = await filled();
        final slot = slots[digits]!;
        final other = digits == ownPin ? otherPin : ownPin;
        _flip(phone.database(slot), 50);
        final old = TestPhone.stopped(phone);

        // Real states first, then the ones between them.
        final states = <String, TestPhone>{};
        var openings = 0;
        phone
          ..whileOpening = () {
            states['opening ${openings++}'] = TestPhone.stopped(phone);
          }
          ..whenOpened = (_) async {
            states['opened'] = TestPhone.stopped(phone);
          };
        expect(await app.session.startOver(pin(digits)), isA<UnlockDone>());
        phone
          ..whileOpening = null
          ..whenOpened = null;
        expect(states.keys, ['opening 0', 'opening 1', 'opened']);
        app.session.lock();
        await _settled();
        final done = TestPhone.stopped(phone);

        void add(String name, TestPhone from, void Function(TestPhone p) edit) {
          final state = states[name] = TestPhone.stopped(from);
          edit(state);
        }

        void mark(TestPhone p, [String end = '']) =>
            File('${p.root.path}/diary/erasing$end').writeAsStringSync('$slot');
        add('mark not named yet', old, (p) => mark(p, '.new'));
        add('decided', old, mark);
        add('key deleted', old, (p) {
          mark(p);
          p.sealedKey(slot).deleteSync();
        });
        add('both deleted', old, (p) {
          mark(p);
          p.sealedKey(slot).deleteSync();
          p.database(slot).deleteSync();
        });
        add('half a key written', old, (p) {
          mark(p);
          p.sealedKey(slot).deleteSync();
          p.database(slot).deleteSync();
          File('${p.sealedKey(slot).path}.new').writeAsBytesSync([1, 2, 3]);
        });
        add('an empty database', done, (p) {
          mark(p);
          p.database(slot).writeAsBytesSync([]);
        });
        add('ready, still marked', done, mark);
        add('done', done, (_) {});

        const undecided = {'opening 0', 'mark not named yet'};
        for (final MapEntry(key: name, value: state) in states.entries) {
          for (final order in [
            [ownPin, otherPin],
            [otherPin, ownPin],
          ]) {
            final again = TestPhone.stopped(state);
            final next = await again.launch();
            expect(next.state, isA<SessionLocked>(), reason: name);
            for (final typed in order) {
              if (typed == digits && undecided.contains(name)) {
                expect(
                  await _problem(next, typed),
                  SessionProblem.damaged,
                  reason: name,
                );
                expect(again.bytes('$slot.db'), old.bytes('$slot.db'));
                expect(
                  await next.session.startOver(pin(typed)),
                  isA<UnlockDone>(),
                );
              } else {
                await next.unlock(typed);
              }
              expect(
                '${await dump(next.diary)}'.contains('secret'),
                typed == other,
                reason: name,
              );
              next.session.lock();
            }
            await _settled();
            for (final end in ['db', 'key']) {
              final file = '${1 - slot}.$end';
              expect(again.bytes(file), old.bytes(file), reason: name);
            }
            expect(
              again.diaryFiles.where((file) => file != 'erasing.new'),
              bothDiaries,
              reason: name,
            );
            next.container.dispose();
          }
        }
      });

      test('with an unknown mark empties both, $diary diary', () async {
        final (app, _) = await filled();
        app.container.dispose();
        File('${phone.root.path}/diary/erasing').writeAsStringSync('?');
        final old = TestPhone.stopped(phone);
        final states = <TestPhone>[];
        final next = await phone.launch();
        phone
          ..whileOpening = (() => states.add(TestPhone.stopped(phone)))
          ..whenOpened = (_) async => states.add(TestPhone.stopped(phone));
        expect(await next.session.startOver(pin(digits)), isA<UnlockDone>());
        // First a look at each diary the PIN can open, then the new files.
        final undecided = [
          for (final state in states)
            if (DiaryFiles(state.root).erasingUnknown) state,
        ];
        expect(undecided, hasLength(digits == ownPin ? 4 : 2));
        expect(states, hasLength(2 * undecided.length));
        for (final state in undecided) {
          for (final file in bothDiaries) {
            expect(state.bytes(file), old.bytes(file), reason: file);
          }
          final again = await state.launch();
          expect(await _problem(again, digits), SessionProblem.damaged);
        }
        for (final state in states.skip(undecided.length)) {
          // Decided, and the mark stays until every new file is ready.
          expect(DiaryFiles(state.root).erasing, isNotEmpty);
          final again = await state.launch();
          for (final typed in [otherPin, ownPin]) {
            expect(
              '${await dump(await again.unlock(typed))}',
              isNot(contains('secret')),
            );
            again.session.lock();
          }
          await _settled();
          expect(state.diaryFiles, bothDiaries);
        }
      });
    }
  });

  group('an unknown erasure mark', () {
    final marks = <String, List<int>>{
      'empty': [],
      'text': 'xyz'.codeUnits,
      'bytes that are no text': [0xff, 0xfe, 0x80],
    };
    for (final MapEntry(key: name, value: mark) in marks.entries) {
      test('$name: keeps both closed, either PIN empties both', () async {
        final (app, slots) = await filled();
        await app.unlock(ownPin);
        await app.planReminders();
        app.container.dispose();
        await _settled();
        File('${phone.root.path}/diary/erasing').writeAsBytesSync(mark);
        final marked = TestPhone.stopped(phone);
        final seen = <String>[];
        for (final digits in slots.keys) {
          phone = TestPhone.stopped(marked);
          final next = await phone.launch();
          final before = _files(phone);
          expect(next.state, isA<SessionLocked>());
          for (final typed in slots.keys) {
            expect(await _problem(next, typed), SessionProblem.damaged);
          }
          expect(await next.session.startOver(), isA<UnlockInterrupted>());
          expect(_files(phone), before);

          final answer = await next.session.startOver(pin(digits));
          final own = await dump(next.diary);
          seen.add(
            [
              answer.runtimeType,
              (next.state as SessionOpen).afterErasing,
              phone.notifications.clears,
              own,
            ].join(', '),
          );
          expect('$own', isNot(contains('secret')));
          // Not one byte of the old diaries is left, whichever PIN it was.
          for (final file in bothDiaries) {
            if (phone.diaryFiles.contains(file)) {
              expect(phone.bytes(file), isNot(marked.bytes(file)));
            }
          }
          next.session.lock();
          final other = digits == ownPin ? otherPin : ownPin;
          expect(await dump(await next.unlock(other)), own);
          next.session.lock();
          await _settled();
          expect(phone.diaryFiles, bothDiaries);
        }
        expect(seen.first, seen.last);
        expect(seen.first, startsWith('UnlockDone, true, 1, '));
      });
    }

    test('without a PIN', () async {
      final app = await phone.launch();
      await writeEverything(app.diary, 'secret');
      app.container.dispose();
      await _settled();
      File('${phone.root.path}/diary/erasing').writeAsStringSync('?');
      final next = await phone.launch();
      expect((next.state as SessionFailed).problem, SessionProblem.damaged);
      expect(await next.session.startOver(), isA<UnlockDone>());
      expect('${await dump(next.diary)}', isNot(contains('secret')));
      expect(phone.diaryFiles, bothDiaries);
    });
  });

  group('next to a newer version', () {
    late Map<String, int> slots;
    late TestPhone sound;
    setUp(() async {
      final (app, found) = await filled();
      slots = found;
      app.container.dispose();
      sound = TestPhone.stopped(phone);
    });

    void mark(String text) =>
        File('${phone.root.path}/diary/erasing').writeAsStringSync(text);

    Future<void> setUserVersion(String digits) async {
      final app = await phone.launch();
      final diary = await app.unlock(digits);
      await diary.customStatement('PRAGMA user_version = 99');
      app.session.lock();
      await _settled();
      app.container.dispose();
    }

    Future<void> expectRefused(String digits, String reason) async {
      final before = _files(phone);
      final app = await phone.launch();
      final answer = await app.session.startOver(pin(digits));
      expect(
        (answer as UnlockFailed).problem,
        SessionProblem.newerVersion,
        reason: reason,
      );
      expect(app.state, isA<SessionLocked>());
      await _settled();
      expect(_files(phone), before, reason: reason);
      expect(phone.notifications.clears, 0);
      app.container.dispose();
    }

    test('its mark deletes nothing', () async {
      for (final text in ['v', 'v2 01r', 'v01']) {
        for (final digits in slots.keys) {
          phone = TestPhone.stopped(sound);
          mark(text);
          final app = await phone.launch();
          expect(app.state, isA<SessionLocked>());
          expect(await _problem(app, digits), SessionProblem.newerVersion);
          app.container.dispose();
          await expectRefused(digits, text);
        }
      }
    });

    test('its mark without a PIN', () async {
      phone = TestPhone();
      (await phone.launch()).container.dispose();
      await _settled();
      mark('v2');
      final before = _files(phone);
      final app = await phone.launch();
      expect((app.state as SessionFailed).problem, SessionProblem.newerVersion);
      expect(await app.session.startOver(), isA<UnlockInterrupted>());
      expect(_files(phone), before);
    });

    test('an unknown mark deletes no key of it, from either PIN', () async {
      for (final digits in slots.keys) {
        for (final slot in [0, 1]) {
          phone = TestPhone.stopped(sound);
          _setVersion(phone.sealedKey(slot), 2);
          mark('?');
          await expectRefused(digits, 'slot $slot');
        }
      }
    });

    test('an unknown mark deletes no diary of it that can be read', () async {
      for (final (newer, digits) in [
        (ownPin, ownPin),
        (otherPin, otherPin),
        // The first diary holds the key of the other one.
        (otherPin, ownPin),
      ]) {
        phone = TestPhone.stopped(sound);
        await setUserVersion(newer);
        mark('?');
        await expectRefused(digits, '$newer, $digits');
      }
    });

    // The limit that `docs/session.md` names.
    test('the other diary cannot read the version of the first', () async {
      await setUserVersion(ownPin);
      mark('?');
      final app = await phone.launch();
      expect(await app.session.startOver(pin(otherPin)), isA<UnlockDone>());
      app.session.lock();
      final own = await dump(await app.unlock(ownPin));
      expect('$own', isNot(contains('secret')));
    });

    test('an unknown mark waits for a file that cannot be read now', () async {
      for (final MapEntry(key: digits, value: slot) in slots.entries) {
        for (final file in ['$slot.db', '$slot.key', '${1 - slot}.key']) {
          phone = TestPhone.stopped(sound);
          mark('?');
          final before = _files(phone);
          final app = await phone.launch();
          final path = '${phone.root.path}/diary/$file';
          Process.runSync('chmod', ['000', path]);
          final answer = await app.session.startOver(pin(digits));
          Process.runSync('chmod', ['600', path]);
          expect(
            (answer as UnlockFailed).problem,
            SessionProblem.storage,
            reason: file,
          );
          expect(_files(phone), before, reason: file);
          app.container.dispose();
        }
      }
    });
  });

  group('lost marks', () {
    void loseMade() =>
        File('${phone.root.path}/settings/diaries_made').deleteSync();

    test('without the mark of the files, damage is still found', () async {
      final (first, slots) = await filled();
      first.container.dispose();
      final sound = TestPhone.stopped(phone);
      for (final MapEntry(key: digits, value: slot) in slots.entries) {
        for (final name in ['a broken database', 'a lost key']) {
          phone = TestPhone.stopped(sound);
          loseMade();
          losses[name]!(phone, slot);
          final app = await phone.launch();
          expect(await _problem(app, digits), SessionProblem.damaged);
          expect(await app.session.startOver(pin(digits)), isA<UnlockDone>());
          expect((app.state as SessionOpen).afterErasing, isTrue);
          app.session.lock();
          final other = digits == ownPin ? otherPin : ownPin;
          expect(
            '${await dump(await app.unlock(other))}',
            contains('note secret'),
          );
          app.container.dispose();
        }
      }
    });

    test('lost folder and install mark: the vault and its PINs stay', () async {
      final (first, slots) = await filled();
      first.container.dispose();
      Directory('${phone.root.path}/diary').deleteSync(recursive: true);
      phone.store.marker = false;
      final vault = phone.store.items['vault'];
      final app = await phone.launch();
      expect(app.state, isA<SessionLocked>());
      expect(phone.store.marker, isTrue);
      expect(phone.store.items['vault'], vault);
      for (final digits in slots.keys) {
        expect(await _problem(app, digits), SessionProblem.damaged);
        expect(await app.session.startOver(pin(digits)), isA<UnlockDone>());
        app.session.lock();
      }
    });

    test('the mark of the files without a vault is a new start', () async {
      final app = await phone.launch();
      app.container.dispose();
      await _settled();
      Directory('${phone.root.path}/diary').deleteSync(recursive: true);
      phone.store
        ..marker = false
        ..items.clear();
      expect((await phone.launch()).state, isA<SessionOpen>());
      expect(phone.diaryFiles, bothDiaries);
    });

    test('a locked phone or a damaged vault deletes no vault', () async {
      final (first, _) = await filled();
      first.container.dispose();
      Directory('${phone.root.path}/diary').deleteSync(recursive: true);
      phone.store
        ..marker = false
        ..locked = true;
      final app = await phone.launch();
      expect((app.state as SessionFailed).problem, SessionProblem.deviceLocked);
      phone.store
        ..locked = false
        ..damagedItem = 'vault';
      await app.session.retry();
      expect((app.state as SessionFailed).problem, SessionProblem.damaged);
      final answer = await app.session.startOver();
      expect((answer as UnlockFailed).problem, SessionProblem.damaged);
      expect(phone.store.items, contains('vault'));
    });
  });
}

extension on TestPhone {
  Uint8List bytes(String name) =>
      File('${root.path}/diary/$name').readAsBytesSync();
}

Map<String, Uint8List> _files(TestPhone phone) => {
  for (final name in phone.diaryFiles) name: phone.bytes(name),
};

void _flip(File file, int at) {
  final bytes = file.readAsBytesSync();
  bytes[at] ^= 1;
  file.writeAsBytesSync(bytes);
}

void _setVersion(File file, int version) =>
    file.writeAsBytesSync(file.readAsBytesSync()..[0] = version);

Future<SessionProblem> _problem(RunningApp app, String digits) async =>
    (await app.session.unlockWithPin(pin(digits)) as UnlockFailed).problem;

/// Lets a lock close its files.
Future<void> _settled() =>
    Future<void>.delayed(const Duration(milliseconds: 60));
