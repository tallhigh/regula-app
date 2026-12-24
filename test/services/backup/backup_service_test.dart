import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:regula/data/database_failure.dart';
import 'package:regula/data/regula_database.dart';
import 'package:regula/domain/custom_labels.dart';
import 'package:regula/domain/cycle.dart';
import 'package:regula/domain/day.dart';
import 'package:regula/domain/diary_content.dart';
import 'package:regula/domain/label_catalog.dart';
import 'package:regula/domain/period_rules.dart';
import 'package:regula/domain/prediction.dart';
import 'package:regula/domain/records.dart';
import 'package:regula/services/backup/backup_crypto.dart';
import 'package:regula/services/backup/backup_failure.dart';
import 'package:regula/services/backup/backup_format.dart';
import 'package:regula/services/backup/backup_json.dart';
import 'package:regula/services/backup/backup_service.dart';
import 'package:sodium/sodium_sumo.dart';

import '../../data/support.dart';
import 'support.dart';

/// Made once by this version with [fastKdf] and the password `doğru parola`.
/// Every later version has to open it. Never make it again.
const _vector = 'test/services/backup/vector_v1.regula';

/// The same with the settings of the app, 3 passes and 64 MiB.
const _standardVector = 'test/services/backup/vector_v1_standard.regula';

