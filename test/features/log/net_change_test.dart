import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:regula/data/regula_database.dart';
import 'package:regula/domain/label_catalog.dart';
import 'package:regula/domain/records.dart';
import 'package:regula/domain/reminder_schedule.dart';
import 'package:regula/ui/components/flow_picker.dart';
import 'package:regula/ui/components/list_group.dart';
import 'package:regula/ui/components/pain_scale.dart';
import 'package:regula/ui/components/regula_switch.dart';
import 'package:regula/ui/components/severity_chip.dart';

import '../../services/session/support.dart' show dump;
import '../../support/golden.dart';
import 'support.dart';

final _levels = [
  tr.flowNone,
  tr.flowSpotting,
  tr.flowLight,
  tr.flowMedium,
  tr.flowHeavy,
];

/// Bleeding between periods and a medication, with the symptoms of [symptoms].
Future<void> _prepare(RegulaDatabase diary, {required bool symptoms}) async {
  await addExample(diary);
  await diary.changeTrackingTopics({TrackingTopic.migraine});
  await diary.saveDayLog(
    DayLog(
      day: designDay,
      bleeding: Bleeding.medium,
      notPeriod: true,
      pain: 2,
      noSymptoms: symptoms ? null : true,
    ),
  );
  if (symptoms) {
    await diary.saveDayLabel(
      DayLabel(
        day: designDay,
        labelId: await _id(diary, BuiltInLabel.headache),
        severity: 2,
        durationMinutes: 180,
      ),
    );
  }
  await diary.addMedicationLog(
    designDay,
    name: 'Demir',
    dose: null,
    kind: MedicationKind.supplement,
    minuteOfDay: 9 * 60 + 10,
  );
  // Keeps the medication in the list when it is taken away on the day.
  await diary.addMedicationLog(
    designDay.addDays(-1),
    name: 'Demir',
    dose: null,
    kind: MedicationKind.supplement,
    minuteOfDay: null,
  );
}

Future<int> _id(RegulaDatabase diary, BuiltInLabel label) async =>
    (await diary.readLabels()).firstWhere((l) => l.key == label.name).id;

extension on TodayApp {
  int? get level => tester.widget<FlowPicker>(find.byType(FlowPicker)).value;
  int? get painLevel => tester.widget<PainScale>(find.byType(PainScale)).value;
  int? severity(String label) => tester
      .widget<SeverityChip>(find.widgetWithText(SeverityChip, label))
      .severity;
  bool get saysNoSymptoms => tester
      .widget<RegulaSwitch>(
        find.descendant(
          of: find.widgetWithText(RegulaSwitchRow, tr.logNoSymptoms),
          matching: find.byType(RegulaSwitch),
        ),
      )
      .value;
  bool get isTaken => find.text(tr.logMedicationNotYet).evaluate().isEmpty;

  Future<void> tapNoSymptoms() async {
    await noSymptoms();
    if (find.text(tr.logNoSymptomsYes).evaluate().isNotEmpty) {
      await press(tr.logNoSymptomsYes);
    }
  }

  Future<void> tapMedication() async {
    if (isTaken) {
      await press('Demir');
      await press(tr.logMedicationRemove);
    } else {
      final toggle = find.descendant(
        of: find.widgetWithText(RegulaSwitchRow, 'Demir'),
        matching: find.byType(RegulaSwitch),
      );
      await tester.ensureVisible(toggle);
      await tester.tap(toggle);
      await tester.pumpAndSettle();
    }
  }

  Future<void> anyTap(Random random) => switch (random.nextInt(9)) {
    0 || 1 || 2 => bleeding(_levels[random.nextInt(5)]),
    3 => pain(random.nextInt(6)),
    4 || 5 => chip(tr.labelHeadache),
    6 => chip(tr.labelNausea),
    7 => tapNoSymptoms(),
    _ => tapMedication(),
  };

  Future<void> back({required bool symptoms}) async {
    if (level != Bleeding.medium.index) await bleeding(tr.flowMedium);
    if (painLevel != 2) await pain(2);
    while (severity(tr.labelNausea) != null) {
      await chip(tr.labelNausea);
    }
    while (severity(tr.labelHeadache) != (symptoms ? 2 : null)) {
      await chip(tr.labelHeadache);
    }
    if (saysNoSymptoms == symptoms) await tapNoSymptoms();
    if (!isTaken) await tapMedication();
  }
}

