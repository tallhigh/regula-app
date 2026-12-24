import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:regula/data/cipher.dart';
import 'package:regula/data/regula_database.dart';
import 'package:regula/domain/day.dart';
import 'package:regula/domain/label_catalog.dart';
import 'package:regula/domain/records.dart';
import 'package:regula/domain/reminder_schedule.dart';
import 'package:regula/features/labels/labels_screen.dart';
import 'package:regula/features/log/log_screen.dart';
import 'package:regula/ui/components/regula_icon.dart';
import 'package:regula/ui/components/regula_icon_button.dart';
import 'package:regula/ui/components/regula_switch.dart';
import 'package:regula/ui/components/regula_text_field.dart';
import 'package:regula/ui/components/severity_chip.dart';

import '../../data/support.dart';
import '../../services/session/support.dart' show dump;
import '../../support/golden.dart';
import 'support.dart';

Future<void> _labelsOnly(RegulaDatabase diary) =>
    diary.setUpLabels({TrackingTopic.irregularCycle});

LocalMoment _at(Day day, [int hour = 9]) =>
    LocalMoment(day, ClockTime(hour, 10));

/// Encrypted as on the phone, but without its own isolate.
TestDiary _encryptedDiary() => TestDiary(
  NativeDatabase(
    tempDatabaseFile()..parent.createSync(recursive: true),
    setup: (database) => unlock(database, testKey()),
  ),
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
        using: _encryptedDiary(),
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
        using: _encryptedDiary(),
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

    testWidgets('the link opens the labels and keeps the changes', (
      tester,
    ) async {
      final app = await pumpLog(tester, prepare: _labelsOnly);
      await app.pain(2);
      await app.press(tr.edit);
      expect(find.byType(LabelsScreen), findsOneWidget);
      final itching = (await app.diary.readLabels()).firstWhere(
        (label) => label.key == BuiltInLabel.itching.name,
      );
      await app.diary.setLabelEnabled(itching.id, enabled: true);
      Navigator.of(tester.element(find.byType(LabelsScreen))).pop();
      await tester.pumpAndSettle();
      expect(find.text(tr.labelItching), findsOneWidget);
      await app.save();
      expect((await app.log(designDay))!.pain, 2);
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
      final app = await pumpToday(
        tester,
        prepare: (diary) async {
          await _labelsOnly(diary);
          await diary.saveDayLog(DayLog(day: designDay, pain: 1));
        },
      );
      app.reminders.noted = 0;
      await openLog(tester, yesterday);
      expect(app.reminders.noted, 1);
      await app.pain(1);
      await app.save();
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

    testWidgets('that cannot be read is no draft', (tester) async {
      for (final text in ['', '[1]', '{"values":{"pain":99,"mood":"x"}}']) {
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
