import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:regula/data/database_failure.dart';
import 'package:regula/data/database_key.dart';
import 'package:regula/data/regula_database.dart';
import 'package:regula/domain/day.dart';
import 'package:regula/domain/records.dart';
import 'package:regula/services/session/session.dart';

import '../../data/support.dart' show throwsFailure;
import '../key_vault/support.dart';
import 'support.dart';

/// "Delete all data" gives the diary a new key. Design: `docs/session.md`.
void main() {
  late TestPhone phone;
  setUp(() => phone = TestPhone());

  for (final digits in [ownPin, otherPin]) {
    final diary = digits == ownPin ? 'first' : 'other';

    test('a copy made before does not open afterwards, $diary diary', () async {
      final app = await phone.launchWithTwoPins();
      await writeEverything(await app.unlock(digits), 'secret');
      final slot = phone.openings.last.$1;
      final oldKey = phone.keyOf(slot);
      app.session.lock();
      await _settled();
      final copy = TestPhone.stopped(phone);

      await app.unlock(digits);
      expect(await app.session.eraseData(), isTrue);
      final newKey = phone.keyOf(slot);
      await expectLater(
        RegulaDatabase.open(copy.database(slot), _key(newKey)),
        throwsFailure(DatabaseFailureKind.keyRejected),
      );

      // The copy itself is sound: only the old key opens it.
      final old = await RegulaDatabase.open(copy.database(slot), _key(oldKey));
      expect('${await dump(old)}', contains('note secret'));
      await old.close();
    });

    // The limit that `docs/session.md` names.
    test('the PIN opens a copy only with its old key, $diary diary', () async {
      final app = await phone.launchWithTwoPins();
      await writeEverything(await app.unlock(digits), 'secret');
      final slot = phone.openings.last.$1;
      app.session.lock();
      await _settled();
      final copy = TestPhone.stopped(phone);
      await app.unlock(digits);
      expect(await app.session.eraseData(), isTrue);
      app.session.lock();
      await _settled();

      // The old database back in its place, next to the new key.
      phone
          .database(slot)
          .writeAsBytesSync(copy.database(slot).readAsBytesSync());
      final answer = await app.session.unlockWithPin(pin(digits));
      expect((answer as UnlockFailed).problem, SessionProblem.damaged);

      // With the old key too, the vault still unseals it.
      phone
          .sealedKey(slot)
          .writeAsBytesSync(copy.sealedKey(slot).readAsBytesSync());
      expect(
        '${await dump(await app.unlock(digits))}',
        contains('note secret'),
      );
    });
  }

  test('erasing looks the same in both diaries', () async {
    final app = await phone.launchWithTwoPins();
    final seen = <Object>[];
    for (final digits in [ownPin, otherPin]) {
      await writeEverything(await app.unlock(digits), 'word');
      await app.planReminders();
      final slot = phone.openings.last.$1;
      final vault = {...phone.store.items};
      final writes = phone.store.writes.length;
      final stretches = phone.crypto.stretches;
      final clears = phone.notifications.clears;
      final before = _files(phone);

      expect(await app.session.eraseData(), isTrue);
      final after = _files(phone);
      // Not one byte of the vault, and no PIN derivation.
      expect(phone.store.items, vault);
      expect(phone.store.writes, hasLength(writes));
      expect(phone.crypto.stretches, stretches);
      seen.add(
        [
          // The own files, their names without the slot.
          for (final MapEntry(:key, :value) in after.entries)
            if (key.startsWith('$slot.'))
              '${key.substring(1)} ${value.length} '
                  '${_same(value, before[key]!) ? 'same' : 'new'}',
          phone.notifications.clears - clears,
          app.state.runtimeType,
          (app.state as SessionOpen).afterErasing,
        ].join(', '),
      );
      // The first diary takes the other one along, never the reverse.
      for (final name in ['${1 - slot}.db', '${1 - slot}.key']) {
        expect(
          _same(after[name]!, before[name]!),
          digits == otherPin,
          reason: name,
        );
      }
      app.session.lock();
      await _settled();
    }
    expect(seen.first, seen.last);
    expect('${seen.first}', startsWith('.db '));
    expect('${seen.first}', contains('.key 73 new'));
  });

  test('biometrics and the vault go on after erasing', () async {
    final app = await phone.launchWithTwoPins();
    await writeEverything(await app.unlock(ownPin), 'secret');
    await app.session.enableBiometrics(promptText);
    final record = phone.store.biometricItem;
    expect(await app.session.eraseData(), isTrue);
    expect(phone.store.biometricItem, record);
    app.session.lock();
    expect(
      await app.session.unlockWithBiometrics(promptText),
      isA<UnlockDone>(),
    );
    expect((await dump(app.diary))['day_logs'], isEmpty);
  });

  test('a lost or changed key is reported, never replaced', () async {
    final app = await phone.launchWithTwoPins();
    final kept = {
      for (final s in [0, 1]) s: phone.sealedKey(s).readAsBytesSync(),
    };
    final changes = <String, void Function(File file)>{
      'lost': (file) => file.deleteSync(),
      'empty': (file) => file.writeAsBytesSync([]),
      'short': (file) => file.writeAsBytesSync(kept[0]!.sublist(0, 72)),
      'of the other diary': (file) =>
          file.writeAsBytesSync(kept[file.path.endsWith('0.key') ? 1 : 0]!),
      for (final at in [0, 1, 24, 25, 56, 72])
        'byte $at': (file) {
          final bytes = file.readAsBytesSync();
          bytes[at] ^= 1;
          file.writeAsBytesSync(bytes);
        },
    };
    for (final MapEntry(key: name, value: change) in changes.entries) {
      final failed = <String, int>{ownPin: 0, otherPin: 0};
      for (final slot in [0, 1]) {
        change(phone.sealedKey(slot));
        final there = phone.sealedKey(slot).existsSync();
        for (final digits in failed.keys) {
          final answer = await app.session.unlockWithPin(pin(digits));
          if (answer is UnlockFailed) {
            expect(answer.problem, SessionProblem.damaged);
            failed[digits] = failed[digits]! + 1;
          }
          app.session.lock();
          expect(phone.sealedKey(slot).existsSync(), there);
        }
        phone.sealedKey(slot).writeAsBytesSync(kept[slot]!);
      }
      // Each PIN fails for its own file only.
      expect(failed.values, [1, 1], reason: name);
    }
    expect(phone.keyCrypto.alive, isEmpty);
  });

  test('the key on the disk is sealed, and no buffer keeps it', () async {
    final app = await phone.launchWithTwoPins();
    await app.unlock(ownPin);
    expect(await app.session.eraseData(), isTrue);
    expect(phone.keyCrypto.contents, isNotEmpty);
    expect(phone.keyCrypto.alive, isEmpty);
    for (final slot in [0, 1]) {
      final hex = [
        for (final byte in phone.sealedKey(slot).readAsBytesSync())
          byte.toRadixString(16).padLeft(2, '0'),
      ].join();
      final key = RegExp('[0-9a-f]{64}').firstMatch(phone.keyOf(slot))![0]!;
      expect(hex, isNot(contains(key)));
      // The vault key no longer opens the database by itself.
      for (final content in phone.crypto.alive) {
        for (final at in [1, 33]) {
          await expectLater(
            RegulaDatabase.open(
              TestPhone.stopped(phone).database(slot),
              DatabaseKey(content.sublist(at, at + 32)),
            ),
            throwsFailure(DatabaseFailureKind.keyRejected),
          );
        }
      }
    }
  });

  group('an erasure that stops', () {
    for (final eraser in [ownPin, otherPin]) {
      final diary = eraser == ownPin ? 'first' : 'other';

      test('anywhere ends empty or never began, $diary diary', () async {
        final app = await phone.launchWithTwoPins();
        for (final digits in [eraser == ownPin ? otherPin : ownPin, eraser]) {
          await writeEverything(await app.unlock(digits), 'secret');
          app.session.lock();
        }
        await _settled();
        final slot = phone.openings.last.$1;
        final gone = eraser == ownPin ? {slot, 1 - slot} : {slot};
        final oldKeys = {
          for (final s in [0, 1]) s: phone.keyOf(s),
        };
        final old = TestPhone.stopped(phone);

        // Real states: what is on the disk while each database is made.
        final states = <String, TestPhone>{};
        await app.unlock(eraser);
        phone
          ..whileOpening = () {
            states['key ${states.length}'] = TestPhone.stopped(phone);
          }
          ..whenOpened = (_) async {
            states['database ${states.length}'] = TestPhone.stopped(phone);
          };
        expect(await app.session.eraseData(), isTrue);
        phone
          ..whileOpening = null
          ..whenOpened = null;
        expect(states, hasLength(2 * gone.length));
        app.session.lock();
        await _settled();
        final done = TestPhone.stopped(phone);

        // The states between them, put together from before and after.
        void add(String name, TestPhone from, void Function(TestPhone p) edit) {
          final state = states[name] = TestPhone.stopped(from);
          edit(state);
        }

        File mark(TestPhone p, [String end = '']) =>
            File('${p.root.path}/diary/erasing$end');
        final all = gone.join();
        add('decided', old, (p) => mark(p).writeAsStringSync('${all}r'));
        add('reminders cleared', old, (p) => mark(p).writeAsStringSync(all));
        add('one key deleted', old, (p) {
          mark(p).writeAsStringSync(all);
          p.sealedKey(slot).deleteSync();
        });
        add('keys deleted', old, (p) {
          mark(p).writeAsStringSync(all);
          for (final s in gone) {
            p.sealedKey(s).deleteSync();
          }
        });
        add('one diary deleted', old, (p) {
          mark(p).writeAsStringSync(all);
          p.sealedKey(slot).deleteSync();
          p.database(slot).deleteSync();
        });
        add('all deleted', old, (p) {
          mark(p).writeAsStringSync(all);
          for (final s in gone) {
            p.sealedKey(s).deleteSync();
            p.database(s).deleteSync();
          }
        });
        add('half a key written', old, (p) {
          mark(p).writeAsStringSync(all);
          p.sealedKey(slot).deleteSync();
          p.database(slot).deleteSync();
          File('${p.sealedKey(slot).path}.new').writeAsBytesSync([1, 2, 3]);
        });
        add('an empty database', done, (p) {
          mark(p).writeAsStringSync(all);
          p.database(slot).writeAsBytesSync([]);
        });
        add('a new key next to the old database', old, (p) {
          mark(p).writeAsStringSync(all);
          p
              .sealedKey(slot)
              .writeAsBytesSync(done.sealedKey(slot).readAsBytesSync());
        });
        add('ready, still marked', done, (p) => mark(p).writeAsStringSync(all));
        add('only the reminders left', done, (p) {
          mark(p).writeAsStringSync('r');
        });
        if (gone.length == 2) {
          add('one ready, the other old', old, (p) {
            mark(p).writeAsStringSync('${1 - slot}');
            for (final file in [p.sealedKey, p.database]) {
              final from = file == p.database
                  ? done.database(slot)
                  : done.sealedKey(slot);
              file(slot).writeAsBytesSync(from.readAsBytesSync());
            }
          });
        }

        for (final MapEntry(key: name, value: state) in states.entries) {
          for (final order in [
            [ownPin, otherPin],
            [otherPin, ownPin],
          ]) {
            final again = TestPhone.stopped(state);
            final next = await again.launch();
            expect(next.state, isA<SessionLocked>(), reason: name);
            for (final digits in order) {
              final text = '${await dump(await next.unlock(digits))}';
              final s = digits == eraser ? slot : 1 - slot;
              expect(
                text.contains('secret'),
                !gone.contains(s),
                reason: '$name, slot $s',
              );
              for (final (at, key) in again.openings) {
                expect(key == oldKeys[at], !gone.contains(at), reason: name);
              }
              next.session.lock();
            }
            await _settled();
            expect(again.diaryFiles, bothDiaries, reason: name);
            next.container.dispose();
          }
        }

        // Before the mark has its name nothing was decided: all is there.
        final never = TestPhone.stopped(old);
        mark(never, '.new').writeAsStringSync('${all}r');
        final next = await never.launch();
        for (final digits in [ownPin, otherPin]) {
          expect(
            '${await dump(await next.unlock(digits))}',
            contains('secret'),
          );
          next.session.lock();
        }
      });
    }

    test('on the first start leaves nothing damaged', () async {
      final states = <TestPhone>[];
      phone
        ..whileOpening = (() => states.add(TestPhone.stopped(phone)))
        ..whenOpened = (_) async => states.add(TestPhone.stopped(phone));
      await phone.launch();
      expect(states, hasLength(4));
      for (final state in states) {
        final app = await state.launch();
        expect(app.state, isA<SessionOpen>());
        await _settled();
        expect(state.diaryFiles, bothDiaries);
        await app.session.setPin(pin(ownPin));
        await app.session.setOtherPin(pin(otherPin));
        for (final digits in [otherPin, ownPin]) {
          app.session.lock();
          await app.unlock(digits);
        }
      }
    });
  });

  for (final seed in [1, 2, 3, 4, 5, 6]) {
    test('any order of actions keeps both diaries whole, $seed', () async {
      await _Walk(phone, Random(seed)).run(60);
    }, timeout: const Timeout(Duration(minutes: 2)));
  }
}

