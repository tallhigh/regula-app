import 'dart:io';
import 'dart:typed_data';

import 'package:drift/drift.dart' show Value;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:regula/app/router.dart';
import 'package:regula/data/database_key.dart';
import 'package:regula/data/regula_database.dart';
import 'package:regula/domain/custom_labels.dart';
import 'package:regula/domain/cycle.dart';
import 'package:regula/domain/day.dart';
import 'package:regula/domain/label_catalog.dart';
import 'package:regula/domain/period_rules.dart';
import 'package:regula/domain/prediction.dart';
import 'package:regula/domain/records.dart';
import 'package:regula/services/key_vault/key_vault.dart';
import 'package:regula/services/notifications/notification_channel.dart';
import 'package:regula/services/notifications/reminders.dart';
import 'package:regula/services/session/session.dart';
import 'package:regula/services/session/session_controller.dart';

import 'package:sodium/sodium_sumo.dart';

import '../key_vault/support.dart';
import '../notifications/support.dart';

const ownPin = '482915';
const otherPin = '730264';

/// All files of the diary folder when nothing is under way.
const bothDiaries = ['0.db', '0.key', '1.db', '1.key'];

/// Remembers every buffer that held a decrypted slot. The session works on that
/// very buffer, so it shows whether the diary keys were zeroed.
class RecordingCrypto extends CountingCrypto {
  RecordingCrypto(super.sodium);

  static Future<RecordingCrypto> load() async =>
      RecordingCrypto(await SodiumSumoInit.init());

  final contents = <Uint8List>[];

  /// A decrypted note has the same length as a slot, only its key differs.
  final _noteKeys = Set<SecureKey>.identity();

  @override
  SecureKey combine(SecureKey secret, Uint8List deviceSecret, String context) {
    final key = super.combine(secret, deviceSecret, context);
    if (context.contains('/note/')) _noteKeys.add(key);
    return key;
  }

  /// Buffers with a key that is still there.
  Iterable<Uint8List> get alive =>
      contents.where((bytes) => bytes.any((byte) => byte != 0));

  @override
  Uint8List? open(
    Uint8List cipherText, {
    required SecureKey key,
    required Uint8List nonce,
    required Uint8List header,
  }) {
    final plain = super.open(
      cipherText,
      key: key,
      nonce: nonce,
      header: header,
    );
    if (plain != null && !_noteKeys.contains(key)) contents.add(plain);
    return plain;
  }
}

/// A phone whose storage outlives the app process.
class TestPhone {
  TestPhone._(this.root, this.store, this.notifications);

  /// Another process on the same phone.
  TestPhone.sharing(TestPhone phone)
    : this._(phone.root, phone.store, phone.notifications);

  factory TestPhone() =>
      TestPhone._(_newRoot(), FakeStore(), FakeNotifications());

  /// The storage of [phone] as it is at this moment, as if the app had been
  /// stopped now. The reminders are not copied.
  factory TestPhone.stopped(TestPhone phone) {
    final root = _newRoot();
    for (final entry in phone.root.listSync(recursive: true)) {
      final path = entry.path.replaceFirst(phone.root.path, root.path);
      if (entry is Directory) Directory(path).createSync(recursive: true);
      if (entry is File) {
        final Uint8List bytes;
        try {
          bytes = entry.readAsBytesSync();
        } on PathNotFoundException {
          // The isolate of the other database may just have deleted it.
          if (path.endsWith('-journal')) continue;
          rethrow;
        }
        File(path)
          ..createSync(recursive: true)
          ..writeAsBytesSync(bytes);
      }
    }
    final store = FakeStore()
      ..items.addAll({
        for (final MapEntry(:key, :value) in phone.store.items.entries)
          key: Uint8List.fromList(value),
      })
      ..marker = phone.store.marker
      ..clock = phone.store.clock
      ..biometricItem = phone.store.biometricItem;
    return TestPhone._(root, store, FakeNotifications());
  }

  static Directory _newRoot() {
    final root = Directory.systemTemp.createTempSync('regula_session');
    addTearDown(() => root.deleteSync(recursive: true));
    return root;
  }

  final Directory root;
  final FakeStore store;
  final FakeNotifications notifications;
  late RecordingCrypto crypto;

  /// Opens the keys of the databases. Its buffers must not stay filled either.
  late RecordingCrypto keyCrypto;
  Duration? away = Duration.zero;
  Future<Duration?> Function()? askAway;

  /// The keys given to the database, the very objects of the session.
  final keys = <DatabaseKey>[];

  /// Slot and key of every opening. The keys themselves are cleared by then.
  final openings = <(int, String)>[];

  /// The key that opened [slot] last.
  String keyOf(int slot) => openings.lastWhere((o) => o.$1 == slot).$2;

  /// Runs when the file is about to be opened, after the PIN derivation.
  void Function()? whileOpening;

  /// Runs on the open database, before the session uses it.
  Future<void> Function(RegulaDatabase diary)? whenOpened;

  File database(int slot) => File('${root.path}/diary/$slot.db');
  File sealedKey(int slot) => File('${root.path}/diary/$slot.key');

  List<String> get diaryFiles => [
    for (final entry in Directory('${root.path}/diary').listSync())
      entry.path.split('/').last,
  ]..sort();

