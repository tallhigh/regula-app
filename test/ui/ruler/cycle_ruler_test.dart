import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:regula/core/app_locales.dart';
import 'package:regula/core/regional_format.dart';
import 'package:regula/domain/ruler/ruler_data.dart';
import 'package:regula/l10n/generated/app_localizations.dart';
import 'package:regula/ui/ruler/cycle_ruler.dart';
import 'package:regula/ui/ruler/cycle_ruler_stack.dart';
import 'package:regula/ui/theme/regula_colors.dart';
import 'package:regula/ui/theme/regula_theme.dart';

import '../../support/golden.dart';

const _bleeding = [
  RulerBleeding.light,
  RulerBleeding.heavy,
  RulerBleeding.medium,
  RulerBleeding.light,
  RulerBleeding.spotting,
];

CycleRulerData _main() => CycleRulerData(
  dayCount: 42,
  bleeding: _bleeding,
  today: 29,
  expectedRange: const RulerExpectedRange(35, 42),
);

String _arabicDigits(int day) =>
    String.fromCharCodes('$day'.codeUnits.map((digit) => digit - 0x30 + 0x660));

const _mild = RulerSymptomLevel.mild;
const _moderate = RulerSymptomLevel.moderate;
const _strong = RulerSymptomLevel.strong;

CycleRulerStack _stack({bool arabic = false}) => CycleRulerStack(
  rows: [
    for (final (latin, arabicStart, days, symptoms)
        in <(String, String, int, Map<int, RulerSymptomLevel>)>[
          ('17 Eki', '١٧ أكتوبر', 38, {27: _mild, 33: _moderate}),
          ('11 Eyl', '١١ سبتمبر', 36, {31: _strong}),
          ('26 Tem', '٢٦ يوليو', 47, {29: _mild, 41: _moderate, 44: _strong}),
          ('27 Haz', '٢٧ يونيو', 29, {24: _strong}),
          ('17 May', '١٧ مايو', 41, {20: _mild, 33: _moderate, 38: _strong}),
          ('13 Nis', '١٣ أبريل', 34, {25: _mild, 30: _strong}),
        ])
      CycleRulerRow(
        data: CycleRulerData(
          dayCount: days,
          bleeding: _bleeding,
          symptoms: symptoms,
        ),
        leading: arabic ? arabicStart : latin,
        trailing: arabic ? _arabicDigits(days) : '$days',
      ),
  ],
);

/// Seven rulers, 320 px wide, one for each length around the label steps.
Widget _narrow() => SizedBox(
  width: 320,
  child: Column(
    children: [
      for (final days in [15, 28, 45, 60, 61, 90, 120])
        CycleRuler(
          data: CycleRulerData(dayCount: days, bleeding: _bleeding),
        ),
    ],
  ),
);

Future<void> _pump(
  WidgetTester tester,
  Widget child, {
  required double top,
  ThemeData? theme,
  bool rtl = false,
  double textScale = 1,
  double left = 20,
  double right = 20,
  Locale? locale,
}) async {
  final data = theme ?? RegulaTheme.light;
  useGoldenDevice(
    tester,
    brightness: data.brightness,
    locale: rtl ? const Locale('ar') : const Locale('tr', 'TR'),
  );
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: data,
      locale: locale ?? Locale(rtl ? 'ar' : 'tr'),
      supportedLocales: AppLocales.supported,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      home: Directionality(
        textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
        child: Builder(
          builder: (context) => Material(
            color: context.colors.bg,
            child: Padding(
              padding: EdgeInsets.fromLTRB(left, top, right, 0),
              child: Align(alignment: Alignment.topCenter, child: child),
            ),
          ),
        ),
      ),
    ),
  );
  expect(tester.takeException(), isNull);
}

