import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:regula/l10n/generated/app_localizations.dart';
import 'package:regula/l10n/generated/app_localizations_en.dart';

import '../../tool/generate_pseudo_l10n.dart';
import 'golden.dart';
import 'overflow.dart';
import 'pseudo.dart';
import 'pseudo_localizations.g.dart';

/// Every message in every theme text style.
class _MessageSheet extends StatelessWidget {
  const _MessageSheet();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = Theme.of(context).textTheme;
    return Scaffold(
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final style in [
              t.displaySmall, t.headlineSmall, t.titleMedium, t.titleSmall, //
              t.bodyLarge, t.bodyMedium, t.bodySmall, t.labelMedium,
              t.labelSmall,
            ])
              Row(
                children: [
                  Expanded(child: Text(l10n.appTitle, style: style)),
                  Expanded(child: Text(l10n.dayCount(28), style: style)),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

class _Fixed extends StatelessWidget {
  const _Fixed({this.width, this.maxLines});

  final double? width;
  final int? maxLines;

  @override
  Widget build(BuildContext context) => Align(
    child: SizedBox(
      width: width,
      child: Text(
        AppLocalizations.of(context).dayCount(28),
        maxLines: maxLines,
        style: const TextStyle(fontSize: 16),
      ),
    ),
  );
}

/// `expectLater` cannot wrap a helper that pumps, so the failure is caught.
Future<String?> failureOf(Future<void> check) async {
  try {
    await check;
  } on TestFailure catch (failure) {
    return failure.message;
  }
  return null;
}

void main() {
  setUpAll(loadAppFonts);

  test('pseudo text is at least 40 percent longer', () {
    for (final text in ['a', 'Regula', 'Log period', 'Backup and restore']) {
      expect(
        pseudo(text).length,
        greaterThanOrEqualTo(text.length * 1.4),
        reason: text,
      );
    }
    expect(pseudo('28'), '28');
    expect(pseudo('28 days'), '28 daysda');
  });

  test('pseudo language wraps every English message', () {
    expect(PseudoLocalizations().appTitle, pseudo('Regula'));
    expect(PseudoLocalizations().dayCount(1), pseudo('1 day'));
    expect(
      File(pseudoOutput).readAsStringSync(),
      generatePseudoL10n(File(pseudoInput).readAsStringSync()),
      reason: 'Run: dart tool/generate_pseudo_l10n.dart',
    );
  });

  test('pseudo language is not part of the app', () {
    for (final file in Directory('lib').listSync(recursive: true)) {
      if (file is File && file.path.endsWith('.dart')) {
        expect(
          file.readAsStringSync().toLowerCase(),
          isNot(contains('pseudo')),
          reason: file.path,
        );
      }
    }
  });

  for (final locale in const [Locale('en'), Locale('ar'), Locale('he')]) {
    for (final scale in [1.0, 2.0]) {
      testWidgets('messages fit in every text style: $locale, x$scale', (
        tester,
      ) async {
        await expectNoOverflow(
          tester,
          const _MessageSheet(),
          locale: locale,
          textScale: scale,
        );
        expect(find.text(pseudo('Regula')), findsWidgets);
      });
    }
  }

  testWidgets('helper fails on a row that only fits in English', (
    tester,
  ) async {
    final painter = TextPainter(
      text: TextSpan(
        text: AppLocalizationsEn().dayCount(28),
        style: const TextStyle(fontSize: 16),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final width = painter.width + 4;
    painter.dispose();

    final failure = await failureOf(
      expectNoOverflow(tester, _Fixed(width: width, maxLines: 1)),
    );
    expect(failure, contains(pseudo('28 days')));
  });

  testWidgets('helper fails when a row overflows', (tester) async {
    final failure = await failureOf(
      expectNoOverflow(
        tester,
        const Row(children: [SizedBox(width: 391, height: 1)]),
      ),
    );
    expect(failure, contains('overflowed'));
  });
}
