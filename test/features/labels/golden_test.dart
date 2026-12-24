import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:regula/data/regula_database.dart';
import 'package:regula/domain/records.dart';
import 'package:regula/l10n/generated/app_localizations.dart';
import 'package:regula/ui/components/regula_icon.dart';

import '../../support/golden.dart';
import '../../support/overflow.dart';
import 'support.dart';

/// Only the rows of the design, to compare the two pictures.
Future<void> _addOnlyDesign(RegulaDatabase diary) async {
  await addLabelsDesign(diary);
  await diary.customStatement(
    'DELETE FROM labels WHERE custom_name IS NULL AND "key" NOT IN '
    "('cramps', 'lowerBackPain', 'headache', 'acne', 'hairGrowth')",
  );
}

Future<void> _addFull(RegulaDatabase diary) async {
  await _addOnlyDesign(diary);
  await addCustom(diary, [longName]);
}

Future<void> _addRecorded(RegulaDatabase diary) async {
  await _addOnlyDesign(diary);
  final office = (await diary.readLabels()).last;
  for (var day = 0; day < 12; day++) {
    await diary.saveDayLabel(
      DayLabel(day: designDay.addDays(-day), labelId: office.id),
    );
  }
}

typedef _State = ({
  Future<void> Function(RegulaDatabase diary) prepare,
  Future<void> Function(WidgetTester tester, AppLocalizations l10n)? act,
  bool scrolls,
});

Future<void> _openEdit(WidgetTester tester, AppLocalizations l10n) async {
  await tapOn(tester, find.text(l10n.labelsArrange));
  await tapOn(tester, iconButton(RegulaGlyph.edit).last);
}

final _states = <String, _State>{
  // `Labels.png`, `Dark-Labels.png`.
  'main': (prepare: _addOnlyDesign, act: null, scrolls: true),
  // Not in the design.
  'all': (prepare: addLabelsDesign, act: null, scrolls: true),
  'full_long_name': (prepare: _addFull, act: null, scrolls: true),
  'over_limit': (
    prepare: (diary) async {
      await _addFull(diary);
      await addCustom(diary, ['Gece vardiyası', 'Yeni ilaç']);
    },
    act: null,
    scrolls: true,
  ),
  'arranging': (
    prepare: _addFull,
    act: (tester, l10n) => tapOn(tester, find.text(l10n.labelsArrange)),
    scrolls: true,
  ),
  'not_found': (
    prepare: addLabelsDesign,
    act: (tester, l10n) async {
      await tester.enterText(find.byType(TextField), 'qqq');
      tester.testTextInput.hide();
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
    },
    scrolls: false,
  ),
  'full_question': (
    prepare: _addFull,
    act: (tester, l10n) => tapOn(tester, iconButton(RegulaGlyph.plus)),
    scrolls: false,
  ),
  'new_label': (
    prepare: _addOnlyDesign,
    act: (tester, l10n) => tapOn(tester, iconButton(RegulaGlyph.plus)),
    scrolls: false,
  ),
  'edit_label': (prepare: _addRecorded, act: _openEdit, scrolls: false),
  'name_taken': (
    prepare: _addRecorded,
    act: (tester, l10n) async {
      await _openEdit(tester, l10n);
      await tester.enterText(find.byType(TextField).last, 'SOĞUK HAVA');
      FocusManager.instance.primaryFocus?.unfocus();
      await tapOn(tester, find.text(l10n.save));
    },
    scrolls: false,
  ),
  'delete_question': (
    prepare: _addRecorded,
    act: (tester, l10n) async {
      await _openEdit(tester, l10n);
      await tapOn(tester, find.text(l10n.labelsDelete));
    },
    scrolls: false,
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

  Future<void> scrollToEnd(WidgetTester tester) async {
    await tester.drag(
      find.byType(SingleChildScrollView).last,
      const Offset(0, -9000),
    );
    await tester.pumpAndSettle();
  }

  for (final (variant, brightness, locale, scale, small) in [
    ('light', Brightness.light, const Locale('tr', 'TR'), 1.0, false),
    ('dark', Brightness.dark, const Locale('tr', 'TR'), 1.0, false),
    ('light_rtl', Brightness.light, const Locale('ar'), 1.0, false),
    ('light_text_200', Brightness.light, const Locale('tr', 'TR'), 2.0, false),
    ('small', Brightness.light, const Locale('tr', 'TR'), 1.0, true),
    ('small_text_200', Brightness.light, const Locale('tr', 'TR'), 2.0, true),
  ]) {
    for (final MapEntry(key: name, value: state) in _states.entries) {
      testWidgets('$name golden: $variant', (tester) async {
        useDesignDevice(
          tester,
          brightness: brightness,
          locale: locale,
          scale: scale,
        );
        if (small) {
          tester.view
            ..physicalSize = const Size(320, 568) * goldenPixelRatio
            ..padding = FakeViewPadding.zero;
        }
        await pumpLabels(tester, prepare: state.prepare);
        await state.act?.call(tester, lookupAppLocalizations(locale));
        await expectGolden(tester, '${name}_$variant');
        final sheet = !state.scrolls && name != 'not_found';
        if (state.scrolls || sheet && scale == 2) {
          await scrollToEnd(tester);
          await expectGolden(tester, '${name}_${variant}_end');
        }
      }, variant: ios);
    }
  }

  for (final brightness in Brightness.values) {
    testWidgets('loading golden: ${brightness.name}', (tester) async {
      useDesignDevice(tester, brightness: brightness);
      final gate = Completer<void>();
      await pumpLabels(
        tester,
        beforeOpening: (diary) => diary.labelsGate = gate,
      );
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      expect(find.text(tr.todayLoading), findsOneWidget);
      await expectGolden(tester, 'loading_${brightness.name}');
      gate.complete();
      await tester.pumpAndSettle();
      expect(find.text(tr.labelCramps), findsOneWidget);
    }, variant: ios);

    testWidgets('read error golden: ${brightness.name}', (tester) async {
      useDesignDevice(tester, brightness: brightness);
      await pumpLabels(
        tester,
        beforeOpening: (diary) => diary.labelsBroken = true,
      );
      await expectGolden(tester, 'read_error_${brightness.name}');
    }, variant: ios);
  }
}
