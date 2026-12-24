import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:regula/data/regula_database.dart';
import 'package:regula/domain/day.dart';
import 'package:regula/domain/label_catalog.dart';
import 'package:regula/domain/records.dart';
import 'package:regula/domain/reminder_schedule.dart';
import 'package:regula/features/labels/labels_screen.dart';
import 'package:regula/features/log/log_screen.dart';
import 'package:regula/ui/components/list_group.dart';
import 'package:regula/ui/components/pain_scale.dart';
import 'package:regula/ui/components/regula_icon.dart';
import 'package:regula/ui/components/regula_icon_button.dart';
import 'package:regula/ui/components/regula_switch.dart';
import 'package:regula/ui/components/regula_text_field.dart';
import 'package:regula/ui/components/severity_chip.dart';

import '../../services/session/support.dart' show dump;
import '../../support/golden.dart';
import 'support.dart';

Future<void> _labelsOnly(RegulaDatabase diary) =>
    diary.setUpLabels({TrackingTopic.irregularCycle});

LocalMoment _at(Day day, [int hour = 9]) =>
    LocalMoment(day, ClockTime(hour, 10));

Finder _iconButton(RegulaGlyph glyph) => find.byWidgetPredicate(
  (widget) => widget is RegulaIconButton && widget.glyph == glyph,
);

