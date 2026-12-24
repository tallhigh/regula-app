import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:regula/domain/custom_labels.dart';
import 'package:regula/domain/day.dart';
import 'package:regula/domain/entitlement.dart';
import 'package:regula/domain/label_catalog.dart';
import 'package:regula/domain/records.dart';
import 'package:regula/features/labels/labels_screen.dart';
import 'package:regula/features/paywall/paywall_screen.dart';
import 'package:regula/ui/components/list_group.dart';
import 'package:regula/ui/components/regula_icon.dart';
import 'package:regula/ui/components/regula_icon_button.dart';
import 'package:regula/ui/components/regula_switch.dart';

import '../../support/golden.dart';
import '../../support/overflow.dart';
import 'support.dart';

void main() {
  setUpAll(loadAppFonts);

  Finder switchOf(String name) => find.descendant(
    of: find.widgetWithText(RegulaSwitchRow, name),
    matching: find.byType(RegulaSwitch),
  );

  Future<void> search(WidgetTester tester, String text) async {
    await tester.enterText(find.byType(TextField).first, text);
    await tester.pumpAndSettle();
  }

  List<String> shown(WidgetTester tester) => [
    for (final row in tester.widgetList<RegulaSwitchRow>(
      find.byType(RegulaSwitchRow),
    ))
      row.title,
  ];

  Future<void> arrange(WidgetTester tester) =>
      tapOn(tester, find.text(tr.labelsArrange));

  Future<void> openForm(WidgetTester tester, String name) async {
    await arrange(tester);
    await tapOn(tester, iconButton(RegulaGlyph.edit, name));
  }

  Future<void> save(WidgetTester tester) => tapOn(tester, find.text(tr.save));

  Finder nameField() => find.byType(TextField).last;

  group('the list', () {
    testWidgets('has every label in its group, own labels last', (
      tester,
    ) async {
      await pumpLabels(tester);
      expect(shown(tester), hasLength(BuiltInLabel.values.length + 2));
      expect(shown(tester).first, tr.labelCramps);
      expect(shown(tester).skip(BuiltInLabel.values.length), [
        'Soğuk hava',
        'Ofis günü',
      ]);
      expect(
        [
          for (final group in tester.widgetList<RegulaListGroup>(
            find.byType(RegulaListGroup),
          ))
            group.title,
        ],
        [
          ...[tr.labelGroupPain, tr.labelGroupMood, tr.labelGroupBody],
          ...[tr.labelGroupDigestion, tr.labelGroupSkin, tr.labelGroupPcos],
          ...[tr.labelGroupPmdd, tr.labelGroupEndometriosis],
          ...[tr.labelGroupMigraine, tr.labelGroupTrigger],
          tr.labelGroupCustom,
        ],
      );
    });

    testWidgets('a switch closes and opens a label and keeps its records', (
      tester,
    ) async {
      final (_, diary) = await pumpLabels(
        tester,
        prepare: (diary) async {
          await addLabelsDesign(diary);
          await addSymptom(diary, designDay, BuiltInLabel.cramps);
        },
      );
      await tapOn(tester, switchOf(tr.labelCramps));
      expect((await diary.builtIn(BuiltInLabel.cramps)).enabled, isFalse);
      expect(await diary.readDayLabels(designDay), hasLength(1));
      await tapOn(tester, switchOf(tr.labelCramps));
      expect((await diary.builtIn(BuiltInLabel.cramps)).enabled, isTrue);
    });

    testWidgets('a switch that is not stored goes back', (tester) async {
      final (_, diary) = await pumpLabels(tester);
      diary.labelWritesBroken = true;
      await tapOn(tester, switchOf(tr.labelCramps));
      expect(find.text(tr.saveFailed), findsOneWidget);
      expect(
        tester.widget<RegulaSwitch>(switchOf(tr.labelCramps)).value,
        isTrue,
      );
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      expect(find.text(tr.saveFailed), findsNothing);
    });

    testWidgets('a failed read can be tried again', (tester) async {
      final (app, diary) = await pumpLabels(
        tester,
        beforeOpening: (diary) => diary.labelsBroken = true,
      );
      expect(find.text(tr.loadFailed), findsOneWidget);
      expect(iconButton(RegulaGlyph.plus), findsNothing);
      diary.labelsBroken = false;
      await app.press(tr.tryAgain);
      expect(shown(tester), isNotEmpty);
    });
  });

  group('the search', () {
    testWidgets('in Turkish I is ı and İ is i', (tester) async {
      await pumpLabels(
        tester,
        prepare: (diary) async {
          await diary.setUpLabels({TrackingTopic.irregularCycle});
          await addCustom(diary, ['Ilık duş', 'İlik ağrısı', 'ILICA']);
        },
      );
      final withDots = [tr.labelIrritability, tr.labelPainDuringSex];
      final sensitive = [tr.labelLightSensitivity, tr.labelSoundSensitivity];
      for (final (query, names) in [
        ('ILI', [...sensitive, 'Ilık duş', 'ILICA']),
        ('ılı', [...sensitive, 'Ilık duş', 'ILICA']),
        ('İLİ', [...withDots, 'İlik ağrısı']),
        ('ili', [...withDots, 'İlik ağrısı']),
        ('IŞIĞA', [tr.labelLightSensitivity]),
        ('ışığa', [tr.labelLightSensitivity]),
        ('İSHAL', [tr.labelDiarrhea]),
        ('ishal', [tr.labelDiarrhea]),
        ('  KRAMP ', [tr.labelCramps]),
      ]) {
        await search(tester, query);
        expect(shown(tester), names, reason: query);
      }
      await search(tester, '');
      expect(shown(tester), hasLength(BuiltInLabel.values.length + 3));
    });

    testWidgets('in another language finds a Turkish name in any case', (
      tester,
    ) async {
      tester.platformDispatcher.localeTestValue = const Locale('de', 'DE');
      addTearDown(tester.platformDispatcher.clearLocaleTestValue);
      await pumpLabels(
        tester,
        prepare: (diary) async {
          await diary.setUpLabels({TrackingTopic.irregularCycle});
          await addCustom(diary, ['Işık', 'İstanbul']);
        },
      );
      for (final (query, name) in [
        ('IŞIK', 'Işık'),
        ('ışık', 'Işık'),
        ('istan', 'İstanbul'),
        ('İSTAN', 'İstanbul'),
      ]) {
        await search(tester, query);
        expect(shown(tester), [name], reason: query);
      }
    });

    testWidgets('that finds nothing says so and can be cleared', (
      tester,
    ) async {
      final (app, _) = await pumpLabels(tester);
      await search(tester, 'qqq');
      expect(shown(tester), isEmpty);
      expect(find.text(tr.labelsNotFound), findsOneWidget);
      await app.press(tr.labelsClearSearch);
      expect(shown(tester), isNotEmpty);
    });
  });

  group('the order', () {
    testWidgets('changes inside a group and stays', (tester) async {
      final (_, diary) = await pumpLabels(tester);
      await arrange(tester);
      await tapOn(tester, iconButton(RegulaGlyph.down, tr.labelCramps));
      await tapOn(tester, iconButton(RegulaGlyph.down, tr.labelCramps));
      await tapOn(tester, iconButton(RegulaGlyph.up, 'Ofis günü'));
      await tapOn(tester, find.text(tr.labelsArrangeDone));
      expect(shown(tester).take(3), [
        tr.labelLowerBackPain,
        tr.labelHeadache,
        tr.labelCramps,
      ]);
      expect(await diary.customNames(), ['Ofis günü', 'Soğuk hava']);

      // Runs whenever the diary is opened.
      final before = [for (final l in await diary.readLabels()) l.id];
      await diary.updateLabelCatalog();
      expect([for (final l in await diary.readLabels()) l.id], before);
    });

    testWidgets('ends at both sides of the group', (tester) async {
      await pumpLabels(tester);
      await arrange(tester);
      bool works(RegulaGlyph glyph, String name) =>
          tester.widget<RegulaIconButton>(iconButton(glyph, name)).onPressed !=
          null;
      expect(works(RegulaGlyph.up, tr.labelCramps), isFalse);
      expect(works(RegulaGlyph.down, tr.labelCramps), isTrue);
      expect(works(RegulaGlyph.down, 'Ofis günü'), isFalse);
    });

    testWidgets('cannot be changed while searching', (tester) async {
      await pumpLabels(tester);
      await arrange(tester);
      await search(tester, 'ofis');
      expect(iconButton(RegulaGlyph.up), findsNothing);
      expect(iconButton(RegulaGlyph.edit), findsOneWidget);
    });
  });

  group('a new label', () {
    testWidgets('is stored with its kind and shown', (tester) async {
      final (_, diary) = await pumpLabels(tester);
      await tapOn(tester, iconButton(RegulaGlyph.plus));
      await tester.enterText(nameField(), '  Uzun   toplantı ');
      await tapOn(tester, find.text(tr.labelsKindSeverity).last);
      await save(tester);
      final label = (await diary.custom()).last;
      expect(label.customName, 'Uzun toplantı');
      expect(label.kind, LabelKind.severity);
      expect(label.enabled, isTrue);
      expect(shown(tester).last, 'Uzun toplantı');
      expect(find.text(tr.labelsAdded), findsOneWidget);
    });

    testWidgets('cannot have the name of another label', (tester) async {
      final (_, diary) = await pumpLabels(tester);
      await tapOn(tester, iconButton(RegulaGlyph.plus));
      for (final name in [
        ...['Ofis günü', ' OFİS  GÜNÜ ', 'soğuk hava'],
        // Built in, also in another language.
        ...['kramp', 'İSHAL', 'cramps'],
      ]) {
        await tester.enterText(nameField(), name);
        await tester.pumpAndSettle();
        expect(find.text(tr.labelsNameTaken), findsNothing);
        await save(tester);
        expect(find.text(tr.labelsNameTaken), findsOneWidget, reason: name);
      }
      expect(await diary.custom(), hasLength(2));
    });

    testWidgets('needs a name of 1 to 30 characters', (tester) async {
      final (_, diary) = await pumpLabels(tester);
      await tapOn(tester, iconButton(RegulaGlyph.plus));
      await save(tester);
      expect(find.text(tr.labelsNameEmpty), findsOneWidget);
      await tester.enterText(nameField(), longName);
      await save(tester);
      expect(
        find.text(tr.labelsNameTooLong(maxLabelNameLength)),
        findsOneWidget,
      );
      expect(await diary.custom(), hasLength(2));
    });
  });

  group('the free plan', () {
    testWidgets('has room for three, then offers the plans', (tester) async {
      final (app, diary) = await pumpLabels(tester);
      expect(find.text(tr.labelsPlanRoom(2, 3)), findsOneWidget);
      await tapOn(tester, iconButton(RegulaGlyph.plus));
      await tester.enterText(nameField(), 'Üçüncü');
      await save(tester);
      expect(find.text(tr.labelsPlanRoom(3, 3)), findsOneWidget);

      await tapOn(tester, iconButton(RegulaGlyph.plus));
      expect(find.text(tr.labelsFullTitle), findsOneWidget);
      expect(find.text(tr.labelsNewTitle), findsNothing);
      await app.press(tr.cancel);
      expect(find.byType(LabelsScreen), findsOneWidget);
      await tapOn(tester, iconButton(RegulaGlyph.plus));
      await tapOn(tester, find.text(tr.labelsRemoveLimit).last);
      expect(find.byType(PaywallScreen), findsOneWidget);
      expect(find.text(tr.paywallTitlePlus), findsOneWidget);
      expect(await diary.custom(), hasLength(3));
    });

    testWidgets('the link below the list opens the plans', (tester) async {
      final (app, _) = await pumpLabels(tester);
      await app.press(tr.labelsRemoveLimit);
      expect(find.byType(PaywallScreen), findsOneWidget);
      expect(find.text(tr.paywallTitlePlus), findsOneWidget);
    });

    testWidgets('after a paid plan all labels work, only a new one does not', (
      tester,
    ) async {
      final (app, diary) = await pumpLabels(
        tester,
        prepare: (diary) async {
          await diary.setUpLabels({TrackingTopic.irregularCycle});
          await addCustom(diary, ['bir', 'iki', 'üç', 'dört', 'beş']);
        },
      );
      expect(find.text(tr.labelsPlanOver(3)), findsOneWidget);
      expect(await diary.custom(), hasLength(5));

      await tapOn(tester, switchOf('beş'));
      expect((await diary.custom()).last.enabled, isFalse);
      await openForm(tester, 'dört');
      await tester.enterText(nameField(), 'on');
      await save(tester);
      await tapOn(tester, iconButton(RegulaGlyph.up, 'on'));
      expect(await diary.customNames(), ['bir', 'iki', 'on', 'üç', 'beş']);
      await tapOn(tester, iconButton(RegulaGlyph.edit, 'bir'));
      await app.press(tr.labelsDelete);
      await app.press(tr.labelsDeleteConfirm);
      expect(await diary.customNames(), ['iki', 'on', 'üç', 'beş']);

      await tapOn(tester, iconButton(RegulaGlyph.plus));
      expect(find.text(tr.labelsFullTitle), findsOneWidget);
    });

    testWidgets('a paid plan has no limit and says nothing about one', (
      tester,
    ) async {
      final (_, diary) = await pumpLabels(
        tester,
        prepare: (diary) async {
          await diary.setUpLabels({TrackingTopic.irregularCycle});
          await addCustom(diary, ['bir', 'iki', 'üç']);
        },
        entitlement: Entitlement.plus,
      );
      expect(find.text(tr.labelsRemoveLimit), findsNothing);
      await tapOn(tester, iconButton(RegulaGlyph.plus));
      await tester.enterText(nameField(), 'dört');
      await save(tester);
      expect(await diary.custom(), hasLength(4));
    });
  });

  group('an own label', () {
    testWidgets('gets a new name, but not one that is taken', (tester) async {
      final (_, diary) = await pumpLabels(tester);
      await openForm(tester, 'Ofis günü');
      await tester.enterText(nameField(), 'SOĞUK HAVA');
      await save(tester);
      expect(find.text(tr.labelsNameTaken), findsOneWidget);
      await tester.enterText(nameField(), 'OFİS GÜNÜ');
      await save(tester);
      expect(await diary.customNames(), ['Soğuk hava', 'OFİS GÜNÜ']);
      expect(find.text('OFİS GÜNÜ'), findsOneWidget);
    });

    Future<(TodayApp, LabelsDiary)> pumpRecorded(WidgetTester tester) async {
      final result = await pumpLabels(
        tester,
        prepare: (diary) async {
          await addLabelsDesign(diary);
          final [cold, office] = await diary.custom();
          for (var day = 1; day <= 4; day++) {
            await diary.saveDayLabel(
              DayLabel(day: Day(2026, 12, day), labelId: office.id),
            );
          }
          await diary.saveDayLabel(
            DayLabel(day: Day(2026, 12, 1), labelId: cold.id),
          );
        },
      );
      await openForm(tester, 'Ofis günü');
      await result.$1.press(tr.labelsDelete);
      return result;
    }

    testWidgets('is deleted with its records, after a question', (
      tester,
    ) async {
      final (app, diary) = await pumpRecorded(tester);
      expect(
        find.text('${tr.labelsDeleteBody(4)}\n\n${tr.labelsDeleteHideHint}'),
        findsOneWidget,
      );
      expect(tr.labelsDeleteBody(4), contains('4 gündeki kaydı da silinir'));
      expect(tr.labelsDeleteBody(4), contains('geri alınamaz'));
      expect(await diary.custom(), hasLength(2));
      await app.press(tr.labelsDeleteConfirm);
      expect(await diary.customNames(), ['Soğuk hava']);
      expect(await diary.readDayLabels(Day(2026, 12, 1)), hasLength(1));
      expect(await diary.readDayLabels(Day(2026, 12, 2)), isEmpty);
      expect(find.text(tr.labelsDeleted), findsOneWidget);
    });

    testWidgets('can be hidden instead, which keeps its records', (
      tester,
    ) async {
      final (app, diary) = await pumpRecorded(tester);
      await app.press(tr.labelsHide);
      expect((await diary.custom()).last.enabled, isFalse);
      expect(await diary.countLabelDays((await diary.custom()).last.id), 4);
      expect(
        find.descendant(
          of: find.widgetWithText(RegulaActionRow, 'Ofis günü'),
          matching: find.text(tr.labelsHidden(tr.labelsKindPresence)),
        ),
        findsOneWidget,
      );
      // It is hidden already.
      await tapOn(tester, iconButton(RegulaGlyph.edit, 'Ofis günü'));
      await app.press(tr.labelsDelete);
      expect(find.text(tr.labelsHide), findsNothing);
      await app.press(tr.cancel);
      expect(await diary.custom(), hasLength(2));
    });

    testWidgets('a record added in the meantime is asked about', (
      tester,
    ) async {
      final (app, diary) = await pumpRecorded(tester);
      final office = (await diary.custom()).last;
      await diary.saveDayLabel(DayLabel(day: designDay, labelId: office.id));
      await app.press(tr.labelsDeleteConfirm);
      expect(await diary.custom(), hasLength(2));
      expect(find.textContaining(tr.labelsDeleteBody(5)), findsOneWidget);
      await app.press(tr.labelsDeleteConfirm);
      expect(await diary.custom(), hasLength(1));
    });
  });

  testWidgets('the screen reader gets a name for everything', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpLabels(tester);
    expect(find.bySemanticsLabel(tr.labelsSearch), findsOneWidget);
    expect(find.bySemanticsLabel(tr.labelsAdd), findsOneWidget);
    expect(
      tester.getSemantics(switchOf(tr.labelCramps)),
      isSemantics(
        label: '${tr.labelCramps}\n${tr.labelsKindSeverity}',
        hasToggledState: true,
        isToggled: true,
        hasTapAction: true,
      ),
    );
    await arrange(tester);
    expect(
      find.bySemanticsLabel(tr.labelsMoveDown(tr.labelCramps, 1, 4)),
      findsOneWidget,
    );
    expect(find.bySemanticsLabel(tr.labelsChange('Ofis günü')), findsOneWidget);
    handle.dispose();
  });

  for (final (size, scale) in [
    (goldenSize, 1.0),
    (goldenSize, 2.0),
    (const Size(320, 568), 1.0),
    (const Size(320, 568), 2.0),
  ]) {
    testWidgets('a name of 40 characters fits: $size x$scale', (tester) async {
      expect(longName.length, 40);
      useDesignDevice(tester, scale: scale);
      tester.view.physicalSize = size * goldenPixelRatio;
      await pumpLabels(
        tester,
        prepare: (diary) async {
          await addLabelsDesign(diary);
          await addCustom(diary, [longName, 'W' * 40]);
        },
      );
      for (final arranging in [false, true]) {
        if (arranging) await arrange(tester);
        expect(tester.takeException(), isNull);
        expect(clippedTexts(tester), isEmpty);
        for (final name in [longName, 'W' * 40]) {
          final text = tester.getRect(find.text(name));
          expect(text.left, greaterThanOrEqualTo(36));
          expect(text.right, lessThanOrEqualTo(size.width - 36));
          if (!arranging) {
            expect(
              text.right,
              lessThanOrEqualTo(tester.getRect(switchOf(name)).left),
            );
          }
        }
      }
    });
  }
}
