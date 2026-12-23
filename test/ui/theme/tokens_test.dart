import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:regula/ui/theme/regula_colors.dart';
import 'package:regula/ui/theme/regula_metrics.dart';
import 'package:regula/ui/theme/regula_text.dart';
import 'package:regula/ui/theme/regula_theme.dart';

/// Every text and background pair used in `design/html`, by token name.
const List<(String, String)> textPairs = [
  ('ink', 'bg'),
  ('ink', 'card'),
  ('sub', 'bg'),
  ('sub', 'card'),
  ('onbtn', 'btn'), // Primary button, Pro badge.
  ('btn', 'onbtn'), // Pro badge on an inverted row.
  ('card', 'ink'), // Selected segment, for example "12 ay" in the report.
  ('blood', 'bg'), // Error text, "Bu regli sil".
  ('blood', 'card'), // "Tüm verileri sil".
  ('onblood', 'blood'), // Bleeding day in the calendar, delete button.
  ('ink', 'bloodSoft'), // Expected range in the calendar.
  ('sub', 'bloodSoft'), // Guide card.
  ('onblue', 'blue'), // Selected symptom.
  ('ink', 'blueSoft'), // Pain scale.
  ('ochre', 'bg'), // Article notice.
  ('ink', 'ochreSoft'), // Notice box.
];

Map<String, Color> byToken(RegulaColors c) => {
  'bg': c.bg,
  'card': c.card,
  'ink': c.ink,
  'sub': c.sub,
  'line': c.line,
  'tick': c.tick,
  'blood': c.blood,
  'bloodSoft': c.bloodSoft,
  'blue': c.blue,
  'blueSoft': c.blueSoft,
  'ochre': c.ochre,
  'ochreSoft': c.ochreSoft,
  'btn': c.btn,
  'onbtn': c.onBtn,
  'onblood': c.onBlood,
  'onblue': c.onBlue,
};

double contrast(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
}

void main() {
  final tokens = jsonDecode(
    File('design/tokens.json').readAsStringSync(),
  ) as Map<String, dynamic>;
  const modes = {'light': RegulaColors.light, 'dark': RegulaColors.dark};

  for (final MapEntry(key: mode, value: colors) in modes.entries) {
    test('$mode colors match tokens.json', () {
      final expected = (tokens[mode] as Map<String, dynamic>).map(
        (name, hex) => MapEntry(
          name,
          Color(
            0xFF000000 | int.parse((hex as String).substring(1), radix: 16),
          ),
        ),
      );
      expect(byToken(colors), expected);
    });

    for (final (text, background) in textPairs) {
      test('$mode: $text on $background is at least 4.5:1', () {
        final map = byToken(colors);
        expect(
          contrast(map[text]!, map[background]!),
          greaterThanOrEqualTo(4.5),
        );
      });
    }
  }

  test('contrast formula matches the WCAG reference values', () {
    const black = Color(0xFF000000);
    const white = Color(0xFFFFFFFF);
    expect(contrast(black, white), closeTo(21, 0.001));
    expect(contrast(white, const Color(0xFF767676)), closeTo(4.54, 0.01));
  });

  test('metrics match tokens.json', () {
    final radius = tokens['radius'] as Map<String, dynamic>;
    expect(radius, {
      'card': RegulaRadius.card,
      'button': RegulaRadius.button,
      'option': RegulaRadius.option,
      'chip': RegulaRadius.chip,
    });
    final space = tokens['space'] as Map<String, dynamic>;
    expect(space['screen'], RegulaSpace.screen);
    expect(space['card'], RegulaSpace.card);
    expect(space['steps'], [
      RegulaSpace.x4,
      RegulaSpace.x8,
      RegulaSpace.x12,
      RegulaSpace.x16,
      RegulaSpace.x20,
      RegulaSpace.x24,
    ]);
    expect(tokens['minTouch'], RegulaSpace.minTouch);
    expect(tokens['font'], RegulaFonts.sans);
  });

  test('copyWith and lerp keep every color', () {
    const light = RegulaColors.light;
    const dark = RegulaColors.dark;
    expect(byToken(light.copyWith()), byToken(light));
    expect(byToken(light.lerp(dark, 0)), byToken(light));
    expect(byToken(light.lerp(dark, 1)), byToken(dark));
  });

  test('Material roles use red only for errors and never blue', () {
    for (final theme in [RegulaTheme.light, RegulaTheme.dark]) {
      final c = theme.extension<RegulaColors>()!;
      final s = theme.colorScheme;
      expect(s.error, c.blood);
      expect(s.primary, c.btn);
      final other = [
        s.primary, s.secondary, s.tertiary, s.primaryContainer, //
        s.secondaryContainer, s.tertiaryContainer, s.surface, s.outline,
        s.inversePrimary, s.primaryFixed, s.secondaryFixed, s.tertiaryFixed,
      ];
      for (final color in [c.blood, c.bloodSoft, c.blue, c.blueSoft]) {
        expect(other, isNot(contains(color)));
      }
    }
  });

  test('no color is hard-coded outside the token file', () {
    final pattern = RegExp(
      r'Color\(0x|Color\.from|(?<!\w)Colors\.(?!transparent)',
    );
    final offenders = [
      for (final file in Directory(
        'lib',
      ).listSync(recursive: true).whereType<File>())
        if (file.path.endsWith('.dart') &&
            !file.path.endsWith('regula_colors.dart') &&
            pattern.hasMatch(file.readAsStringSync()))
          file.path,
    ];
    expect(offenders, isEmpty);
  });

  test('spaced styles are read from the theme, not used directly', () {
    // Only the theme removes the spacing for Arabic and Devanagari.
    final pattern = RegExp(r'RegulaText\s*\.\s*(?:display|title)\b');
    final offenders = [
      for (final file in Directory(
        'lib',
      ).listSync(recursive: true).whereType<File>())
        if (file.path.endsWith('.dart') &&
            !file.path.endsWith('regula_theme.dart') &&
            pattern.hasMatch(file.readAsStringSync()))
          file.path,
    ];
    expect(offenders, isEmpty);
  });
}
