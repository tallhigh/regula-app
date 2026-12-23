import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:regula/domain/ruler/ruler_data.dart';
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

String _sentence(CycleRulerSummary s) =>
    'day ${s.today}, ${s.bleedingDays} days of bleeding, '
    'expected ${s.expectedRange?.startDay} to ${s.expectedRange?.endDay}';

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
        semanticsLabel: (s) => '$latin, ${s.dayCount}',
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
          semanticsLabel: _sentence,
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
          semanticsLabel: _sentence,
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
        home: Builder(
          builder: (context) => Material(
            color: context.colors.bg,
            child: CycleRuler(
              data: _main(),
              semanticsLabel: _sentence,
              height: 190,
            ),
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

  testWidgets('screen reader gets one sentence from the summary', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await _pump(
      tester,
      CycleRuler(data: _main(), semanticsLabel: _sentence),
      top: 216,
    );

    expect(
      tester.getSemantics(find.byType(CycleRuler)),
      matchesSemantics(
        label: 'day 29, 5 days of bleeding, expected 35 to 42',
        isImage: true,
      ),
    );
    handle.dispose();
  });

  testWidgets('a stack row is read once', (tester) async {
    final handle = tester.ensureSemantics();
    await _pump(tester, _stack(), top: 204);

    expect(find.bySemanticsLabel('17 Eki, 38'), findsOneWidget);
    expect(find.bySemanticsLabel('17 Eki'), findsNothing);
    handle.dispose();
  });

  testWidgets('larger text makes room without shrinking the ruler', (
    tester,
  ) async {
    await _pump(
      tester,
      CycleRuler(data: _main(), semanticsLabel: _sentence),
      top: 216,
      textScale: 2,
    );
    expect(tester.getSize(find.byType(CycleRuler)), const Size(350, 120));
  });
}
