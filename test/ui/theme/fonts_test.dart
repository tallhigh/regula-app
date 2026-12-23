import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:regula/ui/theme/regula_text.dart';

import '../../support/golden.dart';

typedef BundledFont = ({String family, int weight, String asset});

/// The fonts declared in the FontManifest of the app bundle.
Future<List<BundledFont>> bundledFonts() async {
  final manifest = jsonDecode(
    await rootBundle.loadString('FontManifest.json'),
  ) as List<dynamic>;
  return [
    for (final entry in manifest.cast<Map<String, dynamic>>())
      for (final font
          in (entry['fonts'] as List<dynamic>).cast<Map<String, dynamic>>())
        (
          family: entry['family'] as String,
          weight: font['weight'] as int? ?? 400,
          asset: font['asset'] as String,
        ),
  ];
}

/// Reads the advance width of [text] from the font file itself, so the
/// expected value does not depend on the text engine under test.
int advanceOf(ByteData font, String text) {
  final tables = <String, int>{};
  for (var i = 0; i < font.getUint16(4); i++) {
    final record = 12 + i * 16;
    final tag = String.fromCharCodes([
      for (var j = 0; j < 4; j++) font.getUint8(record + j),
    ]);
    tables[tag] = font.getUint32(record + 8);
  }
  final cmap = tables['cmap']!;
  int? format4;
  for (var i = 0; i < font.getUint16(cmap + 2); i++) {
    final offset = cmap + font.getUint32(cmap + 4 + i * 8 + 4);
    if (font.getUint16(offset) == 4) format4 = offset;
  }
  final sub = format4!;
  final segX2 = font.getUint16(sub + 6);
  int glyph(int code) {
    for (var s = 0; s < segX2; s += 2) {
      if (font.getUint16(sub + 14 + s) < code) continue;
      final start = font.getUint16(sub + 16 + segX2 + s);
      if (start > code) return 0;
      final delta = font.getUint16(sub + 16 + 2 * segX2 + s);
      final rangeAt = sub + 16 + 3 * segX2 + s;
      final range = font.getUint16(rangeAt);
      if (range == 0) return (code + delta) & 0xFFFF;
      final id = font.getUint16(rangeAt + range + 2 * (code - start));
      return id == 0 ? 0 : (id + delta) & 0xFFFF;
    }
    return 0;
  }

  final metrics = font.getUint16(tables['hhea']! + 34);
  var total = 0;
  for (final code in text.runes) {
    final id = glyph(code);
    expect(
      id,
      isNot(0),
      reason: 'missing glyph for U+${code.toRadixString(16)}',
    );
    final index = id < metrics ? id : metrics - 1;
    total += font.getUint16(tables['hmtx']! + index * 4);
  }
  return total;
}

double widthOf(String text, String family, FontWeight weight) {
  final painter = TextPainter(
    text: TextSpan(
      text: text,
      style: TextStyle(
        fontFamily: family,
        fontWeight: weight,
        fontSize: 1000,
        fontFeatures: const [FontFeature.disable('kern')],
      ),
    ),
    textDirection: TextDirection.ltr,
  )..layout();
  final width = painter.width;
  painter.dispose();
  return width;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // Letters without contextual shaping, so the widths can be summed.
  const samples = {
    'IBM Plex Sans': ['Regula', 'ğışİŞ', 'ộữằ', 'Цикл', 'κύκλος'],
    'IBM Plex Sans Arabic': ['د', 'ر'],
    'IBM Plex Sans Hebrew': ['מחזור'],
    'IBM Plex Sans Thai': ['รอบ'],
    'IBM Plex Sans Devanagari': ['चक'],
  };

  test(
    'the bundle holds 400, 500 and 600 of each family, nothing else',
    () async {
      final fonts = await bundledFonts();
      final weights = <String, Set<int>>{};
      for (final font in fonts) {
        weights.putIfAbsent(font.family, () => {}).add(font.weight);
      }
      expect(weights, {
        for (final family in samples.keys) family: {400, 500, 600},
      });
      expect({RegulaFonts.sans, ...RegulaFonts.fallback}, samples.keys.toSet());
      for (final font in fonts) {
        final data = await rootBundle.load(font.asset);
        expect(
          data.getUint32(0),
          0x00010000,
          reason: '${font.asset} is no TTF',
        );
      }
    },
  );

  test('text is drawn with the bundled files', () async {
    await loadAppFonts();
    for (final font in await bundledFonts()) {
      final data = await rootBundle.load(font.asset);
      final weight = FontWeight.values.firstWhere(
        (w) => w.value == font.weight,
      );
      for (final text in samples[font.family]!) {
        expect(
          widthOf(text, font.family, weight),
          closeTo(advanceOf(data, text), 1),
          reason: '${font.asset}: $text',
        );
      }
    }
  });

  test('other scripts fall back to the matching Plex family', () async {
    await loadAppFonts();
    for (final family in RegulaFonts.fallback) {
      for (final text in samples[family]!) {
        final painter = TextPainter(
          text: TextSpan(
            text: text,
            style: RegulaText.body.copyWith(fontSize: 1000),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        expect(
          painter.width,
          closeTo(widthOf(text, family, FontWeight.w400), 1),
          reason: '$family: $text',
        );
        painter.dispose();
      }
    }
  });

  test('no font is downloaded at run time', () {
    final pubspec = File('pubspec.lock').readAsStringSync();
    expect(pubspec, isNot(contains('google_fonts')));
  });
}