/// Takes random steps and knows what every diary must hold.
class _Walk {
  _Walk(this.phone, this.random);

  TestPhone phone;
  final Random random;
  late RunningApp app;

  /// PINs by the diary they open, 0 for the first one.
  final pins = <int, String>{};

  /// What the notes must be. [slots] and [keys] are learned on the way.
  final notes = <int, Set<String>>{0: {}, 1: {}};
  final slots = <int, int>{};
  final keys = <int, String>{};
  final usedKeys = <String>{};
  var _word = 0;
  int? open;

  String _newPin() => '${100000 + random.nextInt(900000)}';

  Future<void> run(int steps) async {
    app = await phone.launch();
    open = 0;
    await _check();
    // Both PINs early, so that most steps have both diaries.
    pins[0] = _newPin();
    expect(await app.session.setPin(pin(pins[0]!)), isA<ChangeDone>());
    final done = <String, int>{};
    for (var i = 0; i < steps; i++) {
      final name = await _step();
      if (name != null) done[name] = (done[name] ?? 0) + 1;
    }
    for (final name in ['write', 'erase', 'stop while erasing', 'change PIN']) {
      expect(done, contains(name), reason: '$done');
    }
    for (final diary in pins.keys.toList()) {
      await _unlock(diary);
    }
  }

