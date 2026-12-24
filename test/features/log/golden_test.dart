import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:regula/domain/day.dart';
import 'package:regula/domain/label_catalog.dart';
import 'package:regula/domain/records.dart';
import 'package:regula/features/log/log_data.dart';
import 'package:regula/l10n/generated/app_localizations.dart';
import 'package:regula/ui/components/regula_date_field.dart';
import 'package:regula/ui/components/regula_icon.dart';

import '../../support/golden.dart';
import '../../support/overflow.dart';
import '../calendar/support.dart' show addSpottingChain;
import 'support.dart';

const _turkish = Locale('tr', 'TR');

/// As high as `Log.png`, and higher where the text needs it.
double _height(double scale) => scale == 1 ? 1780 : 3700;

void main() {
  setUpAll(loadAppFonts);

  // The design is drawn for iOS.
  final ios = TargetPlatformVariant.only(TargetPlatform.iOS);

  Future<void> expectGolden(WidgetTester tester, String name) async {
    expect(tester.takeException(), isNull);
    expect(clippedTexts(tester), isEmpty);
    await expectLater(
      captureScreen(tester),
      matchesGoldenFile('goldens/$name.png'),
    );
  }

  void useSize(WidgetTester tester, Size size) =>
      tester.view.physicalSize = size * goldenPixelRatio;

  Future<void> setUpOnly(TestDiary diary) =>
      diary.setUpLabels({TrackingTopic.irregularCycle});

  for (final (variant, brightness, locale, scale) in [
    ('light', Brightness.light, _turkish, 1.0),
    ('dark', Brightness.dark, _turkish, 1.0),
    ('light_rtl', Brightness.light, const Locale('ar'), 1.0),
    ('light_text_200', Brightness.light, _turkish, 2.0),
  ]) {
    void useDevice(WidgetTester tester) => useDesignDevice(
      tester,
      brightness: brightness,
      locale: locale,
      scale: scale,
    );
    final l10n = lookupAppLocalizations(Locale(locale.languageCode));

    for (final (name, prepare) in [
      ('full', addLogDesign),
      ('empty', setUpOnly),
    ]) {
      testWidgets('$name golden: $variant', (tester) async {
        useDevice(tester);
        useSize(tester, Size(goldenSize.width, _height(scale)));
        await pumpLog(tester, prepare: prepare);
        await expectGolden(tester, '${name}_$variant');
      }, variant: ios);
    }

    // Recorded days that are joined with the only period.
    testWidgets('question join golden: $variant', (tester) async {
      useDevice(tester);
      final app = await pumpLog(
        tester,
        open: Day(2026, 11, 4),
        prepare: (diary) async {
          await setUpOnly(diary);
          await addSpottingChain(diary);
        },
      );
      await app.bleeding(l10n.flowMedium);
      await app.press(l10n.save);
      await app.press(l10n.todayNewPeriodYes);
      await expectGolden(tester, 'question_join_$variant');
    }, variant: ios);

    testWidgets('screen golden: $variant', (tester) async {
      useDevice(tester);
      await pumpLog(tester, prepare: addLogDesign);
      await expectGolden(tester, 'screen_$variant');
    }, variant: ios);

    testWidgets('small phone golden: $variant', (tester) async {
      useDevice(tester);
      useSize(tester, const Size(320, 568));
      tester.view.padding = const FakeViewPadding(top: 20 * goldenPixelRatio);
      await pumpLog(tester, prepare: addLogDesign);
      await expectGolden(tester, 'small_$variant');
    }, variant: ios);

    testWidgets('keyboard golden: $variant', (tester) async {
      useDevice(tester);
      final app = await pumpLog(tester, prepare: addLogDesign);
      await tester.ensureVisible(app.field(l10n.logNote));
      await tester.tap(app.field(l10n.logNote));
      tester.view.viewInsets = const FakeViewPadding(
        bottom: 336 * goldenPixelRatio,
      );
      await tester.pumpAndSettle();
      await expectGolden(tester, 'keyboard_$variant');
    }, variant: ios);

    testWidgets('leaving golden: $variant', (tester) async {
      useDevice(tester);
      final app = await pumpLog(tester, prepare: addLogDesign);
      await app.pain(4);
      await app.icon(RegulaGlyph.close);
      expect(find.text(l10n.logLeaveTitle), findsOneWidget);
      await expectGolden(tester, 'leave_$variant');
    }, variant: ios);

    testWidgets('no symptoms golden: $variant', (tester) async {
      useDevice(tester);
      useSize(tester, Size(goldenSize.width, _height(scale)));
      await pumpLog(
        tester,
        prepare: (diary) async {
          await setUpOnly(diary);
          await diary.saveDayLog(DayLog(day: designDay, noSymptoms: true));
        },
      );
      await expectGolden(tester, 'no_symptoms_$variant');
    }, variant: ios);

    testWidgets('medication golden: $variant', (tester) async {
      useDevice(tester);
      useSize(tester, Size(goldenSize.width, _height(scale) + 500));
      final app = await pumpLog(tester, prepare: addLogDesign);
      await app.press(l10n.logMedicationAdd);
      await expectGolden(tester, 'medication_$variant');
    }, variant: ios);

    testWidgets('clock golden: $variant', (tester) async {
      useDevice(tester);
      final app = await pumpLog(tester, prepare: addLogDesign);
      await app.press(l10n.logMedicationAdd);
      await tester.ensureVisible(find.byType(RegulaDateField));
      await tester.tap(find.byType(RegulaDateField));
      await tester.pumpAndSettle();
      expect(find.text(l10n.logTimeNone), findsOneWidget);
      await expectGolden(tester, 'clock_$variant');
    }, variant: ios);
  }

  for (final brightness in Brightness.values) {
    testWidgets('draft golden: ${brightness.name}', (tester) async {
      useDesignDevice(tester, brightness: brightness);
      await pumpLog(
        tester,
        prepare: (diary) async {
          await addLogDesign(diary);
          final stored = await readStoredDay(diary, designDay);
          const changes = LogChanges(values: {LogField.pain: 5});
          await diary.writeLogDraft(designDay, changes.encode(stored));
        },
      );
      expect(find.text(tr.logDraftBack), findsOneWidget);
      await expectGolden(tester, 'draft_${brightness.name}');
    }, variant: ios);

    testWidgets('loading golden: ${brightness.name}', (tester) async {
      useDesignDevice(tester, brightness: brightness);
      final app = await pumpToday(tester);
      final gate = app.diary.gate = Completer<void>();
      await openLog(tester, designDay);
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      expect(find.text(tr.todayLoading), findsOneWidget);
      await expectGolden(tester, 'loading_${brightness.name}');
      gate.complete();
      await tester.pumpAndSettle();
      expect(find.text(tr.save), findsOneWidget);
    }, variant: ios);

    testWidgets('read error golden: ${brightness.name}', (tester) async {
      useDesignDevice(tester, brightness: brightness);
      final app = await pumpToday(tester);
      app.diary.readBroken = true;
      await openLog(tester, designDay);
      await expectGolden(tester, 'read_error_${brightness.name}');
      app.diary.readBroken = false;
      await app.press(tr.tryAgain);
      expect(find.text(tr.save), findsOneWidget);
    }, variant: ios);

    testWidgets('save error golden: ${brightness.name}', (tester) async {
      useDesignDevice(tester, brightness: brightness);
      final app = await pumpLog(tester, prepare: addLogDesign);
      app.diary.writeBroken = true;
      await app.pain(4);
      await app.save();
      await expectGolden(tester, 'save_error_${brightness.name}');
    }, variant: ios);
  }
}
