import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Altın görüntülerin mantıksal cihaz boyutu (tasarım ölçüsü).
const goldenSize = Size(390, 844);

/// Altın görüntülerin piksel oranı.
const goldenPixelRatio = 2.0;

/// Test görünümünü sabit cihaza, yerele, yazı ölçeğine ve temaya ayarlar.
/// Test bitince hepsi geri alınır.
void useGoldenDevice(
  WidgetTester tester, {
  Brightness brightness = Brightness.light,
  Locale locale = const Locale('tr', 'TR'),
}) {
  tester.view
    ..devicePixelRatio = goldenPixelRatio
    ..physicalSize = goldenSize * goldenPixelRatio;
  tester.platformDispatcher
    ..localeTestValue = locale
    ..localesTestValue = [locale]
    ..textScaleFactorTestValue = 1
    ..platformBrightnessTestValue = brightness;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearAllTestValues);
}

/// `pubspec.yaml` içinde bildirilen gömülü yazı tiplerini yükler ve yüklenen
/// aile adlarını döndürür. Yeni yazı tipi için burada değişiklik gerekmez.
///
/// Ailesi bildirilmemiş metin Flutter'ın kare kutulu test yazı tipiyle çizilir.
Future<List<String>> loadAppFonts() async {
  TestWidgetsFlutterBinding.ensureInitialized();
  final manifest = jsonDecode(
    await rootBundle.loadString('FontManifest.json'),
  ) as List<Object?>;
  final families = <String>[];
  for (final entry in manifest.cast<Map<String, Object?>>()) {
    final family = entry['family']! as String;
    final loader = FontLoader(family);
    for (final font in (entry['fonts']! as List).cast<Map<String, Object?>>()) {
      loader.addFont(rootBundle.load(font['asset']! as String));
    }
    await loader.load();
    families.add(family);
  }
  return families;
}

/// Ekranın tamamını 2x çözünürlükte (780x1688) yakalar.
///
/// `matchesGoldenFile(finder)` bir `RepaintBoundary` üzerinden 1x yakaladığı
/// için kullanılmaz:
///
///     await expectLater(captureScreen(tester), matchesGoldenFile('a.png'));
Future<ui.Image> captureScreen(WidgetTester tester) {
  final view = tester.binding.renderViews.single;
  // Testte görünümün katmanı yalnızca debugLayer üzerinden okunur.
  final layer = view.debugLayer! as OffsetLayer;
  return layer.toImage(view.paintBounds);
}
