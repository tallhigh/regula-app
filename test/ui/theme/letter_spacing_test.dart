import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:regula/ui/theme/regula_text.dart';
import 'package:regula/ui/theme/regula_theme.dart';

void main() {
  const spacing = [
    (RegulaText.display, -5.8),
    (RegulaText.title, -0.64),
    (RegulaText.figure, 0.0),
    (RegulaText.value, 0.0),
    (RegulaText.sectionLarge, 0.0),
    (RegulaText.section, 0.0),
    (RegulaText.button, 0.0),
    (RegulaText.bodyLarge, 0.0),
    (RegulaText.body, 0.0),
    (RegulaText.bodySmall, 0.0),
    (RegulaText.note, 0.0),
    (RegulaText.label, 0.0),
    (RegulaText.tab, 0.0),
  ];

  testWidgets('no style takes the letter spacing of Material', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: RegulaTheme.light,
        home: Scaffold(
          body: SingleChildScrollView(
            child: Column(
              children: [
                for (final (style, _) in spacing) Text('a', style: style),
                const Text('a'),
              ],
            ),
          ),
        ),
      ),
    );
    expect(
      [
        for (final paragraph in tester.renderObjectList<RenderParagraph>(
          find.byType(RichText),
        ))
          paragraph.text.style!.letterSpacing,
      ],
      [for (final (_, value) in spacing) value, 0.0],
    );
  });

  test('the theme has no Material letter spacing left', () {
    final t = RegulaTheme.light.textTheme;
    for (final style in [
      t.displayMedium, t.headlineSmall, t.titleLarge, t.titleMedium, //
      t.titleSmall, t.bodyLarge, t.bodyMedium, t.bodySmall, t.labelLarge,
      t.labelMedium, t.labelSmall,
    ]) {
      expect(style!.letterSpacing, 0);
    }
  });
}
