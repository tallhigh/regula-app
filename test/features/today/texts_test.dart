import 'dart:math';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:regula/core/app_locales.dart';
import 'package:regula/core/regional_format.dart';
import 'package:regula/data/regula_database.dart';
import 'package:regula/domain/cycle.dart';
import 'package:regula/domain/day.dart';
import 'package:regula/domain/prediction.dart';
import 'package:regula/domain/records.dart';
import 'package:regula/features/today/today_data.dart';
import 'package:regula/features/today/today_texts.dart';
import 'package:regula/features/today/today_view.dart';
import 'package:regula/l10n/generated/app_localizations.dart';
import 'package:regula/ui/theme/regula_theme.dart';

import '../../support/golden.dart';
import '../../support/overflow.dart';
import 'support.dart';

RegionalFormat _format(String tag, [String? region]) =>
    RegionalFormat(language: AppLocales.fromTag(tag)!, region: region);

final _turkish = _format('tr', 'TR');

/// Answers without SQL, so that many diaries can be shown.
class _ListDiary extends RegulaDatabase {
  _ListDiary(this.list, {this.answers = const {}})
    : super.withExecutor(NativeDatabase.memory());

  final List<Period> list;
  final Map<Cycle, LongCycleAnswer> answers;

  @override
  Future<List<Period>> readPeriods() async => list;

  @override
  Future<bool> readShowPredictions() async => true;

  @override
  Future<Map<Cycle, LongCycleAnswer>> readLongCycleAnswers() async => answers;

  @override
  Future<List<Label>> readQuickLabels(Day today) async => const [];

  @override
  Future<MonthRecords> readMonth(int year, int month) async =>
      const MonthRecords(
        periods: [],
        dayLogs: [],
        markedDays: {},
        dayLabels: [],
        medicationLogs: [],
      );
}

/// Periods of 5 days with these cycle lengths, the last one from [lastStart].
List<Period> _periods(
  List<int> lengths,
  Day lastStart, {
  Set<int> excluded = const {},
}) {
  final starts = [lastStart];
  for (final length in lengths.reversed) {
    starts.insert(0, starts.first.addDays(-length));
  }
  return [
    for (final (i, start) in starts.indexed)
      Period(
        id: i,
        start: start,
        end: start.addDays(4),
        excludedFromPrediction: excluded.contains(i),
        note: null,
      ),
  ];
}

Future<RangeTexts> _textsOf(
  List<int> lengths, {
  Set<int> excluded = const {},
}) async {
  final data = await readToday(
    _ListDiary(_periods(lengths, Day(2026, 11, 24), excluded: excluded)),
    designDay,
  );
  return rangeTexts(tr, _turkish, data, data.prediction!);
}

final _months = [
  for (var month = 1; month <= 12; month++)
    _turkish.dayMonthLong(month, 1).substring(2),
];
final _date = RegExp('(\\d{1,2}) (${_months.join('|')})');

/// Words that go with a single number of days until something.
final _countdown = RegExp(r'gün sonra|gün kaldı|günü başla|bekleniyor');

TodayView _view(TodayData data, {bool saveFailed = false}) => TodayView(
  day: data.day,
  format: _turkish,
  data: data,
  readFailed: false,
  isSlow: false,
  saveFailed: saveFailed,
  onReadAgain: () {},
  onLock: () {},
  onAddPeriod: () {},
  onShowPredictions: () {},
  onBleeding: (_) {},
  onLabel: (_, {required on, severity}) {},
  onWholeDay: () {},
);

/// After the range nothing is expected any more. Only the title that says so
/// has the word.
void _expectNothingExpected(List<String> texts) {
  for (final text in texts) {
    if (RegExp(r'^Beklenen aralık (\d gün önce )?bitti$').hasMatch(text)) {
      continue;
    }
    expect(text.toLowerCase(), isNot(contains('beklenen')));
  }
}

/// Everything on the screen, also what only the screen reader says.
List<String> _allTexts(WidgetTester tester) => [
  for (final text in tester.widgetList<Text>(find.byType(Text))) text.data!,
  for (final semantics in tester.widgetList<Semantics>(find.byType(Semantics)))
    ?semantics.properties.label,
  // The ruler writes its sentence itself.
  for (final node in tester.semantics.simulatedAccessibilityTraversal())
    node.label,
];