  Future<String?> _step() async {
    // Successful PIN changes count as tries, see `docs/key-vault.md`.
    phone.store.clock += const Duration(hours: 1);
    final now = open;
    if (now == null) {
      await _unlock(random.nextInt(4) == 0 && pins[1] != null ? 1 : 0);
      if (pins[1] != null && random.nextBool()) await _unlock(1);
      return 'unlock';
    }
    final session = app.session;
    switch (random.nextInt(9)) {
      case 0 || 1:
        await _write(now);
        return 'write';
      case 2:
        expect(await session.eraseData(), isTrue);
        _erased(now);
        await _check();
        return 'erase';
      case 3:
        await _stopWhileErasing(now);
        return 'stop while erasing';
      case 4:
        final next = _newPin();
        expect(
          await session.setPin(pin(next), currentPin: pin(pins[now]!)),
          isA<ChangeDone>(),
        );
        pins[now] = next;
        return 'change PIN';
      case 5:
        final next = _newPin();
        expect(
          await session.setOtherPin(pin(next), currentPin: pin(pins[now]!)),
          isA<ChangeDone>(),
        );
        // From the other diary this PIN opens nothing.
        if (now == 0) pins[1] = next;
        return 'set the other PIN';
      case 6 when random.nextBool():
        expect(
          await session.removeOtherPin(pin(pins[now]!)),
          isA<ChangeDone>(),
        );
        if (now == 0) pins.remove(1);
        return 'remove the other PIN';
      case 7:
        // The end of the process, whatever is still being written.
        final next = TestPhone.stopped(phone);
        await _restart(next);
        return 'stop';
      default:
        session.lock();
        open = null;
        return 'lock';
    }
  }

