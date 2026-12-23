import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'golden.dart';

void main() {
  testWidgets('golden device is 390x844 at 2x', (tester) async {
    useGoldenDevice(tester, brightness: Brightness.dark);
    late MediaQueryData media;
    await tester.pumpWidget(
      Builder(
        builder: (context) {
          media = MediaQuery.of(context);
          return const ColoredBox(color: Color(0xFF000000));
        },
      ),
    );

    expect(media.size, goldenSize);
    expect(media.devicePixelRatio, goldenPixelRatio);
    expect(media.platformBrightness, Brightness.dark);
    expect(tester.platformDispatcher.locale, const Locale('tr', 'TR'));

    final size = await tester.runAsync(() async {
      final image = await captureScreen(tester);
      final result = Size(image.width.toDouble(), image.height.toDouble());
      image.dispose();
      return result;
    });
    expect(size, const Size(780, 1688));
  });

  test('every family in the font manifest is loaded', () async {
    final families = await loadAppFonts();
    final declared = RegExp(
      r'^\s+- family:\s*(.+?)\s*$',
      multiLine: true,
    ).allMatches(File('pubspec.yaml').readAsStringSync()).map((m) => m[1]!);

    expect(families, containsAll(declared));
  });
}