void main() {
  setUpAll(loadAppFonts);

  final yesterday = designDay.addDays(-1);

  group('what is saved', () {
    testWidgets('a usual day takes seven taps', (tester) async {
      final app = await pumpLog(tester, prepare: addExample);
      await app.bleeding(tr.flowNone);
      await app.pain(3);
      await app.chip(tr.labelCramps);
      await app.chip(tr.labelCramps);
      await app.chip(tr.labelFatigue);
      await app.mood(tr.moodBad);
      await app.save();
      // Six if both symptoms are mild. Opening the screen is one more.
      expect(app.isOpen, isFalse);
      final log = (await app.log(designDay))!;
      expect(log.bleeding, Bleeding.none);
      expect(log.pain, 3);
      expect(log.mood, 2);
      expect(log.sleepMinutes, isNull);
      expect(log.noSymptoms, isNull);
      expect(log.note, isNull);
      expect(await app.labels(designDay), {'cramps': 2, 'fatigue': 1});
      // By this screen and again by Today behind it.
      expect(app.reminders.noted, greaterThan(0));
    });

    testWidgets('pain that was not touched differs from 0', (tester) async {
      final app = await pumpLog(
        tester,
        using: encryptedDiary(),
        prepare: _labelsOnly,
      );
      await app.pain(0);
      await app.icon(RegulaGlyph.back);
      await tester.tap(find.text(tr.save).last);
      await tester.pumpAndSettle();
      expect(find.text('21 Aralık Pazartesi'), findsOneWidget);
      await app.mood(tr.moodGood);
      await app.save();
      final rows = await app.diary
          .customSelect(
            'SELECT "day", pain, typeof(pain) AS kind FROM day_logs '
            'ORDER BY "day"',
          )
          .get();
      expect(
        [for (final row in rows) row.data],
        [
          {'day': yesterday.iso, 'pain': null, 'kind': 'null'},
          {'day': designDay.iso, 'pain': 0, 'kind': 'integer'},
        ],
      );
    });

    testWidgets('opening and closing changes nothing', (tester) async {
      final app = await pumpLog(
        tester,
        using: encryptedDiary(),
        prepare: (diary) async {
          await addLogDesign(diary);
          await diary.saveDayLog(
            DayLog(
              day: yesterday,
              bleeding: Bleeding.light,
              notPeriod: true,
              note: ' two  spaces ',
            ),
          );
        },
      );
      final before = await dump(app.diary);
      for (final day in [designDay, yesterday, Day(2026, 12, 1)]) {
        if (!app.isOpen) await openLog(tester, day);
        await app.icon(RegulaGlyph.close);
        expect(app.isOpen, isFalse);
        await openLog(tester, day);
        await app.save();
        expect(app.isOpen, isFalse);
        await openLog(tester, day);
        // Changed and changed back, with time for the draft.
        await app.pain(5);
        await app.draftTime();
        await app.pain(day == designDay ? 3 : 5);
        await app.draftTime();
        await app.icon(RegulaGlyph.close);
        expect(app.isOpen, isFalse, reason: 'no question');
      }
      expect(await dump(app.diary), before);
      expect(app.diary.logs, isEmpty);
    });

    testWidgets('only what was touched, the rest is from the diary', (
      tester,
    ) async {
      final app = await pumpLog(
        tester,
        prepare: (diary) async {
          await addLogDesign(diary);
          await diary.saveDayLog(
            DayLog(
              day: designDay,
              bleeding: Bleeding.light,
              notPeriod: true,
              pain: 3,
            ),
          );
        },
      );
      // Written elsewhere while the screen is open.
      await app.diary.saveDayLog(
        (await app.log(designDay))!.copyWith(note: () => 'elsewhere'),
      );
      await app.mood(tr.moodGood);
      await app.save();
      final log = (await app.log(designDay))!;
      expect(log.note, 'elsewhere');
      expect(log.bleeding, Bleeding.light);
      expect(log.notPeriod, isTrue);
      expect(log.pain, 3);
      expect(log.mood, 4);
    });

    testWidgets('sleep starts near a usual night and can be taken back', (
      tester,
    ) async {
      final app = await pumpLog(tester, prepare: _labelsOnly);
      expect(find.text(tr.logSleepToday), findsOneWidget);
      await app.icon(RegulaGlyph.plus);
      await app.icon(RegulaGlyph.plus);
      expect(find.text(tr.durationShort(7, 15)), findsOneWidget);
      await app.press(tr.logSleepClear);
      expect(find.text(tr.durationNotRecorded), findsOneWidget);
      await app.icon(RegulaGlyph.plus);
      await app.save();
      expect((await app.log(designDay))!.sleepMinutes, 420);
      await openLog(tester, yesterday);
      expect(find.text(tr.logSleepPast), findsOneWidget);
    });

    testWidgets('a note, and a note of blanks is none', (tester) async {
      final app = await pumpLog(tester, prepare: _labelsOnly);
      await app.type(tr.logNote, 'Long day');
      await app.save();
      expect((await app.log(designDay))!.note, 'Long day');
      await openLog(tester, designDay);
      await app.type(tr.logNote, '  \n');
      await app.save();
      expect(await app.log(designDay), isNull);
    });

    testWidgets('a failure writes nothing and keeps the changes', (
      tester,
    ) async {
      final app = await pumpLog(tester, prepare: _labelsOnly);
      app.diary.writeBroken = true;
      await app.pain(4);
      await app.chip(tr.labelCramps);
      await app.save();
      expect(app.isOpen, isTrue);
      expect(find.text(tr.saveFailed), findsOneWidget);
      expect(await app.log(designDay), isNull);
      expect(await app.labels(designDay), isEmpty);
      app.diary.writeBroken = false;
      await app.save();
      expect(app.isOpen, isFalse);
      expect((await app.log(designDay))!.pain, 4);
      expect(await app.labels(designDay), {'cramps': 1});
      expect(await app.diary.readLogDraft(designDay), isNull);
    });

    for (final (name, breakIt, mendIt) in [
      (
        'the second write',
        (LogDiary diary) => diary.labelsBroken = true,
        (LogDiary diary) => diary.labelsBroken = false,
      ),
      (
        'the last write',
        (LogDiary diary) => diary.medicationsBroken = true,
        (LogDiary diary) => diary.medicationsBroken = false,
      ),
    ]) {
      testWidgets('all or nothing: $name fails', (tester) async {
        final diary = LogDiary(encryptedFile());
        final app = await pumpLog(tester, using: diary, prepare: addLogDesign);
        final before = await dump(diary);
        await app.pain(5);
        await app.chip(tr.labelCramps);
        await app.press(tr.logMedicationAdd);
        await app.type(tr.logMedicationName, 'Demir');
        breakIt(diary);
        await app.save();
        expect(diary.logs, isNotEmpty, reason: 'the first one was written');
        expect(find.text(tr.saveFailed), findsOneWidget);
        // The draft may be there, nothing else.
        final after = await dump(diary);
        expect({...after}..remove('settings'), {...before}..remove('settings'));
        mendIt(diary);
        await app.save();
        expect((await app.log(designDay))!.pain, 5);
        expect(await app.labels(designDay), containsPair('cramps', 3));
        expect(await app.medications(designDay), hasLength(2));
      });
    }

    testWidgets('a day that is saved but not read again is saved once', (
      tester,
    ) async {
      final diary = LogDiary();
      final app = await pumpLog(tester, using: diary, prepare: _labelsOnly);
      await app.press(tr.logMedicationAdd);
      await app.type(tr.logMedicationName, 'Demir');
      diary.afterSaving = () => diary.readBroken = true;
      await app.save();
      expect(diary.readBroken, isTrue);
      expect(find.text(tr.saveFailed), findsNothing);
      expect(app.isOpen, isFalse, reason: 'it is saved');
      diary.readBroken = false;
      await openLog(tester, designDay);
      expect(find.text(tr.logDraftBack), findsNothing);
      await app.save();
      expect(await app.medications(designDay), hasLength(1));
    });
  });

  group('labels', () {
    testWidgets('mild, moderate, strong, off, and it is spoken', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final app = await pumpLog(tester, prepare: _labelsOnly);
      final chip = find.widgetWithText(SeverityChip, tr.labelCramps);
      for (final value in [
        tr.severityOff,
        tr.severityMild,
        tr.severityModerate,
        tr.severityStrong,
        tr.severityOff,
      ]) {
        expect(tester.getSemantics(chip).value, value);
        await app.chip(tr.labelCramps);
      }
      semantics.dispose();
    });

    testWidgets('open ones in order, closed ones only where recorded', (
      tester,
    ) async {
      final app = await pumpLog(
        tester,
        prepare: (diary) async {
          await diary.setUpLabels({TrackingTopic.migraine});
          await addLabel(diary, BuiltInLabel.acne, designDay, 1);
        },
      );
      List<String> chips() => [
        for (final chip in tester.widgetList<SeverityChip>(
          find.byType(SeverityChip),
        ))
          chip.label,
      ];
      final names = chips();
      expect(names, contains(tr.labelAcne));
      expect(names, isNot(contains(tr.labelItching)));
      expect(names.indexOf(tr.labelHeadache), 0);
      expect(find.text(tr.labelGroupTrigger), findsOneWidget);
      expect(names.last, tr.labelWeatherChange);
      await app.icon(RegulaGlyph.back);
      expect(chips(), isNot(contains(tr.labelAcne)));
    });

    testWidgets('a duration written elsewhere stays', (tester) async {
      final app = await pumpLog(
        tester,
        prepare: (diary) async {
          await diary.setUpLabels({TrackingTopic.migraine});
          final attack = (await diary.readLabels()).firstWhere(
            (label) => label.key == BuiltInLabel.migraineAttack.name,
          );
          await diary.saveDayLabel(
            DayLabel(
              day: designDay,
              labelId: attack.id,
              severity: 1,
              durationMinutes: 90,
            ),
          );
        },
      );
      await app.chip(tr.labelMigraineAttack);
      await app.save();
      final record = (await app.diary.readDayLabels(designDay)).single;
      expect(record.severity, 2);
      expect(record.durationMinutes, 90);
    });

    testWidgets('the link opens the labels, and what changed there is shown', (
      tester,
    ) async {
      final app = await pumpLog(
        tester,
        prepare: (diary) async {
          await _labelsOnly(diary);
          await diary.insertCustomLabel(
            'Eski ad',
            LabelKind.presence,
            maxCustom: null,
            reservedNames: const [],
          );
        },
      );
      List<String> chips() => [
        for (final chip in tester.widgetList<SeverityChip>(
          find.byType(SeverityChip),
        ))
          chip.label,
      ];
      expect(chips().take(2), [tr.labelCramps, tr.labelLowerBackPain]);
      await app.pain(2);
      await app.chip(tr.labelCramps);
      await app.type(tr.logNote, 'unsaved');
      await app.press(tr.edit);
      expect(find.byType(LabelsScreen), findsOneWidget);
      // With the real screen: one label off.
      final row = find.widgetWithText(RegulaSwitchRow, tr.labelHeadache);
      await tester.ensureVisible(row);
      await tester.tap(
        find.descendant(of: row, matching: find.byType(RegulaSwitch)),
      );
      await tester.pumpAndSettle();
      // The rest as that screen writes it.
      final labels = {
        for (final label in await app.diary.readLabels())
          label.key ?? 'custom': label.id,
      };
      await app.diary.setLabelEnabled(labels['itching']!, enabled: true);
      await app.diary.arrangeLabels([
        labels['lowerBackPain']!,
        labels['cramps']!,
      ]);
      await app.diary.updateCustomLabelName(
        labels['custom']!,
        'Yeni ad',
        reservedNames: const [],
      );
      // Scrolled away by the tap above.
      final back = find.byType(RegulaIconButton).first;
      await tester.ensureVisible(back);
      await tester.pumpAndSettle();
      await tester.tap(back);
      await tester.pumpAndSettle();

      expect(find.byType(LabelsScreen), findsNothing);
      expect(chips().take(2), [tr.labelLowerBackPain, tr.labelCramps]);
      expect(chips(), isNot(contains(tr.labelHeadache)));
      expect(chips(), containsAll([tr.labelItching, 'Yeni ad']));
      expect(chips(), isNot(contains('Eski ad')));
      expect(find.text('unsaved'), findsOneWidget);
      expect(find.text(tr.logDraftBack), findsNothing);
      await app.save();
      final log = (await app.log(designDay))!;
      expect((log.pain, log.note), (2, 'unsaved'));
      expect(await app.labels(designDay), {'cramps': 1});
    });
  });

  group('no symptoms', () {
    Future<void> prepare(TestDiary diary) async {
      await diary.setUpLabels({TrackingTopic.migraine});
      await addLabel(diary, BuiltInLabel.headache, designDay, 2);
      await addLabel(diary, BuiltInLabel.stress, designDay);
    }

    testWidgets('asks before labels go and keeps the triggers', (tester) async {
      final app = await pumpLog(tester, prepare: prepare);
      await app.noSymptoms();
      expect(find.text(tr.logNoSymptomsBody(tr.labelHeadache)), findsOneWidget);
      await app.press(tr.cancel);
      expect(
        tester.widget<RegulaSwitch>(find.byType(RegulaSwitch).first).value,
        isFalse,
      );
      await app.noSymptoms();
      await app.press(tr.logNoSymptomsYes);
      expect(await app.labels(designDay), hasLength(2), reason: 'not saved');
      await app.save();
      expect(await app.labels(designDay), {'stress': null});
      expect((await app.log(designDay))!.noSymptoms, isTrue);
    });

    testWidgets('is forgotten when the labels are back as they were', (
      tester,
    ) async {
      final app = await pumpLog(tester, prepare: prepare);
      bool isOn() =>
          tester.widget<RegulaSwitch>(find.byType(RegulaSwitch).first).value;
      await app.noSymptoms();
      await app.press(tr.logNoSymptomsYes);
      expect(isOn(), isTrue);
      await app.chip(tr.labelHeadache);
      await app.chip(tr.labelHeadache);
      // Nothing differs from the diary now, so nothing is left of the choice.
      await app.chip(tr.labelHeadache);
      await app.chip(tr.labelHeadache);
      expect(isOn(), isFalse);
      await app.save();
      expect(await app.log(designDay), isNull);
      expect(await app.labels(designDay), {'stress': null});
    });

    testWidgets('goes when a symptom is chosen, not for a trigger', (
      tester,
    ) async {
      final app = await pumpLog(
        tester,
        prepare: (diary) async {
          await diary.setUpLabels({TrackingTopic.migraine});
          await diary.saveDayLog(
            DayLog(day: designDay, pain: 1, noSymptoms: true),
          );
        },
      );
      await app.chip(tr.labelStress);
      await app.save();
      expect((await app.log(designDay))!.noSymptoms, isTrue);
      await openLog(tester, designDay);
      await app.chip(tr.labelHeadache);
      await app.save();
      expect((await app.log(designDay))!.noSymptoms, isNull);
      expect((await app.log(designDay))!.pain, 1);
      // An old copy must not bring it back.
      await openLog(tester, designDay);
      await app.chip(tr.labelHeadache);
      await app.chip(tr.labelHeadache);
      await app.chip(tr.labelHeadache);
      await app.save();
      expect(await app.labels(designDay), {'stress': null});
      expect((await app.log(designDay))!.noSymptoms, isNull);
    });
  });

  group('bleeding', () {
    testWidgets('outside a period asks, and no answer writes nothing', (
      tester,
    ) async {
      final app = await pumpLog(tester, prepare: addExample);
      await app.bleeding(tr.flowMedium);
      await app.pain(2);
      await app.save();
      expect(find.text(tr.todayNewPeriodTitle), findsOneWidget);
      await app.press(tr.cancel);
      expect(app.isOpen, isTrue);
      expect(await app.log(designDay), isNull);
      await app.save();
      await app.press(tr.todayNewPeriodNo);
      expect(app.isOpen, isFalse);
      final log = (await app.log(designDay))!;
      expect(log.notPeriod, isTrue);
      expect(log.bleeding, Bleeding.medium);
      expect(log.pain, 2);
      expect(await app.diary.readPeriods(), hasLength(7));
    });

    testWidgets('next to a period belongs to it and asks nothing', (
      tester,
    ) async {
      late Period last;
      final app = await pumpLog(
        tester,
        prepare: (diary) async {
          await addExample(diary);
          last = (await diary.readPeriods()).last;
        },
      );
      await app.icon(RegulaGlyph.close);
      final next = last.end.addDays(1);
      await openLog(tester, next);
      await app.bleeding(tr.flowMedium);
      await app.save();
      expect(find.text(tr.todayNewPeriodTitle), findsNothing);
      expect(app.isOpen, isFalse);
      expect((await app.log(next))!.notPeriod, isFalse);
      final periods = await app.diary.readPeriods();
      expect(periods, hasLength(7));
      expect((periods.last.start, periods.last.end), (last.start, next));
    });

    testWidgets('a new period', (tester) async {
      final app = await pumpLog(tester, prepare: addExample);
      await app.bleeding(tr.flowMedium);
      await app.save();
      await app.press(tr.todayNewPeriodYes);
      expect((await app.diary.readPeriods()).last.start, designDay);
    });

    testWidgets('that takes a period with a note away asks', (tester) async {
      final app = await pumpLog(tester, prepare: addPeriodWithNote);
      await app.bleeding(tr.flowNone);
      await app.chip(tr.labelCramps);
      await app.save();
      expect(find.text(tr.todayPeriodRemoved), findsOneWidget);
      await app.press(tr.cancel);
      expect((await app.log(designDay))!.bleeding, Bleeding.medium);
      expect(await app.labels(designDay), isEmpty);
      await app.save();
      await app.press(tr.todayPeriodChange);
      expect((await app.log(designDay))!.bleeding, Bleeding.none);
      expect(await app.labels(designDay), {'cramps': 1});
    });

    Future<void> twoDays(TestDiary diary) async {
      await addExample(diary);
      for (final (day, level) in [
        (designDay.addDays(-2), Bleeding.light),
        (yesterday, Bleeding.medium),
      ]) {
        await diary.saveDayLog(
          DayLog(day: day, bleeding: level, notPeriod: true),
        );
      }
    }

    testWidgets('between periods on several days can become a period', (
      tester,
    ) async {
      final app = await pumpLog(tester, prepare: twoDays);
      await app.bleeding(tr.flowLight);
      await app.save();
      await app.press(tr.todayNewPeriodNo);
      expect(find.text(tr.logInBetweenTitle), findsOneWidget);
      expect(find.textContaining('20-22 Aralık'), findsOneWidget);
      await app.press(tr.logInBetweenYes);
      expect(app.isOpen, isFalse);
      final period = (await app.diary.readPeriods()).last;
      expect(period.start, designDay.addDays(-2));
      expect(period.end, designDay);
      expect((await app.log(yesterday))!.bleeding, Bleeding.medium);
    });

    testWidgets('is suggested once for the same days', (tester) async {
      final app = await pumpLog(tester, prepare: twoDays, open: yesterday);
      await app.bleeding(tr.flowHeavy);
      await app.save();
      expect(find.text(tr.logInBetweenTitle), findsOneWidget);
      await app.press(tr.todayNewPeriodNo);
      expect(app.isOpen, isFalse);
      expect(await app.diary.readPeriods(), hasLength(7));
      await openLog(tester, designDay);
      await app.bleeding(tr.flowLight);
      await app.save();
      await app.press(tr.todayNewPeriodNo);
      expect(find.text(tr.logInBetweenTitle), findsNothing);
      expect(app.isOpen, isFalse);
    });
  });

  group('medication', () {
    testWidgets('name, dose and time, and it is offered again', (tester) async {
      final app = await pumpLog(tester, prepare: _labelsOnly);
      await app.press(tr.logMedicationAdd);
      await app.type(tr.logMedicationName, '  Magnezyum ');
      await app.type(tr.logMedicationDose, '200  mg');
      await app.press(tr.logMedicationKindSupplement);
      await app.press('09:00');
      await app.icon2(tr.logTimeMore(tr.logTimeMinute));
      await app.icon2(tr.logTimeLess(tr.logTimeHour));
      await app.press(tr.done);
      await app.press(tr.logMedicationToList);
      expect(await app.medications(designDay), isEmpty, reason: 'not saved');
      await app.save();
      expect(await app.medications(designDay), [
        'Magnezyum|200 mg|supplement|485',
      ]);

      await openLog(tester, designDay.addDays(-3));
      expect(find.text('Magnezyum 200 mg'), findsOneWidget);
      expect(find.text(tr.logMedicationNotYet), findsNothing);
      await app.press(tr.logMedicationAdd);
      await app.type(tr.logMedicationName, 'magn');
      await tester.ensureVisible(find.text('Magnezyum 200 mg').last);
      await tester.tap(find.text('Magnezyum 200 mg').last);
      await tester.pumpAndSettle();
      // Saving takes what stands in the fields.
      await app.save();
      expect(await app.medications(designDay.addDays(-3)), [
        'Magnezyum|200 mg|supplement|null',
      ]);
      expect(
        await app.diary.customSelect('SELECT id FROM medications').get(),
        hasLength(1),
      );
    });

    testWidgets('one tap for a known one, and it can be removed', (
      tester,
    ) async {
      final app = await pumpLog(tester, prepare: addLogDesign);
      app.now = _at(designDay, 14);
      expect(find.text(tr.logMedicationNotYet), findsOneWidget);
      await tester.ensureVisible(find.byType(RegulaSwitch).last);
      await tester.tap(find.byType(RegulaSwitch).last);
      await tester.pumpAndSettle();
      expect(find.text('14:10'), findsOneWidget);
      await app.press('İbuprofen 400 mg');
      await app.press(tr.logMedicationRemove);
      await app.save();
      expect(await app.medications(designDay), [
        'Magnezyum|null|supplement|850',
      ]);
      // Its only record is gone, so the name is too.
      expect(
        [
          for (final used in await app.diary.readUsedMedications())
            used.medication.name,
        ],
        ['Magnezyum'],
      );
    });

    testWidgets('a dose without a name is not lost silently', (tester) async {
      final app = await pumpLog(tester, prepare: _labelsOnly);
      await app.press(tr.logMedicationAdd);
      await app.type(tr.logMedicationDose, '5 mg');
      await app.save();
      expect(app.isOpen, isTrue);
      expect(find.text(tr.logMedicationNameMissing), findsOneWidget);
    });
  });

  group('days', () {
    testWidgets('the arrows, and no day after today', (tester) async {
      final app = await pumpLog(tester, prepare: _labelsOnly);
      VoidCallback? next() => tester
          .widget<RegulaIconButton>(
            find.byWidgetPredicate(
              (widget) =>
                  widget is RegulaIconButton &&
                  widget.glyph == RegulaGlyph.forward,
            ),
          )
          .onPressed;
      expect(next(), isNull);
      await app.icon(RegulaGlyph.back);
      expect(find.text('21 Aralık Pazartesi'), findsOneWidget);
      expect(find.text(tr.logNoteHintPast), findsOneWidget);
      expect(next(), isNotNull);
      await app.icon(RegulaGlyph.forward);
      expect(find.text('22 Aralık Salı'), findsOneWidget);
    });

    testWidgets('a day after today opens only if it has a record', (
      tester,
    ) async {
      final later = designDay.addDays(3);
      final app = await pumpLog(tester, open: later, prepare: _labelsOnly);
      expect(find.text('22 Aralık Salı'), findsOneWidget);
      await app.icon(RegulaGlyph.close);
      await app.diary.saveDayLog(DayLog(day: later, pain: 1));
      await openLog(tester, later);
      expect(find.text('25 Aralık Cuma'), findsOneWidget);
      await app.pain(2);
      await app.save();
      expect((await app.log(later))!.pain, 2);
    });

    testWidgets('back from a day after today, with the changes thrown away', (
      tester,
    ) async {
      final later = designDay.addDays(5);
      final app = await pumpLog(
        tester,
        open: later,
        prepare: (diary) async {
          await _labelsOnly(diary);
          await diary.saveDayLog(DayLog(day: later, pain: 1));
        },
      );
      expect(find.text('27 Aralık Pazar'), findsOneWidget);
      await app.pain(4);
      await app.icon(RegulaGlyph.back);
      await app.press(tr.logLeaveDiscard);
      // The days between have no record and cannot get one.
      expect(find.text('22 Aralık Salı'), findsOneWidget);
      expect((await app.log(later))!.pain, 1);
    });

    testWidgets('nothing is written when the clock was set back meanwhile', (
      tester,
    ) async {
      final app = await pumpLog(tester, prepare: _labelsOnly);
      await app.pain(4);
      app.now = _at(yesterday);
      await app.save();
      expect(app.isOpen, isTrue);
      expect(find.text(tr.periodInFuture), findsOneWidget);
      expect(await app.log(designDay), isNull);
      expect(app.diary.logs, isEmpty);
      app.now = _at(designDay);
      await app.save();
      expect((await app.log(designDay))!.pain, 4);
    });

    testWidgets('midnight without changes shows the new day', (tester) async {
      final app = await pumpLog(tester, prepare: _labelsOnly);
      app.now = _at(designDay.addDays(1), 0);
      await tester.pump(const Duration(minutes: 1));
      await tester.pumpAndSettle();
      expect(find.text('23 Aralık Çarşamba'), findsOneWidget);
      await app.pain(1);
      await app.save();
      expect(await app.log(designDay), isNull);
      expect((await app.log(designDay.addDays(1)))!.pain, 1);
    });

    testWidgets('midnight with changes asks for which day they are', (
      tester,
    ) async {
      final app = await pumpLog(tester, prepare: _labelsOnly);
      await app.pain(4);
      app.now = _at(designDay.addDays(1), 0);
      // Before the minute is over.
      await app.save();
      expect(find.text(tr.logDayOverBody('22 Aralık')), findsOneWidget);
      await app.press(tr.logLeaveStay);
      expect(await app.log(designDay), isNull);
      await app.save();
      await app.press(tr.logDayOverYes);
      expect((await app.log(designDay))!.pain, 4);
      expect(await app.log(designDay.addDays(1)), isNull);
      expect(app.reminders.noted, 0, reason: 'nothing is recorded today');
    });

    testWidgets('the reminder learns of a record of today', (tester) async {
      Future<TodayApp> open(Day day) async {
        final app = await pumpToday(
          tester,
          prepare: (diary) async {
            await _labelsOnly(diary);
            await diary.saveDayLog(DayLog(day: designDay, pain: 1));
          },
        );
        // Today has said it. From here on only the record screen does.
        expect(app.reminders.noted, 1);
        app.reminders.noted = 0;
        await openLog(tester, day);
        expect(app.reminders.noted, 1, reason: 'when it opens');
        await app.pain(3);
        return app;
      }

      var app = await open(designDay);
      await app.save();
      expect(app.reminders.noted, 2, reason: 'after saving today');
      await tester.pumpWidget(const SizedBox());

      app = await open(yesterday);
      await app.save();
      expect((await app.log(yesterday))!.pain, 3);
      expect(app.reminders.noted, 1, reason: 'not for another day');
    });
  });

  group('leaving', () {
    testWidgets('asks once something is unsaved', (tester) async {
      final app = await pumpLog(tester, prepare: _labelsOnly);
      await app.pain(4);
      await app.icon(RegulaGlyph.close);
      expect(find.text(tr.logLeaveTitle), findsOneWidget);
      await app.press(tr.logLeaveStay);
      expect(app.isOpen, isTrue);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text(tr.logLeaveTitle), findsOneWidget);
      await app.press(tr.logLeaveDiscard);
      expect(app.isOpen, isFalse);
      expect(await app.log(designDay), isNull);
      expect(await app.diary.readLogDraft(designDay), isNull);
      await openLog(tester, designDay);
      expect(find.text(tr.logDraftBack), findsNothing);
      await app.pain(4);
      await app.icon(RegulaGlyph.close);
      await tester.tap(find.text(tr.save).last);
      await tester.pumpAndSettle();
      expect(app.isOpen, isFalse);
      expect((await app.log(designDay))!.pain, 4);
    });

    testWidgets('for another day asks too', (tester) async {
      final app = await pumpLog(tester, prepare: _labelsOnly);
      await app.type(tr.logNote, 'word');
      await app.icon(RegulaGlyph.back);
      await app.press(tr.logLeaveDiscard);
      expect(find.text('21 Aralık Pazartesi'), findsOneWidget);
      expect(find.text('word'), findsNothing);
      expect(await app.log(designDay), isNull);
    });
  });

  group('the draft', () {
    testWidgets('holds everything and can be thrown away', (tester) async {
      final app = await pumpLog(tester, prepare: addLogDesign);
      await app.pain(5);
      await app.chip(tr.labelCramps);
      await app.chip(tr.labelFatigue);
      await app.type(tr.logNote, 'half a sent');
      await app.press('İbuprofen 400 mg');
      await app.press(tr.logMedicationRemove);
      await app.press(tr.logMedicationAdd);
      await app.type(tr.logMedicationName, 'Demi');
      await app.draftTime();
      // As after a lock: the screen goes without a question.
      Navigator.of(tester.element(find.byType(LogScreen))).pop();
      await tester.pumpAndSettle();
      expect((await app.log(designDay))!.pain, 3, reason: 'only a draft');

      await openLog(tester, yesterday);
      expect(find.text(tr.logDraftBack), findsNothing);
      await app.icon(RegulaGlyph.close);
      await openLog(tester, designDay);
      expect(find.text(tr.logDraftBack), findsOneWidget);
      expect(find.text('half a sent'), findsOneWidget);
      expect(find.text('İbuprofen 400 mg'), findsOneWidget, reason: 'offered');
      expect(
        tester
            .widget<RegulaTextField>(
              find.byWidgetPredicate(
                (widget) =>
                    widget is RegulaTextField &&
                    widget.label == tr.logMedicationName,
              ),
            )
            .controller
            .text,
        'Demi',
      );
      await app.press(tr.logDraftDiscard);
      expect(find.text('half a sent'), findsNothing);
      expect(await app.diary.readLogDraft(designDay), isNull);
      await app.icon(RegulaGlyph.close);
      expect(app.isOpen, isFalse);
    });

    // Everything within the time that the draft waits for.
    const soon = Duration(milliseconds: 10);

    for (final (name, change, undo) in [
      (
        'pain',
        (TodayApp app) => app.pain(3),
        (TodayApp app) => app.tester.tap(
          find.descendant(of: find.byType(PainScale), matching: find.text('3')),
        ),
      ),
      (
        'a note',
        (TodayApp app) => app.type(tr.logNote, 'word'),
        (TodayApp app) => app.tester.enterText(app.field(tr.logNote), ''),
      ),
    ]) {
      for (final (exit, button) in [
        ('another day', _iconButton(RegulaGlyph.back)),
        ('closing', _iconButton(RegulaGlyph.close)),
        ('the labels', find.text(tr.edit)),
      ]) {
        testWidgets('goes with a change that is taken back: $name, $exit', (
          tester,
        ) async {
          final app = await pumpLog(tester, prepare: _labelsOnly);
          await change(app);
          await app.draftTime();
          expect(await app.diary.readLogDraft(designDay), isNotNull);
          await undo(app);
          await tester.pump(soon);
          await tester.ensureVisible(button);
          await tester.pump(soon);
          await tester.tap(button);
          await tester.pump(soon);
          await tester.pump(soon);
          expect(await app.diary.readLogDraft(designDay), isNull);
          await tester.pumpAndSettle();
          switch (exit) {
            case 'another day':
              expect(find.text('21 Aralık Pazartesi'), findsOneWidget);
              await app.icon(RegulaGlyph.forward);
            case 'closing':
              expect(app.isOpen, isFalse);
              await openLog(tester, designDay);
            default:
              await tester.tap(find.byType(RegulaIconButton).first);
              await tester.pumpAndSettle();
          }
          expect(find.text('22 Aralık Salı'), findsOneWidget);
          expect(find.text(tr.logDraftBack), findsNothing);
          await app.save();
          expect(await app.log(designDay), isNull);
        });
      }
    }

    testWidgets('gives way to what was recorded later', (tester) async {
      final app = await pumpLog(tester, prepare: addLogDesign);
      await app.pain(1);
      await app.mood(tr.moodVeryGood);
      await app.chip(tr.labelCramps);
      await app.chip(tr.labelFatigue);
      await app.draftTime();
      Navigator.of(tester.element(find.byType(LogScreen))).pop();
      await tester.pumpAndSettle();
      final log = (await app.log(designDay))!;
      await app.diary.saveDayLog(log.copyWith(pain: () => 5));
      await addLabel(app.diary, BuiltInLabel.cramps, designDay, 1);

      await openLog(tester, designDay);
      expect(find.text(tr.logDraftBack), findsOneWidget, reason: 'the mood');
      await app.save();
      final saved = (await app.log(designDay))!;
      expect((saved.pain, saved.mood), (5, 5));
      expect(await app.labels(designDay), {
        'cramps': 1,
        'fatigue': 2,
        'bloating': 1,
      });
    });

    testWidgets('of which nothing fits any more is not mentioned', (
      tester,
    ) async {
      final app = await pumpLog(tester, prepare: _labelsOnly);
      await app.pain(1);
      await app.draftTime();
      Navigator.of(tester.element(find.byType(LogScreen))).pop();
      await tester.pumpAndSettle();
      await app.diary.saveDayLog(DayLog(day: designDay, pain: 5));
      await openLog(tester, designDay);
      expect(find.text(tr.logDraftBack), findsNothing);
      await app.icon(RegulaGlyph.close);
      expect(app.isOpen, isFalse);
      expect((await app.log(designDay))!.pain, 5);
      expect(await app.diary.readLogDraft(designDay), isNull);
    });

    testWidgets('that could not be written is tried again', (tester) async {
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      final diary = LogDiary();
      final app = await pumpLog(tester, using: diary, prepare: _labelsOnly);
      diary.draftsBroken = true;
      await app.pain(4);
      await app.draftTime();
      expect(await diary.readLogDraft(designDay), isNull);
      diary.draftsBroken = false;
      // Nothing is touched, only a minute passes.
      await tester.pump(const Duration(minutes: 1));
      await tester.pumpAndSettle();
      expect(await diary.readLogDraft(designDay), isNotNull);

      diary.draftsBroken = true;
      await app.pain(5);
      await app.draftTime();
      diary.draftsBroken = false;
      final old = await diary.readLogDraft(designDay);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      await tester.pumpAndSettle();
      expect(await diary.readLogDraft(designDay), isNot(old));
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    });

    testWidgets('is not written again right after saving', (tester) async {
      // Only leaving this state counts.
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      final diary = LogDiary();
      final app = await pumpLog(tester, using: diary, prepare: _labelsOnly);
      await app.pain(4);
      // The app goes while the day is read again.
      final gate = Completer<void>();
      diary.afterSaving = () {
        diary.gate = gate;
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.inactive,
        );
      };
      await app.save();
      expect(diary.gate, isNotNull);
      expect((await app.log(designDay))!.pain, 4);
      expect(await diary.readLogDraft(designDay), isNull);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      gate.complete();
      await tester.pumpAndSettle();
      expect(app.isOpen, isFalse);
      expect(await diary.readLogDraft(designDay), isNull);
    });

    testWidgets('that cannot be read is no draft', (tester) async {
      for (final text in [
        '',
        '[1]',
        // The first format.
        '{"values":{"pain":4},"labels":{},"removed":[],"minutes":{},'
            '"added":[],"typing":null}',
        '{"format":2,"values":{"pain":[null,99],"mood":[null,"x"]},'
            '"labels":{"1":[null,99],"x":[]},"removed":{"7":null},'
            '"minutes":{"7":3},"added":[1],"typing":"x"}',
      ]) {
        final app = await pumpLog(
          tester,
          prepare: (diary) async {
            await _labelsOnly(diary);
            await diary.writeLogDraft(designDay, text);
          },
        );
        expect(find.text(tr.logDraftBack), findsNothing);
        await app.icon(RegulaGlyph.close);
        expect(app.isOpen, isFalse);
        expect(await app.log(designDay), isNull);
        await tester.pumpWidget(const SizedBox());
      }
    });
  });

  testWidgets('with the keyboard the note and the button can be seen', (
    tester,
  ) async {
    for (final scale in [1.0, 2.0]) {
      useDesignDevice(tester, scale: scale);
      final app = await pumpLog(tester, prepare: addLogDesign);
      await tester.ensureVisible(app.field(tr.logNote));
      await tester.tap(app.field(tr.logNote));
      tester.view.viewInsets = const FakeViewPadding(bottom: 672);
      await tester.pumpAndSettle();
      await tester.enterText(app.field(tr.logNote), 'one\ntwo\nthree');
      await tester.pumpAndSettle();
      expect(tester.getBottomRight(find.text(tr.save)).dy, lessThan(844 - 336));
      final field = tester.getRect(app.field(tr.logNote));
      final button = tester.getRect(find.widgetWithText(TextButton, tr.save));
      expect(field.bottom, lessThanOrEqualTo(button.top));
      tester.view.viewInsets = FakeViewPadding.zero;
      await tester.pumpWidget(const SizedBox());
    }
  });
}

extension on TodayApp {
  /// An icon button by its screen reader name.
  Future<void> icon2(String name) async {
    await tester.tap(
      find.byWidgetPredicate(
        (widget) => widget is RegulaIconButton && widget.semanticLabel == name,
      ),
    );
    await tester.pumpAndSettle();
  }
}
