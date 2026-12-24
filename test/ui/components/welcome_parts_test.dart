import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:regula/core/regional_format.dart';
import 'package:regula/domain/day.dart';
import 'package:regula/ui/components/check_list.dart';
import 'package:regula/ui/components/list_group.dart';
import 'package:regula/ui/components/month_picker.dart';
import 'package:regula/ui/components/pin_pad.dart';
import 'package:regula/ui/components/regula_icon_button.dart';
import 'package:regula/ui/components/step_progress.dart';

import '../../support/golden.dart';
import '../../support/overflow.dart';
import 'harness.dart';

void main() {
  setUpAll(loadAppFonts);

  SemanticsData data(WidgetTester tester, Pattern label) =>
      tester.getSemantics(find.bySemanticsLabel(label)).getSemanticsData();

  Widget picker({
    required Day month,
    Day? selected,
    Day? today,
    Day? firstDay,
    ValueChanged<Day>? onMonth,
    ValueChanged<Day>? onDay,
    String? region,
    Locale language = const Locale('tr'),
  }) => PeriodDayPicker(
    semanticLabel: 'takvim',
    month: month,
    selected: selected,
    lastDay: today ?? Day(2026, 12, 22),
    firstDay: firstDay,
    format: RegionalFormat(language: language, region: region),
    onMonthChanged: onMonth ?? (_) {},
    onSelected: onDay ?? (_) {},
  );

  testWidgets('today can be chosen, tomorrow cannot', (tester) async {
    final chosen = <Day>[];
    await pumpComponent(
      tester,
      picker(month: Day(2026, 12, 5), onDay: chosen.add),
    );
    await tester.tap(find.text('23'));
    await tester.tap(find.text('31'));
    expect(chosen, isEmpty);
    await tester.tap(find.text('22'));
    await tester.tap(find.text('1'));
    expect(chosen, [Day(2026, 12, 22), Day(2026, 12, 1)]);

    expect(data(tester, '22 Ara 2026').hasAction(SemanticsAction.tap), isTrue);
    final tomorrow = data(tester, '23 Ara 2026');
    expect(tomorrow.hasAction(SemanticsAction.tap), isFalse);
    expect(tomorrow.flagsCollection.isEnabled.name, 'isFalse');
  });

  testWidgets('days and months before the first day cannot be chosen', (
    tester,
  ) async {
    final chosen = <Day>[];
    final months = <Day>[];
    await pumpComponent(
      tester,
      picker(
        month: Day(2026, 11, 1),
        firstDay: Day(2026, 11, 24),
        onDay: chosen.add,
        onMonth: months.add,
      ),
    );
    await tester.tap(find.text('23'));
    await tester.tap(find.byType(RegulaIconButton).first);
    await tester.tap(find.text('24'));
    await tester.tap(find.byType(RegulaIconButton).last);
    expect(chosen, [Day(2026, 11, 24)]);
    expect(months, [Day(2026, 12, 1)]);
  });

  testWidgets('the months go over the year, not past this one', (tester) async {
    final months = <Day>[];
    Finder arrow(int i) => find.byType(RegulaIconButton).at(i);
    await pumpComponent(
      tester,
      picker(month: Day(2026, 1, 31), onMonth: months.add),
    );
    await tester.tap(arrow(0));
    await tester.tap(arrow(1));
    expect(months, [Day(2025, 12, 1), Day(2026, 2, 1)]);

    await pumpComponent(
      tester,
      picker(month: Day(2026, 12, 1), onMonth: months.add),
    );
    await tester.tap(arrow(1));
    expect(months, hasLength(2));
  });

  testWidgets('the columns follow the first day of the week', (tester) async {
    // November 1, 2026 is a Sunday.
    for (final (language, region, first) in [
      (const Locale('tr'), 'TR', false),
      (const Locale('en'), 'US', true),
    ]) {
      await pumpComponent(
        tester,
        picker(month: Day(2026, 11, 1), language: language, region: region),
        locale: language,
      );
      final sunday = tester.getCenter(find.text('1')).dx;
      final monday = tester.getCenter(find.text('2')).dx;
      expect(sunday < monday, first, reason: region);
      final head = find.text(language.languageCode == 'tr' ? 'Pz' : 'Su');
      expect(tester.getCenter(head).dx, closeTo(sunday, 0.5));
    }
  });

  testWidgets('every month has all its days once', (tester) async {
    for (final (month, days) in [
      (Day(2024, 2, 1), 29),
      (Day(2026, 2, 1), 28),
      (Day(2026, 8, 1), 31),
      (Day(2026, 11, 1), 30),
    ]) {
      await pumpComponent(tester, picker(month: month));
      for (var day = 1; day <= 31; day++) {
        expect(find.text('$day'), day <= days ? findsOneWidget : findsNothing);
      }
    }
  });

  testWidgets('the chosen day differs without color', (tester) async {
    await pumpComponent(
      tester,
      picker(month: Day(2026, 11, 1), selected: Day(2026, 11, 24)),
    );
    FontWeight? weight(String day) =>
        tester.widget<Text>(find.text(day)).style!.fontWeight;
    expect(weight('24'), FontWeight.w600);
    expect(weight('23'), isNot(FontWeight.w600));
    expect(
      data(tester, '24 Kas 2026').flagsCollection.isSelected.name,
      'isTrue',
    );
    expect(
      data(tester, '23 Kas 2026').flagsCollection.isSelected.name,
      'isFalse',
    );
  });

  testWidgets('a check row and a switch card are read as one', (tester) async {
    bool? checked;
    await pumpComponent(
      tester,
      Column(
        children: [
          RegulaCheckList(
            children: [
              RegulaCheckRow(
                title: 'Migren',
                subtitle: 'Atak',
                checked: false,
                onChanged: (value) => checked = value,
              ),
            ],
          ),
          RegulaSwitchCard(
            title: 'Tahmin',
            subtitle: 'Aralık',
            value: true,
            onChanged: (_) {},
          ),
          const StepProgress(total: 3, done: 1, semanticLabel: '4 adımdan 2.'),
        ],
      ),
    );
    final row = data(tester, 'Migren\nAtak');
    expect(row.flagsCollection.isChecked.name, 'isFalse');
    await tester.tap(find.text('Atak'));
    expect(checked, isTrue);
    final card = data(tester, 'Tahmin\nAralık');
    expect(card.flagsCollection.isToggled.name, 'isTrue');
    expect(find.bySemanticsLabel('4 adımdan 2.'), findsOneWidget);
  });

  testWidgets('the dots say how many digits, never which', (tester) async {
    for (final (entered, dots, label) in [
      (0, 4, 'Rakam girilmedi'),
      (3, 4, '3 rakam girildi'),
      (8, 8, '8 rakam girildi'),
    ]) {
      await pumpComponent(tester, PinDots(entered: entered, atLeast: 4));
      expect(find.byType(Container), findsNWidgets(dots));
      expect(data(tester, label).label, label);
    }
  });

  testWidgets('the PIN keys keep their order from right to left', (
    tester,
  ) async {
    final digits = <int>[];
    var deleted = 0;
    await pumpComponent(
      tester,
      PinPad(onDigit: digits.add, onDelete: () => deleted++),
      locale: const Locale('ar'),
    );
    expect(
      tester.getCenter(find.text('1')).dx,
      lessThan(tester.getCenter(find.text('3')).dx),
    );
    for (var digit = 0; digit < 10; digit++) {
      await tester.tap(find.text('$digit'));
    }
    expect(digits, List.generate(10, (i) => i));
    await tester.tap(find.byType(InkWell).last);
    expect(deleted, 1);

    await pumpComponent(tester, const PinPad(onDigit: null, onDelete: null));
    expect(
      data(tester, '5').hasAction(SemanticsAction.tap),
      isFalse,
      reason: 'disabled',
    );
    expect(
      data(tester, 'Son rakamı sil').flagsCollection.isEnabled.name,
      'isFalse',
    );
  });

  testWidgets('calendar and keys fit at 200% on a small phone', (tester) async {
    for (final locale in const [Locale('en'), Locale('ar')]) {
      await expectNoOverflow(
        tester,
        Scaffold(
          body: SingleChildScrollView(
            child: Column(
              children: [
                picker(month: Day(2026, 12, 1), language: locale),
                PinPad(onDigit: (_) {}, onDelete: () {}),
              ],
            ),
          ),
        ),
        size: const Size(320, 568),
        textScale: 2,
        locale: locale,
      );
    }
  });
}