/// The rule: a text names no day after [today], or exactly the two ends of a
/// range. Today is only in the heading.
void _expectNoSingleDay(List<String> texts, Day today) {
  final coming = {
    for (var i = 1; i <= 300; i++) dayText(_turkish, today.addDays(i)),
  };
  for (final text in texts) {
    expect(text, isNot(matches(_countdown)));
    if (text.startsWith('Son regl ')) continue;
    final named = [
      for (final match in _date.allMatches(text))
        if (coming.contains(match[0])) match[0]!,
    ];
    if (named.isEmpty) continue;
    expect(_date.allMatches(text), hasLength(2), reason: text);
    expect(named.toSet().length, named.length, reason: text);
    expect(text, contains(' ile '), reason: text);
  }
}

void main() {
  setUpAll(loadAppFonts);

  test('days are written as in the design, in other languages too', () {
    String days(RegionalFormat format, Day start, Day end) =>
        daysText(tr, format, DayRange(start, end));
    final (a, b) = (Day(2026, 11, 24), Day(2026, 11, 28));
    expect(days(_turkish, a, b), '24-28 Kasım');
    expect(days(_format('en', 'US'), a, b), 'November 24-28');
    expect(days(_format('ja'), a, b), '11月24-28日');
    expect(days(_format('ar'), a, b), '٢٤-٢٨ نوفمبر');
    // Equal digits belong to the number, not to the text around it.
    expect(days(_turkish, Day(2026, 3, 2), Day(2026, 3, 22)), '2-22 Mart');
    expect(
      days(_format('ja'), Day(2026, 11, 11), Day(2026, 11, 12)),
      '11月11-12日',
    );
    expect(days(_turkish, a, a), '24 Kasım');
    expect(
      days(_turkish, Day(2026, 12, 30), Day(2027, 1, 3)),
      '30 Aralık - 3 Ocak',
    );
    expect(
      days(_turkish, Day(2026, 11, 24), Day(2027, 11, 28)),
      '24 Kasım - 28 Kasım',
    );
  });

  test('every language can write a day and a span', () {
    for (final locale in AppLocales.supported) {
      final format = RegionalFormat(language: locale);
      final l10n = lookupAppLocalizations(locale);
      for (var month = 1; month <= 12; month++) {
        final text = daysText(
          l10n,
          format,
          DayRange(Day(2026, month, 2), Day(2026, month, 22)),
        );
        expect(text, isNotEmpty, reason: '$locale');
      }
    }
  });

  test('the reason names what really counts', () async {
    expect((await _textsOf([34, 41, 29, 47, 36, 38])).details, [
      'Son 6 döngün 29 ile 47 gün sürdü, bu yüzden tek tarih yerine aralık '
          'veriyoruz.',
    ]);
    // The last cycle is left out, so these are not the last 5.
    expect(
      (await _textsOf([34, 41, 29, 47, 36, 38], excluded: {5})).details.single,
      startsWith('Hesaba katılan 5 döngün 29 ile 47 gün sürdü'),
    );
    // More than 90 days without an answer.
    expect(
      (await _textsOf([34, 41, 29, 100])).details.single,
      startsWith('Hesaba katılan 3 döngün 29 ile 41 gün'),
    );
    // Leaving out the oldest one changes nothing about "last".
    expect(
      (await _textsOf([34, 41, 29, 47], excluded: {0})).details.single,
      startsWith('Son 3 döngün 29 ile 47 gün'),
    );
    expect(
      (await _textsOf([30, 30, 30])).details.single,
      startsWith('Hesaba katılan 3 döngünün her biri 30 gün sürdü.'),
    );
  });

  test('too few cycles: how many count', () async {
    for (final (lengths, line) in [
      (<int>[], 'Hesaba katılan döngün henüz yok.'),
      ([34], 'Şimdilik hesaba katılan 1 döngün var.'),
      ([34, 100], 'Şimdilik hesaba katılan 1 döngün var.'),
    ]) {
      final texts = await _textsOf(lengths);
      expect(texts.title, 'Tahmin aralığı için 3 tamamlanmış döngü gerekir');
      expect(texts.details, [line]);
    }
  });

  test('after the range: counted for 7 days, then without a number', () async {
    final diary = _ListDiary(
      _periods([34, 41, 29, 47, 36, 38], Day(2026, 11, 24)),
    );
    for (final (days, title) in [
      (0, 'Beklenen aralık sürüyor'),
      (1, 'Beklenen aralık 1 gün önce bitti'),
      (7, 'Beklenen aralık 7 gün önce bitti'),
      (8, 'Beklenen aralık bitti'),
      (300, 'Beklenen aralık bitti'),
    ]) {
      final data = await readToday(diary, Day(2027, 1, 4).addDays(days));
      final texts = rangeTexts(tr, _turkish, data, data.prediction!);
      expect(texts.title, title);
      if (days > 7) {
        expect([texts.title, ...texts.details].join(), isNot(matches(r'\d')));
      }
    }
  });

  test('the rule finds a single day', () {
    for (final bad in ['25 Aralık günü', '6 gün sonra']) {
      expect(
        () => _expectNoSingleDay([bad], designDay),
        throwsA(isA<TestFailure>()),
        reason: bad,
      );
    }
    _expectNoSingleDay(['28 Aralık ile 4 Ocak arasında'], designDay);
  });

  testWidgets('long texts fit, also on a small phone', (tester) async {
    const example = [34, 41, 29, 47, 36, 38];
    for (final (lengths, start) in [
      (example, Day(2026, 11, 24)),
      (example, Day(2026, 12, 20)),
      (example, Day(2026, 11, 10)),
      // Day 1,000 and more.
      (example, Day(2023, 1, 1)),
      (const <int>[], Day(2026, 11, 24)),
      // Not started: nothing is recorded yet.
      (const <int>[], Day(2027, 11, 24)),
    ]) {
      final data = await readToday(
        _ListDiary(_periods(lengths, start)),
        designDay,
      );
      for (final locale in const [Locale('en'), Locale('ar')]) {
        for (final scale in [1.0, 2.0]) {
          await expectNoOverflow(
            tester,
            _view(data, saveFailed: true),
            locale: locale,
            size: const Size(320, 568),
            textScale: scale,
          );
        }
      }
    }
  }, variant: TargetPlatformVariant.mobile());

  testWidgets('no single expected day in 500 random diaries', (tester) async {
    final handle = tester.ensureSemantics();
    tester.view.physicalSize = const Size(390, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final random = Random(16);
    final seen = <String>{};
    for (var i = 0; i < 500; i++) {
      final regular = random.nextBool();
      final lengths = [
        for (var n = random.nextInt(15); n > 0; n--)
          regular ? 27 + random.nextInt(4) : 15 + random.nextInt(110),
      ];
      final excluded = {
        for (var n = 0; n <= lengths.length; n++)
          if (random.nextInt(8) == 0) n,
      };
      final day = designDay.addDays(random.nextInt(366));
      final list = _periods(
        lengths,
        day.addDays(-random.nextInt(random.nextBool() ? 40 : 200)),
        excluded: excluded,
      );
      final diary = _ListDiary(
        list,
        answers: {
          for (final cycle in completedCycles(list))
            if (cycle.length > longCycleDays && random.nextBool())
              cycle: LongCycleAnswer.include,
        },
      );
      final data = await readToday(diary, day);
      seen.add(switch (data.prediction) {
        ExpectedRange(:final status) => '${status.runtimeType}',
        final other => '${other.runtimeType}',
      });
      await tester.pumpWidget(
        MaterialApp(
          theme: RegulaTheme.light,
          locale: const Locale('tr'),
          supportedLocales: AppLocales.supported,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          home: _view(data),
        ),
      );
      if (i == 0) await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final texts = _allTexts(tester);
      expect(texts, contains(tr.todayBleedingQuestion));
      _expectNoSingleDay(texts, day);
      if (data.prediction case ExpectedRange(status: RangeEnded())) {
        _expectNothingExpected(texts);
      }
      // The ruler too has two different ends.
      if (data.ruler?.expectedRange case final range?) {
        expect(range.endDay - range.startDay, greaterThanOrEqualTo(2));
      }
    }
    expect(seen, {'NotEnoughCycles', 'RangeAhead', 'RangeOpen', 'RangeEnded'});
    handle.dispose();
  });
}
