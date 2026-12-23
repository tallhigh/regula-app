import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:regula/ui/components/month_picker.dart';
import 'package:regula/ui/components/regula_button.dart';
import 'package:regula/ui/components/regula_text_field.dart';
import 'package:regula/ui/gallery/component_gallery.dart';
import 'package:regula/ui/theme/regula_metrics.dart';

import '../../support/golden.dart';
import 'harness.dart';

/// Everything that takes a tap inside the components.
final _tappable = find.byWidgetPredicate(
  (widget) =>
      (widget is InkResponse && widget.onTap != null) ||
      widget is Switch ||
      widget is TextField,
);

/// How many tappable parts each family has.
const _parts = {
  'buttons': 7,
  // 5 + 6 + 7 + 5 + 2, then 5 + 6 + 1 for the empty values.
  'pickers': 37,
  // 2 switches, 3 rows, 2 segments.
  'lists': 7,
  'text_fields': 4,
  'top_bar': 3,
  'notice': 0,
  'section_card': 2,
  'delete_text': 2,
  'icon_rows': 3,
  'search_field': 2,
  'period_edit': 8,
  'privacy_rows': 5,
  'log_cards': 2,
  'small_links': 3,
  'tab_bar': 5,
  // 2 rows, 1 arrow and 22 days that can be chosen, the switch, the button.
  'welcome': 27,
  'pin_pad': 11,
};

void _tap() {}

bool _isDay(Element part) =>
    part.findAncestorWidgetOfExactType<PeriodDayPicker>() != null;

void main() {
  setUpAll(loadAppFonts);

  for (final (platform, smallest) in [
    (TargetPlatform.iOS, 44.0),
    (TargetPlatform.android, 48.0),
  ]) {
    group('every part is at least $smallest on ${platform.name}', () {
      for (final MapEntry(key: name, value: family)
          in ComponentGallery.families.entries) {
        for (final width in [320.0, 360.0, 390.0]) {
          testWidgets('$name, $width wide', (tester) async {
            expect(RegulaSpace.touchTarget, smallest);
            await pumpComponent(tester, family, size: Size(width, 2400));
            final parts = _tappable.evaluate().toList();
            expect(parts, hasLength(_parts[name]));
            for (final part in parts) {
              final size = part.size!;
              if (size.width < smallest && _isDay(part)) {
                // Seven columns do not fit. They share the whole card.
                expect(size.width, closeTo((width - 40) / 7, 0.01));
                expect(size.height, greaterThanOrEqualTo(smallest));
                continue;
              }
              expect(
                size.shortestSide,
                greaterThanOrEqualTo(smallest),
                reason: '${part.widget} is $size',
              );
            }
          }, variant: TargetPlatformVariant.only(platform));
        }
      }
    });
  }

  testWidgets('the edge of a touch target reacts', (tester) async {
    var taps = 0;
    await pumpComponent(
      tester,
      RegulaButton.primary(label: 'Kaydet', onPressed: () => taps++),
    );
    final box = tester.getRect(find.byType(RegulaButton));
    expect(box.height, RegulaButton.height);
    await tester.tapAt(box.topCenter + const Offset(0, 1));
    await tester.tapAt(box.bottomCenter - const Offset(0, 1));
    expect(taps, 2);
  });

  testWidgets('a short link still fills a touch target', (tester) async {
    var taps = 0;
    await pumpComponent(
      tester,
      RegulaButton.link(label: 'Aç', onPressed: () => taps++),
    );
    final box = tester.getRect(find.byType(RegulaButton));
    expect(box.size, Size.square(RegulaSpace.touchTarget));
    expect(tester.getRect(find.text('Aç')).right, box.right);
    await tester.tapAt(box.topLeft + const Offset(4, 4));
    expect(taps, 1);
  }, variant: TargetPlatformVariant.mobile());

  testWidgets('compact parts have the height of the design', (tester) async {
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    for (final (part, height) in <(Widget, double)>[
      (const RegulaButton.link(label: 'Düzenle', onPressed: _tap), 44),
      (const RegulaButton.deleteText(label: 'Sil', onPressed: _tap), 44),
      (const RegulaButton.lowText(label: 'Atla', onPressed: _tap), 44),
      (const RegulaButton.smallLink(label: 'Koşullar', onPressed: _tap), 44),
      (RegulaTextField.search(label: 'Ara', controller: controller), 50),
    ]) {
      await pumpComponent(tester, part);
      expect(tester.getSize(find.byWidget(part)).height, height);
    }
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('the whole height of a switch reacts', (tester) async {
    await pumpComponent(tester, ComponentGallery.families['lists']!);
    final box = tester.getRect(find.byType(Switch).first);
    expect(tester.widget<Switch>(find.byType(Switch).first).value, isTrue);
    await tester.tapAt(box.topCenter + const Offset(0, 1));
    await tester.pumpAndSettle();
    expect(tester.widget<Switch>(find.byType(Switch).first).value, isFalse);
  }, variant: TargetPlatformVariant.mobile());
}