void main() {
  late BackupService service;
  late SodiumSumo sodium;

  /// Stays the same for all tests that only read.
  late RegulaDatabase fiveYears;
  late Uint8List file;

  setUpAll(() async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    service = await fastService();
    sodium = await SodiumSumoInit.init();
    fiveYears = RegulaDatabase.withExecutor(NativeDatabase.memory());
    await fiveYears.setUpLabels(const {});
    await writeFiveYears(fiveYears);
    file = await service.create(fiveYears, password());
  });
  tearDownAll(() => fiveYears.close());

  Future<void> restore(
    RegulaDatabase diary,
    Uint8List file,
    RestoreMode mode,
  ) async => service.restore(diary, await service.open(file, password()), mode);

  /// A diary with other content than [fiveYears], partly on the same days.
  Future<RegulaDatabase> otherDiary() async {
    final diary = await newDiary();
    final day = Day(2026, 12, 20);
    await diary.saveDayLog(DayLog(day: day, note: 'telefondaki'));
    await diary.addPeriod(Day(2027, 1, 30), Day(2027, 2, 2));
    await diary.writeSetting('log_draft/2026-12-20', 'taslak');
    await diary.openToWelcome();
    return diary;
  }

  /// Seals any content as [BackupService.create] does.
  Future<Uint8List> seal(List<int> json) async {
    final crypto = BackupCrypto(sodium);
    final salt = crypto.randomBytes(BackupCrypto.saltLength);
    final nonce = crypto.randomBytes(BackupCrypto.nonceLength);
    final header = BackupFile.buildHeader(
      kdf: fastKdf,
      salt: salt,
      nonce: nonce,
      sealedLength: json.length + BackupCrypto.tagLength,
    );
    final key = await crypto.stretch(
      crypto.takeSecret(password()),
      fastKdf,
      salt,
    );
    final sealed = crypto.seal(
      Uint8List.fromList(json),
      key: key,
      nonce: nonce,
      header: header,
    );
    return _withDigest(sodium, [...header, ...sealed]);
  }

  group('five years', () {
    test('the diary has every kind of record', () async {
      final tables = await dump(fiveYears);
      expect(tables.values, everyElement(isNotEmpty));
      expect(tables['day_logs']!.length, greaterThan(1800));
      final content = await fiveYears.readContent();
      expect(content.longCycleAnswers.values.toSet(), hasLength(2));
      expect(content.dayLogs.any((log) => log.notPeriod), isTrue);
      expect(content.dayLogs.any((log) => log.noSymptoms ?? false), isTrue);
      expect(content.periods.any((p) => p.excludedFromPrediction), isTrue);
      expect(content.periods.any((p) => p.note != null), isTrue);
    });

    test('a restore into an empty diary gives the same database', () async {
      final expected = await dump(fiveYears);
      for (final mode in RestoreMode.values) {
        final diary = RegulaDatabase.withExecutor(NativeDatabase.memory());
        addTearDown(diary.close);
        await restore(diary, file, mode);
        expect(await dump(diary), expected, reason: mode.name);
      }
    });

    test('replacing leaves nothing of the diary on the phone', () async {
      final diary = await otherDiary();
      await restore(diary, file, RestoreMode.replace);
      expect(await dump(diary), await dump(fiveYears));
    });

    test('merging a diary with its own backup changes nothing', () async {
      final diary = await newDiary();
      await restore(diary, file, RestoreMode.replace);
      final before = await dump(diary);
      await restore(diary, file, RestoreMode.merge);
      expect(await dump(diary), before);
    });

    test('merging keeps the records of both', () async {
      final diary = await otherDiary();
      await restore(diary, file, RestoreMode.merge);
      final content = await diary.readContent();
      final notes = {for (final log in content.dayLogs) log.day: log.note};
      // The phone changed this day last.
      expect(notes[Day(2026, 12, 20)], 'telefondaki');
      expect(notes[Day(2021, 12, 24)], noteOfTheDay);
      expect(content.periods.last.start, Day(2027, 1, 30));
      // A draft from before could overwrite the restored day.
      expect(await diary.readSetting('log_draft/2026-12-20'), isNull);
      expect(await diary.isWelcomeOpen(), isFalse);

      final once = await dump(diary);
      await restore(diary, file, RestoreMode.merge);
      expect(await dump(diary), once);
    });

    test('a restored row never gets an id that was in use', () async {
      final diary = await otherDiary();
      final old = {for (final p in await diary.readPeriods()) p.id};
      await restore(diary, file, RestoreMode.replace);
      final now = {for (final p in await diary.readPeriods()) p.id};
      expect(now.intersection(old), isEmpty);
    });

    test('the restored diary goes on working', () async {
      final diary = await newDiary();
      await restore(diary, file, RestoreMode.replace);
      final before = await dump(diary);
      // Saving a day as it is must not find other periods than the stored.
      for (final log in (await diary.readContent()).dayLogs) {
        if (log.bleeding == null) continue;
        expect(await diary.saveDayLog(log), isA<PeriodsSaved>());
      }
      final after = await dump(diary);
      expect(after..remove('day_edits'), before..remove('day_edits'));
      final added = await diary.insertCustomLabel(
        'yeni',
        LabelKind.presence,
        maxCustom: null,
        reservedNames: const [],
      );
      expect(added, isA<CustomLabelSaved>());
    });

    test('works on the encrypted file of the app', () async {
      final diary = await RegulaDatabase.open(tempDatabaseFile(), testKey());
      addTearDown(diary.close);
      await diary.setUpLabels(const {});
      await restore(diary, file, RestoreMode.replace);
      expect(await dump(diary), await dump(fiveYears));
    });
  });

  test('any diary that the app can make survives, 40 random ones', () async {
    final random = Random(75);
    Day someDay() => Day(2027, 12, 20).addDays(random.nextInt(60));
    for (var n = 0; n < 40; n++) {
      final diary = await newDiary();
      for (var i = 0; i < 60; i++) {
        final periods = await diary.readPeriods();
        final day = someDay();
        final end = day.addDays(random.nextInt(8));
        final period = periods.isEmpty
            ? null
            : periods[random.nextInt(periods.length)];
        switch (random.nextInt(8)) {
          case 0:
            await diary.addPeriod(day, end, confirmed: true);
          case 1 when period != null:
            await diary.editPeriod(period.id, day, end, confirmed: true);
          case 2 when period != null:
            await diary.deletePeriod(period.id, confirmed: true);
          case 3 when period != null:
            await diary.savePeriodDetails(
              period.id,
              note: random.nextBool() ? 'not ${random.nextInt(3)}' : null,
              excludedFromPrediction: random.nextBool(),
            );
          default:
            await diary.saveDayLog(
              DayLog(
                day: day,
                bleeding: [null, ...Bleeding.values][random.nextInt(6)],
                notPeriod: random.nextInt(4) == 0,
                mood: random.nextBool() ? 3 : null,
              ),
              confirmed: true,
            );
        }
      }
      final made = await service.create(diary, password());
      for (final mode in RestoreMode.values) {
        final target = await newDiary();
        await restore(target, made, mode);
        expect(await dump(target), await dump(diary), reason: '$n $mode');
      }
      final before = await dump(diary);
      await restore(diary, made, RestoreMode.merge);
      expect(await dump(diary), before, reason: '$n');
    }
  });

  group('content', () {
    test('drafts and unknown settings are not in the file', () async {
      final diary = await otherDiary();
      await diary.writeSetting('something', 'else');
      final other = await newDiary();
      await restore(
        other,
        await service.create(diary, password()),
        RestoreMode.replace,
      );
      final settings = (await dump(other))['settings']!;
      expect(settings, hasLength(1));
      expect(settings.single, contains(DiarySettings.trackingTopics));
    });

    test('the file never shows what is inside', () async {
      for (final text in [
        noteOfTheDay,
        'gizli',
        'bleeding',
        'schema',
        '2021-12-24',
        'cramps',
        'doğru parola',
      ]) {
        expect(_contains(file, utf8.encode(text)), isFalse, reason: text);
      }
    });

    test(
      'two backups of one diary differ in salt, nonce and content',
      () async {
        final again = await service.create(fiveYears, password());
        expect(again.length, file.length);
        expect(again.sublist(0, 20), file.sublist(0, 20));
        for (final (start, end) in [(20, 36), (36, 60), (64, 96)]) {
          expect(again.sublist(start, end), isNot(file.sublist(start, end)));
        }
      },
    );

    test('nothing tells which of two equal diaries was saved', () async {
      // The second one had more in it, which left gaps in its ids.
      final diaries = [await newDiary(), await newDiary()];
      final gone = await diaries[1].addPeriod(Day(2020, 1, 1), Day(2020, 1, 3));
      await diaries[1].deletePeriod((gone as PeriodsSaved).periods.single.id);
      final contents = <String>[];
      for (final diary in diaries) {
        await diary.addPeriod(Day(2026, 1, 1), Day(2026, 1, 3));
        await diary.customStatement('UPDATE day_edits SET edited_at = 5');
        contents.add(utf8.decode(encodeContent(await diary.readContent())));
      }
      expect(contents[1], contents[0]);
    });
  });

  group('password', () {
    test('needs eight characters, not eight bytes', () async {
      final diary = await newDiary();
      await expectLater(
        service.create(diary, password('ğğğğğğğ')),
        throwsA(BackupFailure.passwordTooShort),
      );
      final made = await service.create(diary, password('ğğğğğğğğ'));
      await service.open(made, password('ğğğğğğğğ'));
    });

    test('is cleared after success and after every failure', () async {
      final cleared = everyElement(0);
      final used = password();
      await service.create(await newDiary(), used);
      expect(used, cleared);
      final short = password('kısa');
      await expectLater(
        service.create(await newDiary(), short),
        throwsA(isA<BackupFailure>()),
      );
      expect(short, cleared);
      for (final (bytes, text) in [
        (file, 'doğru parola'),
        (file, 'yanlış parola'),
        (file, 'kısa'),
        (Uint8List(3), 'doğru parola'),
      ]) {
        final given = password(text);
        await service.open(bytes, given).then((_) {}, onError: (Object _) {});
        expect(given, cleared);
      }
    });
  });

  group('failures', () {
    late RegulaDatabase phone;
    late Map<String, List<String>> before;
    setUp(() async {
      phone = await otherDiary();
      before = await dump(phone);
    });

    /// Goes the way of the app: only an opened file can be restored.
    Future<void> expectRefused(
      Uint8List bytes,
      BackupFailure failure, {
      String text = 'doğru parola',
    }) async {
      await expectLater(() async {
        final opened = await service.open(bytes, password(text));
        await service.restore(phone, opened, RestoreMode.replace);
      }(), throwsA(failure));
      expect(await dump(phone), before);
    }

    test('wrong password', () async {
      for (final text in ['yanlış parola', 'Doğru parola', 'kısa', '']) {
        await expectRefused(file, BackupFailure.wrongPassword, text: text);
      }
    });

    test('a file cut off anywhere', () async {
      final small = await service.create(await newDiary(), password());
      for (var length = 0; length < small.length; length++) {
        expect(
          () => service.check(Uint8List.sublistView(small, 0, length)),
          throwsA(BackupFailure.truncated),
          reason: '$length',
        );
      }
      for (final length in [0, 7, 63, 64, 95, 96, small.length - 1]) {
        await expectRefused(small.sublist(0, length), BackupFailure.truncated);
      }
    });

    test('one changed bit anywhere', () async {
      final small = await service.create(await newDiary(), password());
      for (var at = 0; at < small.length; at++) {
        for (var bit = 0; bit < 8; bit++) {
          final changed = Uint8List.fromList(small)..[at] ^= 1 << bit;
          final failure = switch (at) {
            < 8 => BackupFailure.notABackup,
            // A longer length looks like a missing end.
            >= 60 && < 64 => isIn([
              BackupFailure.damaged,
              BackupFailure.truncated,
            ]),
            _ => BackupFailure.damaged,
          };
          expect(
            () => service.check(changed),
            throwsA(failure),
            reason: '$at.$bit',
          );
        }
      }
      for (final at in [9, 10, 11, 15, 19, 20, 36, 64, small.length - 1]) {
        await expectRefused(
          Uint8List.fromList(small)..[at] ^= 1,
          BackupFailure.damaged,
        );
      }
    });

    test('the whole header is authenticated, not only the digest', () async {
      final small = await service.create(await newDiary(), password());
      // With a new digest only the encryption can see the change.
      for (final at in [
        for (var i = 20; i < 60; i++) i,
        64,
        small.length - 33,
      ]) {
        final body = small.sublist(0, small.length - 32)..[at] ^= 1;
        await expectRefused(
          _withDigest(sodium, body),
          BackupFailure.wrongPassword,
        );
      }
      final passes = small.sublist(0, small.length - 32)..[15] = 2;
      await expectRefused(
        _withDigest(sodium, passes),
        BackupFailure.wrongPassword,
      );
    });

    test(
      'bytes after the end',
      () => expectRefused(
        Uint8List.fromList([...file, 0]),
        BackupFailure.damaged,
      ),
    );

    test('a newer format, whatever its header holds', () async {
      final body = file.sublist(0, 500)..[9] = 2;
      await expectRefused(
        _withDigest(sodium, body),
        BackupFailure.newerVersion,
      );
      final zero = file.sublist(0, 500)..[9] = 0;
      await expectRefused(_withDigest(sodium, zero), BackupFailure.damaged);
    });

    test('a newer schema', () async {
      await expectRefused(
        await seal(utf8.encode('{"schema":2,"more":[1]}')),
        BackupFailure.newerVersion,
      );
    });

    test('content that is no diary', () async {
      for (final text in ['', '[]', '{}', '{"schema":1}', '{"schema":']) {
        await expectRefused(
          await seal(utf8.encode(text)),
          BackupFailure.damaged,
        );
      }
      await expectRefused(await seal([0xFF, 0xFE]), BackupFailure.damaged);
    });

    test('a file of another app', () async {
      for (final bytes in [
        utf8.encode('PK\u0003\u0004 something'),
        Uint8List(200),
        utf8.encode('regula'),
      ]) {
        await expectRefused(bytes, BackupFailure.notABackup);
      }
    });

    test('key settings outside the limits', () async {
      final app = BackupService(sodium);
      Uint8List withKdf(int passes, int memoryKiB) => _withDigest(sodium, [
        ...BackupFile.buildHeader(
          kdf: BackupKdf(passes: passes, memoryKiB: memoryKiB),
          salt: Uint8List(16),
          nonce: Uint8List(24),
          sealedLength: 40,
        ),
        ...Uint8List(40),
      ]);
      for (final (passes, memory) in [
        (0, 65536),
        (1, 65536),
        (11, 65536),
        (0xFFFFFFFF, 65536),
        (3, 0),
        (3, 19455),
        (3, 65537),
        (3, 4 * 1024 * 1024),
      ]) {
        final bytes = withKdf(passes, memory);
        expect(
          () => app.check(bytes),
          throwsA(BackupFailure.settingsOutOfRange),
          reason: '$passes $memory',
        );
        await expectLater(
          app.open(bytes, password()),
          throwsA(BackupFailure.settingsOutOfRange),
        );
      }
      app
        ..check(withKdf(2, 19456))
        ..check(withKdf(10, 65536));
      expect(await dump(phone), before);
    });

    test('an error while writing leaves the diary as it was', () async {
      final opened = await service.open(file, password());
      // The last table that is written refuses.
      await phone.customStatement(
        'CREATE TRIGGER refuse BEFORE INSERT ON day_edits '
        "WHEN NEW.edited_at < 1700000000 BEGIN SELECT RAISE(ABORT, 'no'); END",
      );
      for (final mode in RestoreMode.values) {
        await expectLater(
          service.restore(phone, opened, mode),
          throwsFailure(DatabaseFailureKind.operation),
        );
        expect(await dump(phone), before);
      }
    });

    test('closing the diary stops a change that wrote nothing yet', () async {
      final target = tempDatabaseFile();
      final diary = await RegulaDatabase.open(target, testKey());
      await diary.setUpLabels(const {});
      await diary.saveDayLog(DayLog(day: Day(2026, 1, 1), note: 'eski'));
      final old = await dump(diary);
      late final Future<void> closing;
      await expectLater(
        diary.changeContent((stored) async {
          closing = diary.close();
          return const DiaryContent();
        }, dropOtherSettings: true),
        throwsFailure(DatabaseFailureKind.operation),
      );
      await closing;
      final again = await RegulaDatabase.open(target, testKey());
      addTearDown(again.close);
      expect(await dump(again), old);
    });

    test('a diary that could not be restored gives no file', () async {
      await phone
          .into(phone.labels)
          .insert(
            LabelsCompanion.insert(
              customName: Value('x' * 31),
              group: LabelGroup.custom.name,
              kind: LabelKind.presence,
              position: 0,
            ),
          );
      await expectLater(
        service.create(phone, password()),
        throwsA(BackupFailure.diaryNotReadable),
      );
    });

    test('a file above the size limit, before any work', () async {
      expect(const BackupLimits().maxFileBytes, 32 * 1024 * 1024);
      expect(file.length * 50, lessThan(32 * 1024 * 1024));
      // The app accepts no weak setting, so another error would show that the
      // size is not looked at first.
      final large = Uint8List(32 * 1024 * 1024 + 1)
        ..setAll(0, BackupFile.signature);
      expect(
        () => BackupService(sodium).check(large),
        throwsA(BackupFailure.tooLarge),
      );

      BackupService upTo(int bytes) => BackupService(
        sodium,
        kdf: fastKdf,
        limits: BackupLimits(
          minPasses: 1,
          minMemoryKiB: 1024,
          maxFileBytes: bytes,
        ),
      );
      upTo(file.length).check(file);
      await expectLater(
        upTo(file.length - 1).open(file, password()),
        throwsA(BackupFailure.tooLarge),
      );
      // Such a file could not be restored either.
      await expectLater(
        upTo(1000).create(phone, password()),
        throwsA(BackupFailure.tooLarge),
      );
      expect(await dump(phone), before);
    });

    test('closing the diary during a restore is all or nothing', () async {
      final target = tempDatabaseFile();
      final diary = await RegulaDatabase.open(target, testKey());
      await diary.setUpLabels(const {});
      await diary.saveDayLog(DayLog(day: Day(2026, 1, 1), note: 'eski'));
      final old = await dump(diary);
      final opened = await service.open(file, password());
      final restoring = service
          .restore(diary, opened, RestoreMode.replace)
          .then<Object?>((_) => null, onError: (Object error) => error);
      await diary.close();
      final error = await restoring;

      final again = await RegulaDatabase.open(target, testKey());
      addTearDown(again.close);
      expect(error, anyOf(isNull, isA<DatabaseFailure>()));
      expect(await dump(again), error == null ? await dump(fiveYears) : old);
    });

    test(
      'no error text and no class shows the content or the password',
      () async {
        final opened = await service.open(file, password());
        expect('$opened', "Instance of 'OpenedBackup'");
        expect('${await phone.readContent()}', "Instance of 'DiaryContent'");
        final broken = await seal(
          utf8.encode('{"schema":1,"x":"$noteOfTheDay'),
        );
        for (final (bytes, text) in [
          (file, 'yanlış parola'),
          (broken, 'doğru parola'),
        ]) {
          try {
            await service.open(bytes, password(text));
            fail('opened');
          } on BackupFailure catch (error) {
            expect('$error', startsWith('BackupFailure.'));
          }
        }
      },
    );
  });

  test('a file with the settings of the app opens with its limits', () async {
    final app = BackupService(sodium);
    final bytes = File(_standardVector).readAsBytesSync();
    final header = ByteData.sublistView(bytes);
    expect(header.getUint32(12), app.kdf.passes);
    expect(header.getUint32(16), app.kdf.memoryKiB);
    expect((app.kdf.passes, app.kdf.memoryKiB), (3, 64 * 1024));
    final diary = await newDiary();
    await app.restore(
      diary,
      await app.open(bytes, password()),
      RestoreMode.replace,
    );
    final content = await diary.readContent();
    expect(content.dayLogs.single.note, noteOfTheDay);
    expect(content.dayLogs.single.day, Day(2026, 12, 6));
    expect(content.editedAt.values, [1796515200]);
    // The app refuses the weak setting of the other tests.
    expect(() => app.check(file), throwsA(BackupFailure.settingsOutOfRange));
  });

  test('the diary says whether a restore would overwrite something', () async {
    Future<void> expectEntries(
      Future<void> Function(RegulaDatabase diary) write, {
      bool entries = true,
    }) async {
      final diary = await newDiary();
      expect(await diary.hasEntries(), isFalse);
      await write(diary);
      expect(await diary.hasEntries(), entries);
    }

    final day = Day(2026, 12, 6);
    await expectEntries(
      (d) => d.changeTrackingTopics({TrackingTopic.pcos}),
      entries: false,
    );
    await expectEntries((d) => d.writeShowPredictions(false), entries: false);
    await expectEntries((d) => d.saveDayLog(DayLog(day: day, pain: 0)));
    await expectEntries((d) => d.addPeriod(day, day));
    await expectEntries(
      (d) async => d.saveDayLabel(
        DayLabel(
          day: day,
          labelId: (await d.readLabels()).first.id,
          severity: 1,
        ),
      ),
    );
    await expectEntries(
      (d) => d.insertCustomLabel(
        'a',
        LabelKind.presence,
        maxCustom: null,
        reservedNames: const [],
      ),
    );
    await expectEntries(
      (d) => d
          .into(d.medications)
          .insert(
            MedicationsCompanion.insert(
              name: 'm',
              kind: MedicationKind.supplement,
            ),
          ),
    );
    await expectEntries((d) async {
      await d.openToWelcome();
      await d.saveWelcomePeriod(day, showPredictions: true);
      await d.closeToWelcome();
    });
  });

  test('a file made earlier opens with the same content', () async {
    final bytes = File(_vector).readAsBytesSync();
    // Fixed places and byte order, on every platform.
    expect(bytes.sublist(0, 20), [
      0x52, 0x45, 0x47, 0x55, 0x4C, 0x41, 0x1A, 0x0A, // signature
      0, 1, // version
      1, 1, // algorithms
      0, 0, 0, 1, // passes
      0, 0, 4, 0, // KiB
    ]);
    expect(ByteData.sublistView(bytes).getUint32(60), bytes.length - 64 - 32);
    final diary = await newDiary();
    await restore(diary, bytes, RestoreMode.replace);
    final content = await diary.readContent();
    final day = Day(2026, 12, 6);
    final log = content.dayLogs.singleWhere((log) => log.day == day);
    expect(log.bleeding, Bleeding.heavy);
    expect(log.pain, 0);
    expect(log.mood, isNull);
    expect(log.note, noteOfTheDay);
    expect(content.editedAt[day], 1796515200);
    expect(content.dayLogs.last.noSymptoms, isTrue);
    expect(content.periods, hasLength(2));
    expect(content.periods.first.note, 'elle');
    expect(content.periods.first.excludedFromPrediction, isTrue);
    expect(content.longCycleAnswers, {
      Cycle(
        start: Day(2026, 1, 30),
        nextStart: day,
        excludedFromPrediction: true,
      ): LongCycleAnswer.exclude,
    });
    final custom = content.labels.last;
    expect(custom.customName, 'Işık');
    expect(custom.enabled, isFalse);
    expect(content.dayLabels.single.labelId, custom.id);
    expect(content.dayLabels.single.severity, 3);
    expect(content.medications.single.dose, '400 mg');
    expect(content.medicationLogs.map((log) => log.minuteOfDay), [0, null]);
    expect(await diary.readTrackingTopics(), {TrackingTopic.pcos});
    expect(await diary.readShowPredictions(), isFalse);
  });
}

Uint8List _withDigest(SodiumSumo sodium, List<int> body) {
  final bytes = Uint8List.fromList(body);
  return Uint8List.fromList([
    ...bytes,
    ...sodium.crypto.genericHash(message: bytes, outLen: 32),
  ]);
}

bool _contains(Uint8List bytes, List<int> part) {
  for (var i = 0; i + part.length <= bytes.length; i++) {
    var j = 0;
    while (j < part.length && bytes[i + j] == part[j]) {
      j++;
    }
    if (j == part.length) return true;
  }
  return false;
}
