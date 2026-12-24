import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:regula/domain/day.dart';
import 'package:regula/domain/label_catalog.dart';
import 'package:regula/domain/records.dart';

import '../../support/golden.dart';
import '../../support/overflow.dart';
import 'support.dart';

typedef Prepare = Future<void> Function(TestDiary diary);

final _states = <String, (Day, Prepare)>{
  // `Calendar.png`, `Dark-Calendar.png`.
  'main': (designDay, addCalendarDesign),
  // Not in the design.
  'empty': (
    designDay,
    (diary) => diary.setUpLabels({TrackingTopic.irregularCycle}),
  ),
  'predictions_off': (
    designDay,
    (diary) async {
      await addCalendarDesign(diary);
      await diary.writeShowPredictions(false);
    },
  ),
  // Bleeding in between on two days of the range, one of them today.
  'range_with_bleeding': (
    Day(2026, 12, 31),
    (diary) async {
      await addCalendarDesign(diary);
      for (final day in [Day(2026, 12, 29), Day(2026, 12, 31)]) {
        await diary.saveDayLog(
          DayLog(day: day, bleeding: Bleeding.light, notPeriod: true),
        );
      }
    },
  ),
  // Bleeding, a symptom and today on one day, a symptom in the range.
  'all_marks': (
    Day(2027, 1, 1),
    (diary) async {
      await addCalendarDesign(diary);
      final label = (await diary.readLabels()).first;
      for (final day in [Day(2026, 12, 30), Day(2027, 1, 1)]) {
        await diary.saveDayLabel(
          DayLabel(day: day, labelId: label.id, severity: 2),
        );
      }
      await diary.saveDayLog(
        DayLog(day: Day(2027, 1, 1), bleeding: Bleeding.light, notPeriod: true),
      );
    },
  ),
};

void useSmallPhone(WidgetTester tester, {double scale = 2}) {
  useGoldenDevice(tester, locale: const Locale('tr', 'TR'));
  tester.view.physicalSize = const Size(320, 568) * goldenPixelRatio;
  tester.platformDispatcher.textScaleFactorTestValue = scale;
}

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

  const variants = [
    ('light', Brightness.light, Locale('tr', 'TR'), 1.0),
    ('dark', Brightness.dark, Locale('tr', 'TR'), 1.0),
    ('light_rtl', Brightness.light, Locale('ar'), 1.0),
    ('light_text_200', Brightness.light, Locale('tr', 'TR'), 2.0),
  ];

  for (final (variant, brightness, locale, scale) in variants) {
    void useDevice(WidgetTester tester) => useDesignDevice(
      tester,
      brightness: brightness,
      locale: locale,
      scale: scale,
    );

    for (final MapEntry(key: name, value: (day, prepare)) in _states.entries) {
      testWidgets('$name golden: $variant', (tester) async {
        useDevice(tester);
        await pumpCalendar(tester, day: day, prepare: prepare);
        await expectGolden(tester, '${name}_$variant');
      }, variant: ios);
    }

    testWidgets('menu golden: $variant', (tester) async {
      useDevice(tester);
      await pumpCalendar(tester, prepare: addCalendarDesign);
      await openMenu(tester);
      await expectGolden(tester, 'menu_$variant');
    }, variant: ios);

    testWidgets('message golden: $variant', (tester) async {
      useDevice(tester);
      await pumpCalendar(tester, prepare: addCalendarDesign);
      await showDay(tester, Day(2026, 12, 10));
      await tester.longPress(dayCell(Day(2026, 12, 10)));
      await tester.pumpAndSettle();
      await expectGolden(tester, 'message_$variant');
    }, variant: ios);
  }

  for (final hasReader in [false, true]) {
    final name = hasReader ? 'message_small_reader' : 'message_small';
    testWidgets('$name golden: text 200', (tester) async {
      useSmallPhone(tester);
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          FakeAccessibilityFeatures(accessibleNavigation: hasReader);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      await pumpCalendar(tester, prepare: addCalendarDesign);
      await showDay(tester, Day(2026, 12, 10));
      await tester.longPress(dayCell(Day(2026, 12, 10)));
      await tester.pumpAndSettle();
      await expectGolden(tester, '${name}_text_200');
    }, variant: ios);
  }

  for (final brightness in Brightness.values) {
    testWidgets('loading golden: ${brightness.name}', (tester) async {
      useDesignDevice(tester, brightness: brightness);
      final app = await pumpToday(tester);
      final gate = app.diary.gate = Completer<void>();
      await openTab(tester, 1);
      expect(find.text(tr.todayLoading), findsNothing);
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      await expectGolden(tester, 'loading_${brightness.name}');
      gate.complete();
      await tester.pumpAndSettle();
      expect(find.text(tr.todayLoading), findsNothing);
      expect(find.text('Aralık 2026'), findsOneWidget);
    }, variant: ios);

    testWidgets('read error golden: ${brightness.name}', (tester) async {
      useDesignDevice(tester, brightness: brightness);
      final app = await pumpToday(tester);
      app.diary.readBroken = true;
      await openTab(tester, 1);
      await expectGolden(tester, 'read_error_${brightness.name}');
      app.diary.readBroken = false;
      await app.press(tr.tryAgain);
      expect(find.text('Aralık 2026'), findsOneWidget);
    }, variant: ios);
  }
}
