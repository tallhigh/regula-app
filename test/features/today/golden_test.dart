import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:regula/domain/day.dart';
import 'package:regula/domain/label_catalog.dart';

import '../../support/golden.dart';
import '../../support/overflow.dart';
import 'support.dart';

typedef Prepare = Future<void> Function(TestDiary diary);

final _states = <String, (Day, Prepare)>{
  // `Main.png`, `Dark-Home.png`.
  'main': (designDay, addMain),
  // `First-Use.png`. Nothing is chosen there because nothing is recorded.
  'first_use': (
    designDay,
    (diary) => diary.setUpLabels({TrackingTopic.irregularCycle}),
  ),
  // `Predictions-Off.png`.
  'predictions_off': (
    designDay,
    (diary) async {
      await addMain(diary);
      await diary.writeShowPredictions(false);
    },
  ),
  // Not in the design.
  'few_cycles': (designDay, (diary) => addExample(diary, last: 3)),
  'range_open': (Day(2027, 1, 2), addExample),
  'range_ended_3_days': (Day(2027, 1, 7), addExample),
  'range_ended_20_days': (Day(2027, 1, 24), addExample),
  'period': (
    designDay,
    (diary) async {
      await addExample(diary);
      await addPeriodOn(
        diary,
        designDay.addDays(-1),
        designLevels.take(2).toList(),
      );
    },
  ),
};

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

  for (final MapEntry(key: name, value: (day, prepare)) in _states.entries) {
    for (final (variant, brightness, locale, scale) in [
      ('light', Brightness.light, const Locale('tr', 'TR'), 1.0),
      ('dark', Brightness.dark, const Locale('tr', 'TR'), 1.0),
      ('light_rtl', Brightness.light, const Locale('ar'), 1.0),
      ('light_text_200', Brightness.light, const Locale('tr', 'TR'), 2.0),
    ]) {
      testWidgets('$name golden: $variant', (tester) async {
        useDesignDevice(
          tester,
          brightness: brightness,
          locale: locale,
          scale: scale,
        );
        await pumpToday(tester, day: day, prepare: prepare);
        await expectGolden(tester, '${name}_$variant');
      }, variant: ios);
    }
  }

  for (final brightness in Brightness.values) {
    testWidgets('loading golden: ${brightness.name}', (tester) async {
      useDesignDevice(tester, brightness: brightness);
      final gate = Completer<void>();
      await pumpToday(
        tester,
        prepare: (diary) async => diary.gate = gate,
        settle: false,
      );
      expect(find.text(tr.todayLoading), findsNothing);
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      expect(find.text(tr.todayLoading), findsOneWidget);
      await expectGolden(tester, 'loading_${brightness.name}');
      gate.complete();
      await tester.pumpAndSettle();
      expect(find.text(tr.todayLoading), findsNothing);
      expect(find.text(tr.todayEmptyTitle), findsOneWidget);
    }, variant: ios);

    testWidgets('read error golden: ${brightness.name}', (tester) async {
      useDesignDevice(tester, brightness: brightness);
      await pumpToday(
        tester,
        prepare: (diary) async => diary.readBroken = true,
      );
      await expectGolden(tester, 'read_error_${brightness.name}');
    }, variant: ios);

    testWidgets('save error golden: ${brightness.name}', (tester) async {
      useDesignDevice(tester, brightness: brightness);
      final app = await pumpToday(tester, prepare: addMain);
      app.diary.writeBroken = true;
      await app.press(tr.flowSpotting);
      await expectGolden(tester, 'save_error_${brightness.name}');
    }, variant: ios);
  }
}