void main() {
  setUpAll(loadAppFonts);

  Future<TodayApp> open(WidgetTester tester, {required bool symptoms}) async {
    final app = await pumpLog(
      tester,
      using: encryptedDiary(),
      prepare: (diary) => _prepare(diary, symptoms: symptoms),
    );
    app.now = LocalMoment(designDay, const ClockTime(9, 10));
    return app;
  }

  for (final (name, between) in [
    ('taken away', tr.flowMedium),
    ('another one', tr.flowNone),
  ]) {
    testWidgets('bleeding back at its level is still no period: $name', (
      tester,
    ) async {
      final app = await open(tester, symptoms: true);
      final before = await dump(app.diary);
      await app.bleeding(between);
      await app.bleeding(tr.flowMedium);
      await app.save();
      expect(app.isOpen, isFalse);
      expect(await dump(app.diary), before);
      expect((await app.log(designDay))!.notPeriod, isTrue);
    });
  }

  testWidgets('another level is still no period, none is', (tester) async {
    final app = await open(tester, symptoms: true);
    final periods = (await app.diary.readPeriods()).length;
    await app.bleeding(tr.flowMedium);
    await app.bleeding(tr.flowHeavy);
    await app.save();
    expect(app.isOpen, isFalse, reason: 'answered before');
    var log = (await app.log(designDay))!;
    expect((log.bleeding, log.notPeriod), (Bleeding.heavy, true));
    expect(await app.diary.readPeriods(), hasLength(periods));

    await openLog(tester, designDay);
    await app.bleeding(tr.flowNone);
    await app.save();
    log = (await app.log(designDay))!;
    expect((log.bleeding, log.notPeriod), (Bleeding.none, false));
    await openLog(tester, designDay);
    await app.bleeding(tr.flowHeavy);
    await app.save();
    expect(find.text(tr.todayNewPeriodTitle), findsOneWidget);
  });

  testWidgets('a label back at its severity keeps its duration', (
    tester,
  ) async {
    final app = await open(tester, symptoms: true);
    final before = await dump(app.diary);
    for (var i = 0; i < 4; i++) {
      await app.chip(tr.labelHeadache);
    }
    await app.save();
    expect(await dump(app.diary), before);
    expect(
      (await app.diary.readDayLabels(designDay)).single.durationMinutes,
      180,
    );
  });

  testWidgets('"no symptoms" is back when the label goes again', (
    tester,
  ) async {
    final app = await open(tester, symptoms: false);
    final before = await dump(app.diary);
    await app.chip(tr.labelHeadache);
    expect(app.saysNoSymptoms, isFalse);
    for (var i = 0; i < 3; i++) {
      await app.chip(tr.labelHeadache);
    }
    expect(app.saysNoSymptoms, isTrue);
    await app.save();
    expect(await dump(app.diary), before);
  });

  for (final symptoms in [true, false]) {
    testWidgets('any taps and back again write nothing, symptoms: $symptoms', (
      tester,
    ) async {
      final app = await open(tester, symptoms: symptoms);
      final before = await dump(app.diary);
      for (var seed = 0; seed < 25; seed++) {
        final random = Random(seed);
        if (!app.isOpen) await openLog(tester, designDay);
        for (var i = 0; i < 8; i++) {
          await app.anyTap(random);
        }
        if (random.nextBool()) await app.draftTime();
        await app.back(symptoms: symptoms);
        await app.save();
        expect(app.isOpen, isFalse, reason: 'seed $seed');
        expect(await dump(app.diary), before, reason: 'seed $seed');
      }
    });
  }

  testWidgets('no taps make a period without a question', (tester) async {
    var asked = 0;
    for (var seed = 0; seed < 25; seed++) {
      final random = Random(seed);
      final app = await open(tester, symptoms: seed.isEven);
      final before = [
        for (final period in await app.diary.readPeriods())
          (period.start, period.end),
      ];
      for (var visit = 0; visit < 2; visit++) {
        if (!app.isOpen) await openLog(tester, designDay);
        for (var i = 0; i < 6; i++) {
          await app.anyTap(random);
        }
        await app.save();
        if (find.text(tr.todayNewPeriodTitle).evaluate().isNotEmpty) {
          asked++;
          await app.press(tr.todayNewPeriodNo);
        }
        expect(app.isOpen, isFalse, reason: 'seed $seed');
        expect(
          [
            for (final period in await app.diary.readPeriods())
              (period.start, period.end),
          ],
          before,
          reason: 'seed $seed',
        );
      }
      await tester.pumpWidget(const SizedBox());
    }
    expect(asked, greaterThan(0));
  });
}
