import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:regula/ui/components/message_bar.dart';
import 'package:regula/ui/components/question_sheet.dart';

import '../../support/golden.dart';
import '../../support/overflow.dart';
import 'harness.dart';

void main() {
  setUpAll(loadAppFonts);

  testWidgets('a message is read out and has one action', (tester) async {
    final semantics = tester.ensureSemantics();
    var pressed = 0;
    await pumpComponent(
      tester,
      RegulaMessageBar(
        message: 'Silindi',
        actionLabel: 'Geri al',
        onAction: () => pressed++,
      ),
    );
    final data = tester
        .getSemantics(find.bySemanticsLabel('Silindi'))
        .getSemanticsData();
    expect(data.flagsCollection.isLiveRegion, isTrue);
    await tester.tap(find.text('Geri al'));
    expect(pressed, 1);
    expect(clippedTexts(tester), isEmpty);
    semantics.dispose();
  });

  testWidgets('a question gives the answer, or null without one', (
    tester,
  ) async {
    final answers = <int?>[];
    await pumpComponent(
      tester,
      Builder(
        builder: (context) => TextButton(
          onPressed: () async => answers.add(
            await askQuestion(
              context,
              title: 'Soru',
              body: 'Metin',
              answers: const [('Bir', 1), ('Iki', 2)],
              cancel: 'Kapat',
            ),
          ),
          child: const Text('Sor'),
        ),
      ),
    );
    for (final name in ['Iki', 'Kapat']) {
      await tester.tap(find.text('Sor'));
      await tester.pumpAndSettle();
      // The second tap comes while the sheet closes.
      final place = tester.getCenter(find.text(name));
      await tester.tapAt(place);
      await tester.tapAt(place);
      await tester.pumpAndSettle();
      expect(find.text('Soru'), findsNothing);
      expect(find.text('Sor'), findsOneWidget);
    }
    expect(answers, [2, null]);
  });
}
