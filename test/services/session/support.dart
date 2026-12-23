import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:regula/data/regula_database.dart';
import 'package:regula/domain/custom_labels.dart';
import 'package:regula/domain/day.dart';
import 'package:regula/domain/label_catalog.dart';
import 'package:regula/domain/period_rules.dart';
import 'package:regula/domain/records.dart';
import 'package:regula/services/key_vault/key_vault.dart';
import 'package:regula/services/session/session.dart';

import '../key_vault/support.dart';

const ownPin = '482915';
const otherPin = '730264';

/// A phone whose storage outlives the app process.
class TestPhone {
  TestPhone._(this.root);

  factory TestPhone() {
    final root = Directory.systemTemp.createTempSync('regula_session');
    addTearDown(() => root.deleteSync(recursive: true));
    return TestPhone._(root);
  }

  final Directory root;
  final store = FakeStore();
  late CountingCrypto crypto;
  Duration? away = Duration.zero;

  File database(int slot) => File('${root.path}/diary/$slot.db');

  List<String> get diaryFiles => [
    for (final entry in Directory('${root.path}/diary').listSync())
      entry.path.split('/').last,
  ]..sort();

  SessionDevice get device => SessionDevice(
    openVault: () async => KeyVault.forTesting(
      store: store,
      crypto: crypto = await CountingCrypto.load(),
      kdf: fastKdf,
      known: testKnown,
    ),
    dataDirectory: () async => root,
    timeSinceBackground: () async => away,
  );

  /// Starts the app in a new process and waits until it knows what to show.
  Future<RunningApp> launch() async {
    final container = ProviderContainer(
      overrides: [sessionDeviceProvider.overrideWithValue(device)],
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

class RunningApp {
  RunningApp(this.container);

  final ProviderContainer container;

  SessionController get session => container.read(sessionProvider.notifier);
  SessionState get state => container.read(sessionProvider);
  RegulaDatabase get diary => (state as SessionOpen).diary;

  Future<RegulaDatabase> unlock(String digits) async {
    expect(await session.unlockWithPin(pin(digits)), isA<UnlockDone>());
    return diary;
  }
}

/// Every row of every table as text.
Future<Map<String, List<String>>> dump(RegulaDatabase diary) async => {
  for (final table in diary.allTables)
    table.actualTableName: [
      for (final row in await diary.select(table).get()) '$row',
    ],
};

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
  final custom = await diary.insertCustomLabel(
    'label $word',
    LabelKind.presence,
    maxCustom: null,
    reservedNames: const [],
  );
  await diary.saveDayLabel(
    DayLabel(day: day, labelId: (custom as CustomLabelSaved).label.id),
  );
  await diary
      .into(diary.medications)
      .insert(
        MedicationsCompanion.insert(
          name: 'medication $word',
          kind: MedicationKind.medication,
        ),
      );
  await diary.changeTrackingTopics({TrackingTopic.pcos});
  await diary.writeSetting('setting', word);
}