  SessionDevice get device => SessionDevice(
    openVault: () async => KeyVault.forTesting(
      store: store,
      crypto: crypto = await RecordingCrypto.load(),
      kdf: fastKdf,
      known: testKnown,
    ),
    loadCrypto: () async => keyCrypto = await RecordingCrypto.load(),
    dataDirectory: () async => root,
    openDiary: (file, key) async {
      keys.add(key);
      final name = file.path.split('/').last;
      openings.add((int.parse(name.split('.').first), key.toSqlLiteral()));
      whileOpening?.call();
      final diary = await RegulaDatabase.open(file, key);
      await whenOpened?.call(diary);
      return diary;
    },
    takeBackgroundTime: () => (askAway ?? () async => away)(),
  );

  /// Starts the app in a new process and waits until it knows what to show.
  Future<RunningApp> launch() async {
    final container = ProviderContainer(
      overrides: [
        sessionDeviceProvider.overrideWithValue(device),
        notificationChannelProvider.overrideWithValue(notifications),
        diaryRoutesProvider.overrideWith((ref) => ref.watch(_routes)),
      ],
    );
    addTearDown(container.dispose);
    final app = RunningApp(container)..session;
    while (app.state is SessionStarting) {
      await Future<void>.delayed(const Duration(milliseconds: 1));
    }
    return app;
  }

  /// First start, both PINs set, the first diary set up and locked.
  Future<RunningApp> launchWithTwoPins() async {
    final app = await launch();
    await app.diary.setUpLabels({TrackingTopic.migraine});
    expect(await app.session.setPin(pin(ownPin)), isA<ChangeDone>());
    expect(await app.session.setOtherPin(pin(otherPin)), isA<ChangeDone>());
    app.session.lock();
    return app;
  }
}

final _routes = NotifierProvider<_Routes, List<RouteBase>>(_Routes.new);

class _Routes extends Notifier<List<RouteBase>> {
  @override
  List<RouteBase> build() => [
    GoRoute(path: '/', builder: (_, _) => const SizedBox()),
  ];

  void set(List<RouteBase> routes) => state = routes;
}

class RunningApp {
  RunningApp(this.container);

  set routes(List<RouteBase> routes) =>
      container.read(_routes.notifier).set(routes);

  Future<void> selectTimeout(LockTimeout timeout) async => expect(
    await container.read(lockTimeoutProvider.notifier).select(timeout),
    isTrue,
  );

  final ProviderContainer container;

  SessionController get session =>
      container.read(sessionControllerProvider.notifier);
  Reminders get reminders => container.read(remindersProvider.notifier);

  /// A daily reminder and one about a trial.
  Future<void> planReminders() async {
    reminders.useText(testText);
    expect(
      await reminders.enableDailyReminder(loggedToday: false),
      ReminderChange.done,
    );
    final soon = Day.fromDateTime(DateTime.now()).addDays(10);
    await reminders.planTrialEndReminder(soon);
  }

  SessionState get state => container.read(sessionProvider);
  RegulaDatabase get diary => (state as SessionOpen).diary;

  Future<RegulaDatabase> unlock(String digits) async {
    expect(await session.unlockWithPin(pin(digits)), isA<UnlockDone>());
    return diary;
  }
}

/// Every column of every row of every table, straight from SQLite. The row
/// classes have no `toString`, so their text would compare only the numbers of
/// rows.
Future<Map<String, List<String>>> dump(RegulaDatabase diary) async {
  final tables = await diary
      .customSelect(
        "SELECT name FROM sqlite_master WHERE type = 'table' "
        "AND name NOT LIKE 'sqlite_%' ORDER BY name",
      )
      .get();
  return {
    for (final table in tables.map((row) => row.read<String>('name')))
      table: [
        for (final row
            in await diary
                .customSelect('SELECT rowid AS "#", * FROM "$table" ORDER BY 1')
                .get())
          '${row.data}',
      ],
  };
}

/// Puts something of every kind into a diary.
Future<void> writeEverything(RegulaDatabase diary, String word) async {
  final day = Day(2026, 11, 3);
  await diary.saveDayLog(
    DayLog(day: day, bleeding: Bleeding.heavy, pain: 4, note: 'note $word'),
  );
  final period = await diary.addPeriod(Day(2026, 10, 1), Day(2026, 10, 4));
  await diary.savePeriodDetails(
    (period as PeriodsSaved).periods.single.id,
    note: 'period $word',
    excludedFromPrediction: true,
  );
  final long = await diary.addPeriod(Day(2026, 6, 1), Day(2026, 6, 4));
  await diary.saveLongCycleAnswer(
    Cycle(
      start: (long as PeriodsSaved).periods.single.start,
      nextStart: Day(2026, 10, 1),
      excludedFromPrediction: false,
    ),
    LongCycleAnswer.include,
  );
  final custom = await diary.insertCustomLabel(
    'label $word',
    LabelKind.presence,
    maxCustom: null,
    reservedNames: const [],
  );
  await diary.saveDayLabel(
    DayLabel(day: day, labelId: (custom as CustomLabelSaved).label.id),
  );
  final medication = await diary
      .into(diary.medications)
      .insert(
        MedicationsCompanion.insert(
          name: 'medication $word',
          dose: Value('dose $word'),
          kind: MedicationKind.medication,
        ),
      );
  await diary.transaction(
    () => diary
        .into(diary.medicationLogs)
        .insert(
          MedicationLogsCompanion.insert(
            day: day,
            medicationId: medication,
            minuteOfDay: const Value(615),
          ),
        ),
  );
  await diary.changeTrackingTopics({TrackingTopic.pcos});
  await diary.writeSetting('setting', word);
}