void main() {
  setUpAll(loadAppFonts);

  final cases = {
    'light': (RegulaTheme.light, false, 1.0),
    'dark': (RegulaTheme.dark, false, 1.0),
    'light_rtl': (RegulaTheme.light, true, 1.0),
    'dark_rtl': (RegulaTheme.dark, true, 1.0),
    'light_text_200': (RegulaTheme.light, false, 2.0),
  };

  for (final MapEntry(key: name, value: (theme, rtl, scale)) in cases.entries) {
    // Both sit where the design has them, so the images can be laid over
    // Main.png and Patterns.png.
    testWidgets('ruler golden: $name', (tester) async {
      await _pump(
        tester,
        CycleRuler(
          data: _main(),
          formatDay: rtl ? _arabicDigits : (day) => '$day',
        ),
        top: 216,
        theme: theme,
        rtl: rtl,
        textScale: scale,
      );
      await expectLater(
        captureScreen(tester),
        matchesGoldenFile('goldens/ruler_$name.png'),
      );
    });

    testWidgets('stack golden: $name', (tester) async {
      await _pump(
        tester,
        _stack(arabic: rtl),
        top: 204,
        theme: theme,
        rtl: rtl,
        textScale: scale,
      );
      await expectLater(
        captureScreen(tester),
        matchesGoldenFile('goldens/stack_$name.png'),
      );
    });
  }

  testWidgets('large example golden from System.png', (tester) async {
    useGoldenDevice(tester);
    tester.view.physicalSize = const Size(1136, 190) * goldenPixelRatio;
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: RegulaTheme.light,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        home: Builder(
          builder: (context) => Material(
            color: context.colors.bg,
            child: CycleRuler(data: _main(), height: 190),
          ),
        ),
      ),
    );
    await expectLater(
      captureScreen(tester),
      matchesGoldenFile('goldens/ruler_system_light.png'),
    );
  });

  testWidgets('320 px golden, 15 to 120 days', (tester) async {
    await _pump(tester, _narrow(), top: 40);
    await expectLater(
      captureScreen(tester),
      matchesGoldenFile('goldens/narrow_320_light.png'),
    );
  });

  group('screen reader sentence', () {
    CycleRulerData running({
      List<RulerBleeding?> bleeding = _bleeding,
      RulerExpectedRange? range = const RulerExpectedRange(35, 42),
    }) => CycleRulerData(
      dayCount: 42,
      bleeding: bleeding,
      today: 29,
      expectedRange: range,
    );

    final sentences = <String, (CycleRulerData, String, String)>{
      'full summary': (
        running(),
        'Day 29 of the cycle, 5 days of bleeding, '
            'next period expected between day 35 and day 42.',
        'Döngünün 29. günü, 5 gün kanama, '
            'beklenen aralık 35. ile 42. gün arası.',
      ),
      'one day of bleeding': (
        running(bleeding: [RulerBleeding.light]),
        'Day 29 of the cycle, 1 day of bleeding, '
            'next period expected between day 35 and day 42.',
        'Döngünün 29. günü, 1 gün kanama, '
            'beklenen aralık 35. ile 42. gün arası.',
      ),
      'no bleeding record': (
        running(bleeding: []),
        'Day 29 of the cycle, no bleeding recorded, '
            'next period expected between day 35 and day 42.',
        'Döngünün 29. günü, kanama kaydı yok, '
            'beklenen aralık 35. ile 42. gün arası.',
      ),
      'no expected range': (
        running(range: null),
        'Day 29 of the cycle, 5 days of bleeding.',
        'Döngünün 29. günü, 5 gün kanama.',
      ),
      'no bleeding record and no expected range': (
        running(bleeding: [], range: null),
        'Day 29 of the cycle, no bleeding recorded.',
        'Döngünün 29. günü, kanama kaydı yok.',
      ),
      'finished cycle': (
        CycleRulerData(dayCount: 38, bleeding: _bleeding),
        'Cycle length 38 days, 5 days of bleeding.',
        'Döngü uzunluğu 38 gün, 5 gün kanama.',
      ),
      'finished cycle without a bleeding record': (
        CycleRulerData(dayCount: 1),
        'Cycle length 1 day, no bleeding recorded.',
        'Döngü uzunluğu 1 gün, kanama kaydı yok.',
      ),
    };

    for (final MapEntry(key: name, value: (data, en, tr))
        in sentences.entries) {
      for (final (language, sentence) in [('en', en), ('tr', tr)]) {
        testWidgets('$name, $language', (tester) async {
          final handle = tester.ensureSemantics();
          await _pump(
            tester,
            CycleRuler(data: data),
            top: 216,
            locale: Locale(language),
          );
          expect(
            tester.getSemantics(find.byType(CycleRuler)),
            matchesSemantics(label: sentence, isImage: true),
          );
          handle.dispose();
        });
      }
    }

    for (final (language, sentence) in [
      ('en', 'Cycle started Oct 17, length 38 days, 5 days of bleeding.'),
      ('tr', 'Döngü başlangıcı 17 Eki, uzunluğu 38 gün, 5 gün kanama.'),
    ]) {
      testWidgets('a stack row is read once, $language', (tester) async {
        final handle = tester.ensureSemantics();
        final locale = Locale(language);
        final format = RegionalFormat(language: locale);
        await _pump(
          tester,
          CycleRulerStack(
            rows: [
              CycleRulerRow(
                data: CycleRulerData(dayCount: 38, bleeding: _bleeding),
                leading: format.dayMonth(10, 17),
                trailing: format.number(38),
              ),
            ],
          ),
          top: 204,
          locale: locale,
        );
        expect(
          tester.getSemantics(find.byType(CycleRuler)),
          matchesSemantics(label: sentence, isImage: true),
        );
        expect(find.bySemanticsLabel(format.dayMonth(10, 17)), findsNothing);
        expect(find.bySemanticsLabel('38'), findsNothing);
        handle.dispose();
      });
    }

    testWidgets('Arabic falls back to English, right to left', (tester) async {
      final handle = tester.ensureSemantics();
      await _pump(tester, CycleRuler(data: _main()), top: 216, rtl: true);
      expect(
        tester.getSemantics(find.byType(CycleRuler)),
        matchesSemantics(
          label:
              'Day 29 of the cycle, 5 days of bleeding, '
              'next period expected between day 35 and day 42.',
          isImage: true,
          textDirection: TextDirection.rtl,
        ),
      );
      handle.dispose();
    });

    testWidgets('the caller can replace it', (tester) async {
      final handle = tester.ensureSemantics();
      await _pump(
        tester,
        CycleRuler(data: _main(), semanticsLabel: (s) => 'day ${s.today}'),
        top: 216,
      );
      expect(find.bySemanticsLabel('day 29'), findsOneWidget);
      handle.dispose();
    });
  });

  testWidgets('larger text makes room without shrinking the ruler', (
    tester,
  ) async {
    await _pump(tester, CycleRuler(data: _main()), top: 216, textScale: 2);
    expect(tester.getSize(find.byType(CycleRuler)), const Size(350, 120));
  });

  group('a long cycle in a stack', () {
    Future<List<CycleRuler>> lines(
      WidgetTester tester,
      List<int> lengths, {
      double width = 350,
      double textScale = 1,
    }) async {
      await _pump(
        tester,
        SizedBox(
          width: width,
          child: SingleChildScrollView(
            child: CycleRulerStack(
              rows: [
                for (final days in lengths)
                  CycleRulerRow(
                    data: CycleRulerData(
                      dayCount: days,
                      bleeding: _bleeding,
                      symptoms: {days: _strong},
                    ),
                    leading: '17 Eki',
                    trailing: '$days',
                  ),
              ],
            ),
          ),
        ),
        top: 0,
        textScale: textScale,
      );
      return tester.widgetList<CycleRuler>(find.byType(CycleRuler)).toList();
    }

    testWidgets('goes on in the next line and loses no day', (tester) async {
      final rulers = await lines(tester, [30, 90]);
      expect([for (final r in rulers) r.data.dayCount], [30, 49, 41]);
      expect({for (final r in rulers) r.scaleDays}, {49});
      expect(rulers[1].data.symptoms, isEmpty);
      expect(rulers[2].data.symptoms, {41: _strong});
      expect(rulers[1].data.summary.bleedingDays, 5);
      expect(rulers[2].data.summary.bleedingDays, 0);
    });

    testWidgets('up to 63 days there is one scale and one line', (
      tester,
    ) async {
      final rulers = await lines(tester, [30, 63]);
      expect([for (final r in rulers) r.data.dayCount], [30, 63]);
    });

    for (final width in [280.0, 350.0]) {
      for (final textScale in [1.0, 2.0, 3.1]) {
        testWidgets('a day keeps 3 px: $width, $textScale', (tester) async {
          final rulers = await lines(
            tester,
            [90, 29, 182, 47],
            width: width,
            textScale: textScale,
          );
          final room = tester.getSize(find.byType(CycleRuler).first).width - 8;
          expect(room / rulers.first.scaleDays!, greaterThanOrEqualTo(3));
          expect(
            rulers.fold(0, (sum, ruler) => sum + ruler.data.dayCount),
            90 + 29 + 182 + 47,
          );
        });
      }
    }
  });
}
