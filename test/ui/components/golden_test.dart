import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:regula/ui/gallery/component_gallery.dart';
import 'package:regula/ui/theme/regula_metrics.dart';

import '../../support/golden.dart';
import 'harness.dart';

const _heights = {
  'buttons': 570.0,
  'pickers': 1360.0,
  'lists': 640.0,
  'text_fields': 510.0,
  'top_bar': 160.0,
  'notice': 200.0,
  'section_card': 340.0,
  'delete_text': 146.0,
  'icon_rows': 230.0,
  'search_field': 152.0,
  'period_edit': 520.0,
  'privacy_rows': 450.0,
  'log_cards': 400.0,
  'small_links': 84.0,
  'tab_bar': 124.0,
  'welcome': 764.0,
  'pin_pad': 440.0,
};

void main() {
  setUpAll(loadAppFonts);

  // The design is drawn for iOS.
  final ios = TargetPlatformVariant.only(TargetPlatform.iOS);

  for (final MapEntry(key: name, value: family)
      in ComponentGallery.families.entries) {
    for (final brightness in Brightness.values) {
      testWidgets('$name golden: ${brightness.name}', (tester) async {
        await pumpComponent(
          tester,
          family,
          size: Size(goldenSize.width, _heights[name]!),
          brightness: brightness,
        );
        await expectLater(
          captureScreen(tester),
          matchesGoldenFile('goldens/${name}_${brightness.name}.png'),
        );
      }, variant: ios);
    }
  }

  final all = Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: RegulaSpace.x24,
    children: ComponentGallery.families.values.toList(),
  );

  testWidgets('all components golden: right to left', (tester) async {
    await pumpComponent(
      tester,
      all,
      size: const Size(390, 6450),
      locale: const Locale('ar'),
    );
    await expectLater(
      captureScreen(tester),
      matchesGoldenFile('goldens/all_light_rtl.png'),
    );
  }, variant: ios);

  testWidgets('all components golden: text 200%', (tester) async {
    await pumpComponent(
      tester,
      all,
      size: const Size(390, 10300),
      textScale: 2,
    );
    await expectLater(
      captureScreen(tester),
      matchesGoldenFile('goldens/all_light_text_200.png'),
    );
  }, variant: ios);
}