  Future<void> _write(int diary) async {
    final word = 'word${_word++}';
    await app.diary.saveDayLog(
      DayLog(day: Day(2026, 1, 1).addDays(_word), note: word),
    );
    notes[diary]!.add(word);
  }

  void _erased(int by) {
    for (final diary in by == 0 ? [0, 1] : [1]) {
      notes[diary] = {};
      keys.remove(diary);
    }
  }

  /// Goes on from the disk as it was at a random moment of the erasure.
  Future<void> _stopWhileErasing(int by) async {
    final states = <TestPhone>[];
    phone
      ..whileOpening = (() => states.add(TestPhone.stopped(phone)))
      ..whenOpened = (_) async => states.add(TestPhone.stopped(phone));
    expect(await app.session.eraseData(), isTrue);
    phone
      ..whileOpening = null
      ..whenOpened = null;
    _erased(by);
    await _restart(states[random.nextInt(states.length)]);
  }

  Future<void> _restart(TestPhone next) async {
    app.container.dispose();
    phone = next;
    app = await phone.launch();
    expect(app.state, isA<SessionLocked>());
    open = null;
  }

  Future<void> _unlock(int diary) async {
    app.session.lock();
    await app.unlock(pins[diary]!);
    open = diary;
    await _check();
  }

  /// The open diary holds its own notes only, and its key is the one it had,
  /// or one never seen before if it was erased.
  Future<void> _check() async {
    final diary = open!;
    final month = await app.diary
        .customSelect('SELECT note FROM day_logs')
        .get();
    expect({for (final row in month) row.read<String>('note')}, notes[diary]);
    // The first diary may have finished an erasure of the other one, so the
    // last opening is not always its own.
    final slot = slots[diary] ??= phone.openings.first.$1;
    if (diary == 0) slots[1] = 1 - slot;
    final key = phone.keyOf(slot);
    final known = keys[diary];
    if (known == null) {
      expect(usedKeys.add(key), isTrue, reason: 'a key was used again');
      keys[diary] = key;
    } else {
      expect(key, known, reason: 'a key changed without erasing');
    }
  }
}

Map<String, Uint8List> _files(TestPhone phone) => {
  for (final name in phone.diaryFiles)
    name: File('${phone.root.path}/diary/$name').readAsBytesSync(),
};

bool _same(List<int> a, List<int> b) =>
    a.length == b.length &&
    Iterable<int>.generate(a.length).every((i) => a[i] == b[i]);

/// Lets a lock close its files.
Future<void> _settled() =>
    Future<void>.delayed(const Duration(milliseconds: 60));

DatabaseKey _key(String literal) {
  final hex = RegExp('[0-9a-f]{64}').firstMatch(literal)![0]!;
  return DatabaseKey([
    for (var i = 0; i < 64; i += 2)
      int.parse(hex.substring(i, i + 2), radix: 16),
  ]);
}
