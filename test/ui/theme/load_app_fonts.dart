import 'dart:convert';

import 'package:flutter/services.dart';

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

/// Widget tests draw a placeholder font. This loads the bundled files, the
/// same ones the app reads, without a network.
Future<void> loadAppFonts() async {
  final loaders = <String, FontLoader>{};
  for (final font in await bundledFonts()) {
    loaders
        .putIfAbsent(font.family, () => FontLoader(font.family))
        .addFont(rootBundle.load(font.asset));
  }
  for (final loader in loaders.values) {
    await loader.load();
  }
}
