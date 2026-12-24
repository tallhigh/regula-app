import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:regula/domain/day.dart';
import 'package:regula/domain/entitlement.dart';
import 'package:regula/domain/label_catalog.dart';
import 'package:regula/features/patterns/found_patterns.dart';

import '../../support/golden.dart';
import '../../support/overflow.dart';
import 'support.dart';

typedef _State = ({
  Day? day,
  Future<void> Function(TestDiary diary) prepare,
  List<FoundPattern> found,
  Entitlement entitlement,
});

_State _state(
  Future<void> Function(TestDiary diary) prepare, {
  Day? day,
  List<FoundPattern> found = const [],
  Entitlement entitlement = Entitlement.free,
}) => (day: day, prepare: prepare, found: found, entitlement: entitlement);

final _states = <String, _State>{
  // `Patterns.png`, `Dark-Patterns.png`.
  'main': _state(addPatternsDesign, found: [sleepAndPain]),
  // `Patterns-Empty.png`, `Dark-Patterns-Empty.png`.
  'empty': _state(addFirstCycle),
  // Not in the design.
  'no_records': _state(
    (diary) => diary.setUpLabels({TrackingTopic.irregularCycle}),
  ),
  'one_cycle': _state((diary) => addCycles(diary, [38])),
  'two_cycles': _state((diary) => addCycles(diary, [38, 31])),
  'one_long_cycle': _state((diary) async {
    await addCycles(diary, [34, 41, 29, 90, 36, 38]);
    // One in each line of the long cycle, which starts on 28 June.
    await addSymptom(diary, Day(2026, 7, 18), BuiltInLabel.cramps);
    await addSymptom(diary, Day(2026, 9, 10), BuiltInLabel.cramps, severity: 3);
  }),
  'summary': _state((diary) async {
    await addPatternsDesign(diary);
    for (final (label, days) in [
      (BuiltInLabel.fatigue, 6),
      (BuiltInLabel.cramps, 4),
      (BuiltInLabel.headache, 4),
      (BuiltInLabel.bloating, 2),
    ]) {
      for (var day = 20; day < 20 + days; day++) {
        await addSymptom(diary, Day(2026, 11, day), label);
      }
    }
  }, day: Day(2026, 12, 3)),
  'found_pro': _state(
    addPatternsDesign,
    found: [sleepAndPain, sleepAndPain, sleepAndPain],
    entitlement: Entitlement.pro,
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

  Future<void> pump(WidgetTester tester, _State state) => pumpPatterns(
    tester,
    day: state.day,
    prepare: state.prepare,
    find: finds(state.found),
    entitlement: state.entitlement,
  );

  Future<void> scrollToEnd(WidgetTester tester) async {
    await tester.drag(
      find.byType(SingleChildScrollView).first,
      const Offset(0, -5000),
    );
    await tester.pumpAndSettle();
  }

  for (final (variant, brightness, locale, scale) in [
    ('light', Brightness.light, const Locale('tr', 'TR'), 1.0),
    ('dark', Brightness.dark, const Locale('tr', 'TR'), 1.0),
    ('light_rtl', Brightness.light, const Locale('ar'), 1.0),
    ('light_text_200', Brightness.light, const Locale('tr', 'TR'), 2.0),
  ]) {
    for (final MapEntry(key: name, value: state) in _states.entries) {
      testWidgets('$name golden: $variant', (tester) async {
        useDesignDevice(
          tester,
          brightness: brightness,
          locale: locale,
          scale: scale,
        );
        await pump(tester, state);
        await expectGolden(tester, '${name}_$variant');
        if (scale == 1) return;
        await scrollToEnd(tester);
        await expectGolden(tester, '${name}_${variant}_end');
      }, variant: ios);
    }
  }

  for (final (name, scale) in [
    ('main', 1.0),
    ('main', 2.0),
    ('empty', 1.0),
    ('empty', 2.0),
    ('one_long_cycle', 2.0),
  ]) {
    final file = '${name}_small${scale == 1 ? '' : '_text_200'}';
    testWidgets('$file golden', (tester) async {
      useDesignDevice(tester, scale: scale);
      tester.view
        ..physicalSize = const Size(320, 568) * goldenPixelRatio
        ..padding = FakeViewPadding.zero;
      await pump(tester, _states[name]!);
      await expectGolden(tester, file);
      await scrollToEnd(tester);
      await expectGolden(tester, '${file}_end');
    }, variant: ios);
  }

  for (final brightness in Brightness.values) {
    testWidgets('loading golden: ${brightness.name}', (tester) async {
      useDesignDevice(tester, brightness: brightness);
      final app = await pumpToday(tester);
      final gate = app.diary.gate = Completer<void>();
      await openTab(tester, 2);
      expect(find.text(tr.todayLoading), findsNothing);
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      await expectGolden(tester, 'loading_${brightness.name}');
      gate.complete();
      await tester.pumpAndSettle();
      expect(find.text(tr.todayLoading), findsNothing);
      expect(find.text(tr.patternsLogToday), findsOneWidget);
    }, variant: ios);

    testWidgets('read error golden: ${brightness.name}', (tester) async {
      useDesignDevice(tester, brightness: brightness);
      final app = await pumpToday(tester);
      app.diary.readBroken = true;
      await openTab(tester, 2);
      await expectGolden(tester, 'read_error_${brightness.name}');
      app.diary.readBroken = false;
      await app.press(tr.tryAgain);
      expect(find.text(tr.patternsLogToday), findsOneWidget);
    }, variant: ios);
  }
}
