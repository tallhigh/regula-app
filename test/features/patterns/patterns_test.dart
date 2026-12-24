import 'dart:async';

import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:regula/domain/day.dart';
import 'package:regula/domain/entitlement.dart';
import 'package:regula/domain/label_catalog.dart';
import 'package:regula/domain/records.dart';
import 'package:regula/domain/reminder_schedule.dart';
import 'package:regula/features/lock/lock_screen.dart';
import 'package:regula/features/log/log_screen.dart';
import 'package:regula/features/patterns/found_pattern_card.dart';
import 'package:regula/features/patterns/found_patterns.dart';
import 'package:regula/features/patterns/pattern_detail_screen.dart';
import 'package:regula/features/paywall/paywall_screen.dart';
import 'package:regula/features/period/period_edit_screen.dart';
import 'package:regula/l10n/generated/app_localizations.dart';
import 'package:regula/services/session/session.dart';
import 'package:regula/ui/ruler/cycle_ruler.dart';
import 'package:regula/ui/ruler/cycle_ruler_stack.dart';

import '../../support/golden.dart';
import '../../support/overflow.dart';
import 'support.dart';

/// Lets a test replace the diary, as a second unlock does.
class _SwitchingSession extends TodaySession {
  _SwitchingSession(super.diary) : super(locksWithPin: true);

  void open(TestDiary next) => state = SessionOpen(next);
}

List<CycleRulerRow> _rows(WidgetTester tester) =>
    tester.widget<CycleRulerStack>(find.byType(CycleRulerStack)).rows;

/// The days in the lines of the stack, and the scale they share.
(List<int>, Set<int?>) _lines(WidgetTester tester) {
  final rulers = tester.widgetList<CycleRuler>(
    find.descendant(
      of: find.byType(CycleRulerStack),
      matching: find.byType(CycleRuler),
    ),
  );
  return (
    [for (final ruler in rulers) ruler.data.dayCount],
    {for (final ruler in rulers) ruler.scaleDays},
  );
}

