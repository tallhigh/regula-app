import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:regula/core/app_locales.dart';
import 'package:regula/l10n/generated/app_localizations.dart';
import 'package:regula/ui/theme/regula_theme.dart';

import 'golden.dart';
import 'pseudo_localizations.g.dart';

class _PseudoDelegate extends LocalizationsDelegate<AppLocalizations> {
  const _PseudoDelegate();

  @override
  bool isSupported(Locale locale) => true;

  @override
  Future<AppLocalizations> load(Locale locale) =>
      SynchronousFuture(PseudoLocalizations());

  @override
  bool shouldReload(_PseudoDelegate old) => false;
}

/// [screen] widget'ını yüzde 40 uzun sahte dille açar ve taşma olmadığını
/// doğrular. Nasıl kullanılacağı `docs/l10n.md` dosyasındadır.
///
/// Sağdan sola düzen için [locale] olarak `ar` ya da `he` ver.
Future<void> expectNoOverflow(
  WidgetTester tester,
  Widget screen, {
  Locale locale = AppLocales.fallback,
  Size size = goldenSize,
  double textScale = 1,
}) async {
  tester.view
    ..devicePixelRatio = 1
    ..physicalSize = size;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

  await tester.pumpWidget(
    MaterialApp(
      theme: RegulaTheme.light,
      locale: locale,
      supportedLocales: AppLocales.supported,
      // Aynı türden ilk delegate kazanır.
      localizationsDelegates: const [
        _PseudoDelegate(),
        ...AppLocalizations.localizationsDelegates,
      ],
      builder: (context, child) => Theme(
        data: RegulaTheme.localized(
          Theme.of(context),
          Localizations.localeOf(context),
        ),
        child: child!,
      ),
      home: screen,
    ),
  );
  await tester.pumpAndSettle();

  // Row ve Column taşması çerçeveden hata olarak gelir.
  expect(tester.takeException(), isNull);
  expect(clippedTexts(tester), isEmpty, reason: 'Kesilen metin var.');
}

/// Kutusuna sığmayan ya da satır sınırında kesilen metinler. Bunlar çerçevede
/// hata üretmez.
List<String> clippedTexts(WidgetTester tester) {
  const tolerance = 0.5;
  return [
    for (final paragraph
        in tester.allRenderObjects.whereType<RenderParagraph>())
      if (paragraph.didExceedMaxLines ||
          paragraph.textSize.width > paragraph.size.width + tolerance ||
          paragraph.textSize.height > paragraph.size.height + tolerance)
        paragraph.text.toPlainText(),
  ];
}
