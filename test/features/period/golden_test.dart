import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:regula/app/routes.dart';
import 'package:regula/domain/day.dart';
import 'package:regula/domain/records.dart';
import 'package:regula/ui/components/regula_button.dart';

import '../../support/golden.dart';
import '../../support/overflow.dart';
import '../calendar/support.dart';

void main() {
  setUpAll(loadAppFonts);

  // The design is drawn for iOS.
  final ios = TargetPlatformVariant.only(TargetPlatform.iOS);

  for (final (variant, brightness, locale, scale) in [
    ('light', Brightness.light, const Locale('tr', 'TR'), 1.0),
    ('dark', Brightness.dark, const Locale('tr', 'TR'), 1.0),
    ('light_rtl', Brightness.light, const Locale('ar'), 1.0),
    ('light_text_200', Brightness.light, const Locale('tr', 'TR'), 2.0),
  ]) {
    void golden(
      String name,
      Future<void> Function(WidgetTester tester, TodayApp app) open, {
      double? height,
      Future<void> Function(TestDiary diary) prepare = addExample,
    }) => testWidgets('$name golden: $variant', (tester) async {
      useDesignDevice(
        tester,
        brightness: brightness,
        locale: locale,
        scale: scale,
      );
      if (height != null) {
        // The whole screen, `Period-Edit.png` is taller than the phone too.
        tester.view.physicalSize =
            Size(goldenSize.width, height) * goldenPixelRatio;
      }
      final app = await pumpCalendar(tester, prepare: prepare);
      await open(tester, app);
      expect(tester.takeException(), isNull);
      expect(clippedTexts(tester), isEmpty);
      await expectLater(
        captureScreen(tester),
        matchesGoldenFile('goldens/${name}_$variant.png'),
      );
    }, variant: ios);

    // `Period-Edit.png`, `Dark-Period-Edit.png`.
    golden(
      'edit',
      (tester, app) => openLastPeriod(tester, app.diary),
      height: scale == 1 ? 887 : 1200,
    );

    // Not in the design.
    golden(
      'finished_cycle',
      (tester, app) async => openPath(
        tester,
        AppRoute.periodOf((await app.diary.readPeriods()).first.id),
      ),
    );
    golden('new', (tester, app) => openPath(tester, AppRoute.periodNew.path));
    golden('overlap', (tester, app) async {
      await openPath(tester, AppRoute.periodNew.path);
      await pickDays(tester, Day(2026, 12, 1), null);
      await tapField(tester, 0);
      await previousMonth(tester);
      await tapDay(tester, Day(2026, 11, 26));
    });
    golden('pick_day', (tester, app) async {
      await openLastPeriod(tester, app.diary);
      await tapField(tester, 1);
    });
    golden('pick_level', (tester, app) async {
      await openLastPeriod(tester, app.diary);
      await tapRow(tester, 1);
    });
    golden('question_merge', (tester, app) async {
      await showDay(tester, Day(2026, 11, 30));
      await tester.longPress(dayCell(Day(2026, 11, 30)));
      await tester.pumpAndSettle();
    });
    golden('question_spotting', prepare: addSpottingChain, (tester, app) async {
      await showDay(tester, Day(2026, 11, 4));
      await tester.longPress(dayCell(Day(2026, 11, 4)));
      await tester.pumpAndSettle();
    });
    golden('question_answer', prepare: addAnsweredToday, (tester, app) async {
      // Joins the last period, so its start and the answer go.
      await addPeriodOn(app.diary, designDay.addDays(-4), const [
        Bleeding.spotting,
      ]);
      await showDay(tester, designDay.addDays(-2));
      await tester.longPress(dayCell(designDay.addDays(-2)));
      await tester.pumpAndSettle();
    });
    golden('question_delete', prepare: addAnsweredToday, (tester, app) async {
      await app.diary.savePeriodDetails(
        (await app.diary.readPeriods()).last.id,
        note: 'note',
        excludedFromPrediction: false,
      );
      await openLastPeriod(tester, app.diary);
      await tester.ensureVisible(find.byType(RegulaButton).last);
      await tester.tap(find.byType(RegulaButton).last);
      await tester.pumpAndSettle();
    });
    golden('all_none', (tester, app) async {
      await openLastPeriod(tester, app.diary);
      for (var i = 0; i < 5; i++) {
        await tapRow(tester, i);
        await tapLevel(
          tester,
          locale.languageCode == 'tr' ? tr.flowNone : 'None',
        );
      }
    }, height: scale == 1 ? 940 : 1300);
    golden('missing', (tester, app) => openPath(tester, '/period/999'));
  }

  for (final brightness in Brightness.values) {
    testWidgets('loading golden: ${brightness.name}', (tester) async {
      useDesignDevice(tester, brightness: brightness);
      final app = await pumpCalendar(tester, prepare: addExample);
      final id = (await app.diary.readPeriods()).last.id;
      final gate = app.diary.gate = Completer<void>();
      await openPath(tester, AppRoute.periodOf(id));
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      await expectLater(
        captureScreen(tester),
        matchesGoldenFile('goldens/loading_${brightness.name}.png'),
      );
      gate.complete();
      await tester.pumpAndSettle();
      expect(find.text(tr.periodDailyFlow), findsOneWidget);
    }, variant: ios);

    testWidgets('read error golden: ${brightness.name}', (tester) async {
      useDesignDevice(tester, brightness: brightness);
      final app = await pumpCalendar(tester, prepare: addExample);
      final id = (await app.diary.readPeriods()).last.id;
      app.diary.readBroken = true;
      await openPath(tester, AppRoute.periodOf(id));
      await expectLater(
        captureScreen(tester),
        matchesGoldenFile('goldens/read_error_${brightness.name}.png'),
      );
      app.diary.readBroken = false;
      await app.press(tr.tryAgain);
      expect(find.text(tr.periodDailyFlow), findsOneWidget);
    }, variant: ios);

    testWidgets('save error golden: ${brightness.name}', (tester) async {
      useDesignDevice(tester, brightness: brightness);
      final app = await pumpCalendar(tester, prepare: addExample);
      await openLastPeriod(tester, app.diary);
      await tapRow(tester, 0);
      await tapLevel(tester, tr.flowHeavy);
      app.diary.writeBroken = true;
      await app.press(tr.save);
      await tester.ensureVisible(find.text(tr.periodDelete));
      await tester.pumpAndSettle();
      await expectLater(
        captureScreen(tester),
        matchesGoldenFile('goldens/save_error_${brightness.name}.png'),
      );
    }, variant: ios);
  }
}