void main() {
  setUpAll(loadAppFonts);

  setUp(() {
    final view =
        TestWidgetsFlutterBinding.instance.platformDispatcher.views.single
          ..physicalSize = goldenSize * goldenPixelRatio
          ..devicePixelRatio = goldenPixelRatio;
    addTearDown(view.reset);
  });

  group('number of cycles', () {
    testWidgets('0: no period', (tester) async {
      await pumpPatterns(tester);
      expect(find.text(tr.todayEmptyTitle), findsOneWidget);
      expect(find.byType(CycleRulerStack), findsNothing);
      expect(find.byType(CycleRuler), findsNWidgets(3));
      expect(find.text('0/2'), findsOneWidget);
      expect(find.text('0/14 gün'), findsOneWidget);
    });

    testWidgets('0: the first one goes on', (tester) async {
      await pumpPatterns(tester, prepare: addFirstCycle);
      expect(find.text(tr.patternsFirstCycle), findsOneWidget);
      expect(find.text('0/2'), findsOneWidget);
      expect(find.text('5/14 gün'), findsOneWidget);
    });

    testWidgets('1', (tester) async {
      await pumpPatterns(tester, prepare: (diary) => addCycles(diary, [38]));
      expect(find.text(tr.patternsSecondCycle), findsOneWidget);
      expect(find.text('1/2'), findsOneWidget);
      expect(_rows(tester).single.trailing, '38');
      expect(find.text(tr.patternsAddPeriods), findsOneWidget);
    });

    testWidgets('2', (tester) async {
      await pumpPatterns(
        tester,
        prepare: (diary) => addCycles(diary, [38, 31]),
      );
      expect(find.text(tr.patternsRange(31, 38)), findsOneWidget);
      expect(find.text(tr.patternsLegend(2)), findsOneWidget);
      expect([for (final row in _rows(tester)) row.trailing], ['31', '38']);
      // The records are still too few.
      expect(find.text('0/14 gün'), findsOneWidget);
      expect(find.text(tr.patternsLogToday), findsOneWidget);
    });

    testWidgets('2 of the same length', (tester) async {
      await pumpPatterns(
        tester,
        prepare: (diary) => addCycles(diary, [31, 31]),
      );
      expect(find.text(tr.patternsSameLength(2, 31)), findsOneWidget);
    });

    testWidgets('6', (tester) async {
      await pumpPatterns(tester, prepare: addPatternsDesign);
      expect(find.text(tr.patternsRange(29, 47)), findsOneWidget);
      expect(
        [for (final row in _rows(tester)) (row.leading, row.trailing)],
        [
          ('17 Eki', '38'),
          ('11 Eyl', '36'),
          ('26 Tem', '47'),
          ('27 Haz', '29'),
          ('17 May', '41'),
          ('13 Nis', '34'),
        ],
      );
      // Enough records: nothing asks for more.
      expect(find.text(tr.patternsSymptomRecord), findsNothing);
      expect(find.text(tr.patternsLogToday), findsNothing);
    });

    testWidgets('40: only the last six count', (tester) async {
      await pumpPatterns(
        tester,
        prepare: (diary) => addCycles(diary, [
          120,
          20,
          for (var i = 0; i < 32; i++) 25 + i % 20,
          ...[30, 35, 33, 41, 38, 32],
        ]),
      );
      expect(find.text(tr.patternsRange(30, 41)), findsOneWidget);
      expect(find.text(tr.patternsLegend(6)), findsOneWidget);
      expect(
        [for (final row in _rows(tester)) row.trailing],
        ['32', '38', '41', '33', '35', '30'],
      );
    });
  });

  group('long cycles', () {
    testWidgets('one of 90 days leaves the others as they were', (
      tester,
    ) async {
      await pumpPatterns(
        tester,
        prepare: (diary) => addCycles(diary, [34, 41, 29, 90, 36, 38]),
      );
      final (days, scale) = _lines(tester);
      expect(days, [38, 36, 49, 41, 29, 41, 34]);
      // 47 days in the design, 90 without the second line.
      expect(scale, {49});
      expect(find.text(tr.rulerContinues), findsOneWidget);
      expect(find.text('90'), findsOneWidget);
    });

    testWidgets('one of more than 182 days has no drawing', (tester) async {
      final semantics = tester.ensureSemantics();
      await pumpPatterns(
        tester,
        prepare: (diary) => addCycles(diary, [34, 41, 200, 36]),
      );
      expect(find.text(tr.patternsRange(34, 200)), findsOneWidget);
      expect(find.text(tr.rulerNotDrawn), findsOneWidget);
      expect(find.text(tr.rulerContinues), findsNothing);
      expect(
        find.bySemanticsLabel(
          tr.rulerNotDrawnFrom('18 Nisan', tr.dayCount(200)),
        ),
        findsOneWidget,
      );
      semantics.dispose();
    });

    testWidgets('a running cycle of more than 182 days', (tester) async {
      await pumpPatterns(
        tester,
        prepare: (diary) => addCycles(diary, const [], last: Day(2026, 5, 1)),
      );
      expect(find.text(tr.patternsFirstCycle), findsOneWidget);
      expect(find.byType(CycleRuler), findsNWidgets(2));
    });
  });

  group('days of the month', () {
    testWidgets('are counted for each symptom', (tester) async {
      final semantics = tester.ensureSemantics();
      await pumpPatterns(
        tester,
        prepare: (diary) async {
          await addPatternsDesign(diary);
          // A trigger is no symptom, and the day after today does not count.
          await addSymptom(
            diary,
            Day(2026, 12, 2),
            BuiltInLabel.alcohol,
            severity: null,
          );
          await addSymptom(diary, Day(2026, 12, 23), BuiltInLabel.headache);
        },
      );
      expect(find.text(tr.patternsRecordedDays(22)), findsOneWidget);
      for (final text in ['Kramp\n7 gün', 'Yorgunluk\n9 gün']) {
        expect(find.bySemanticsLabel(text), findsOneWidget);
      }
      expect(find.bySemanticsLabel('Baş ağrısı\n3 gün'), findsOneWidget);
      expect(find.text(tr.labelAlcohol), findsNothing);
      semantics.dispose();
    });

    testWidgets('no record is not zero', (tester) async {
      await pumpPatterns(
        tester,
        prepare: (diary) => addCycles(diary, [38, 31], last: Day(2026, 11, 24)),
      );
      expect(find.text(tr.patternsMonthNoRecord), findsOneWidget);
      expect(find.text(tr.dayCount(0)), findsNothing);
      expect(find.text(tr.patternsRecordedDays(0)), findsNothing);
    });

    testWidgets('a month without a symptom', (tester) async {
      await pumpPatterns(
        tester,
        prepare: (diary) => addCycles(diary, [38, 31]),
      );
      expect(find.text(tr.patternsMonthNoSymptom), findsOneWidget);
      expect(find.text(tr.patternsRecordedDays(5)), findsOneWidget);
    });
  });

  group('summary of the month before', () {
    final title = tr.patternsSummaryTitle('Kasım 2026');

    for (final (day, isShown) in [(1, true), (7, true), (8, false)]) {
      testWidgets('on day $day: $isShown', (tester) async {
        await pumpPatterns(
          tester,
          day: Day(2026, 12, day),
          prepare: addExample,
        );
        expect(find.text(title), isShown ? findsOneWidget : findsNothing);
      });
    }

    testWidgets('over the turn of the year', (tester) async {
      await pumpPatterns(tester, day: Day(2027, 1, 2), prepare: addFirstCycle);
      expect(find.text(tr.patternsSummaryTitle('Aralık 2026')), findsOneWidget);
      // Symptoms on five days, nothing about bleeding.
      expect(find.text(tr.flowNotRecorded), findsOneWidget);
      expect(find.text(tr.dayCount(5)), findsNWidgets(2));
    });

    testWidgets('no bleeding is not the same as no record', (tester) async {
      await pumpPatterns(
        tester,
        day: Day(2026, 12, 2),
        prepare: (diary) => diary.saveDayLog(
          DayLog(day: Day(2026, 11, 5), bleeding: Bleeding.none),
        ),
      );
      expect(find.text(title), findsOneWidget);
      expect(find.text(tr.flowNone), findsOneWidget);
    });

    testWidgets('not for a month without a record', (tester) async {
      await pumpPatterns(
        tester,
        day: Day(2026, 12, 2),
        prepare: (diary) => addCycles(diary, [30], last: Day(2026, 10, 1)),
      );
      expect(find.text(title), findsNothing);
    });
  });

  group('found pattern', () {
    testWidgets('nothing is shown or hinted at by default', (tester) async {
      await pumpPatterns(tester, prepare: addPatternsDesign);
      expect(find.byType(FoundPatternCard), findsNothing);
      expect(find.text(tr.patternsPro), findsNothing);
      expect(find.textContaining('eğilim'), findsNothing);
    });

    testWidgets('without Pro it is named, the details are not free', (
      tester,
    ) async {
      final app = await pumpPatterns(
        tester,
        prepare: addPatternsDesign,
        find: finds([sleepAndPain]),
      );
      expect(find.text(tr.patternsFound('uyku', 'ağrı')), findsOneWidget);
      expect(find.text(tr.patternsFoundPaid(44)), findsOneWidget);
      expect(find.text(tr.patternsPro), findsOneWidget);
      await app.press(tr.patternsFound('uyku', 'ağrı'));
      expect(find.byType(PaywallScreen), findsOneWidget);
      expect(find.text(tr.paywallTitle), findsOneWidget);
    });

    testWidgets('with Pro it opens the details', (tester) async {
      final app = await pumpPatterns(
        tester,
        prepare: addPatternsDesign,
        find: finds([sleepAndPain, sleepAndPain]),
        entitlement: Entitlement.pro,
      );
      expect(find.text(tr.patternsPro), findsNothing);
      expect(find.text(tr.patternsFoundMore(1)), findsOneWidget);
      await app.press(tr.patternsFoundOpen(44));
      expect(find.byType(PatternDetailScreen), findsOneWidget);
    });

    testWidgets('names a symptom and a medication', (tester) async {
      await pumpPatterns(
        tester,
        prepare: addPatternsDesign,
        find: (diary, today) async => [
          FoundPattern(
            number: 1,
            first: const PatternMedicationSubject('X'),
            second: PatternLabelSubject((await diary.readLabels()).first),
            days: 20,
          ),
        ],
      );
      expect(find.text(tr.patternsFound('X', 'Kramp')), findsOneWidget);
    });

    testWidgets('the free part does not wait for the search', (tester) async {
      final search = Completer<List<FoundPattern>>();
      await pumpPatterns(
        tester,
        prepare: addPatternsDesign,
        find: (diary, today) => search.future,
      );
      expect(find.text(tr.patternsRange(29, 47)), findsOneWidget);
      search.completeError(failure);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text(tr.patternsRange(29, 47)), findsOneWidget);
      expect(find.byType(FoundPatternCard), findsNothing);
    });

    testWidgets('a result never reaches the diary opened after a lock', (
      tester,
    ) async {
      final search = Completer<List<FoundPattern>>();
      final next = TestDiary();
      final searched = <Object>[];
      late _SwitchingSession session;
      await pumpToday(
        tester,
        prepare: addPatternsDesign,
        makeSession: (diary) => session = _SwitchingSession(diary),
        overrides: [
          findPatternsProvider.overrideWithValue((diary, today) {
            searched.add(diary);
            return identical(diary, next) ? Future.value([]) : search.future;
          }),
        ],
      );
      await openTab(tester, 2);
      session.lock();
      await tester.pumpAndSettle();
      expect(find.byType(LockScreen), findsOneWidget);
      session.open(next);
      await tester.pumpAndSettle();
      await openTab(tester, 2);
      expect(searched, hasLength(2));
      search.complete([sleepAndPain]);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byType(FoundPatternCard), findsNothing);
      expect(find.text(tr.todayEmptyTitle), findsOneWidget);
    });
  });

  testWidgets('the buttons open the log and a new period', (tester) async {
    final app = await pumpPatterns(tester, prepare: addFirstCycle);
    await app.press(tr.patternsLogToday);
    expect(tester.widget<LogScreen>(find.byType(LogScreen)).day, designDay);
    Navigator.of(tester.element(find.byType(LogScreen))).pop();
    await tester.pumpAndSettle();
    await app.press(tr.patternsAddPeriods);
    expect(find.byType(PeriodEditScreen), findsOneWidget);
  });

  testWidgets('reads again when it comes back and on a new day', (
    tester,
  ) async {
    final app = await pumpPatterns(tester, prepare: addFirstCycle);
    await openTab(tester, 0);
    await addSymptom(app.diary, Day(2026, 12, 9), BuiltInLabel.cramps);
    await openTab(tester, 2);
    expect(find.text('6/14 gün'), findsOneWidget);
    app.now = LocalMoment(Day(2027, 1, 1), const ClockTime(0, 0));
    await tester.pump(const Duration(minutes: 1));
    await tester.pumpAndSettle();
    expect(find.text(tr.patternsSummaryTitle('Aralık 2026')), findsOneWidget);
  });

  testWidgets('a screen reader gets each cycle once, with its symptoms', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await pumpPatterns(
      tester,
      prepare: (diary) => addCycles(diary, [34, 90, 38]),
    );
    expect(
      find.bySemanticsLabel(
        'Döngü başlangıcı 4 Ağustos, uzunluğu 90 gün, 5 gün kanama. '
        'Belirti kaydı yok.',
      ),
      findsOneWidget,
    );
    expect(find.bySemanticsLabel('90'), findsNothing);
    expect(
      find.bySemanticsLabel(
        tr.patternsProgressSpoken(tr.patternsSymptomRecord, 0, 14),
      ),
      findsOneWidget,
    );
    final title = tester.getSemantics(find.text(tr.patternsRange(34, 90)));
    expect(title.getSemanticsData().flagsCollection.isHeader, isTrue);
    semantics.dispose();
  });

  testWidgets('the found pattern is one button', (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpPatterns(
      tester,
      prepare: addPatternsDesign,
      find: finds([sleepAndPain]),
    );
    final data = tester
        .getSemantics(find.byType(FoundPatternCard))
        .getSemanticsData();
    expect(data.label, contains(tr.patternsFound('uyku', 'ağrı')));
    expect(data.label, contains(tr.patternsFoundPaid(44)));
    expect(data.flagsCollection.isButton, isTrue);
    expect(data.hasAction(SemanticsAction.tap), isTrue);
    semantics.dispose();
  });

  for (final (name, prepare) in [
    ('main', addPatternsDesign),
    ('empty', addFirstCycle),
  ]) {
    testWidgets('$name: no text is cut at any size', (tester) async {
      for (final size in const [Size(390, 844), Size(320, 568)]) {
        for (final scale in [1.0, 2.0, 3.1]) {
          tester.view.physicalSize = size * goldenPixelRatio;
          tester.platformDispatcher.textScaleFactorTestValue = scale;
          addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
          await pumpPatterns(
            tester,
            day: Day(2026, 12, 22),
            prepare: prepare,
            find: finds([sleepAndPain]),
          );
          expect(clippedTexts(tester), isEmpty, reason: '$size $scale');
          await tester.pumpWidget(const SizedBox());
        }
      }
    });
  }

  test('every sentence is in both languages', () {
    final en = lookupAppLocalizations(const Locale('en'));
    expect(en.patternsRange(29, 47), isNot(tr.patternsRange(29, 47)));
    expect(en.patternsFound('a', 'b'), isNot(tr.patternsFound('a', 'b')));
  });
}
