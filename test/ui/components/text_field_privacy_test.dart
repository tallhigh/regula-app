import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:regula/ui/components/regula_text_field.dart';

import 'harness.dart';

void main() {
  for (final (name, obscureText, multiline) in [
    ('single line', false, false),
    ('note', false, true),
    ('password', true, false),
  ]) {
    testWidgets('$name: what the keyboard is told', (tester) async {
      final controller = TextEditingController();
      addTearDown(controller.dispose);
      await pumpComponent(
        tester,
        RegulaTextField(
          label: name,
          controller: controller,
          obscureText: obscureText,
          multiline: multiline,
        ),
      );
      await tester.showKeyboard(find.byType(TextField));

      // The configuration as it reaches the platform.
      final sent = tester.testTextInput.setClientArgs!;
      expect(sent['enableIMEPersonalizedLearning'], isFalse);
      expect(sent['obscureText'], obscureText);
      expect(sent['autocorrect'], !obscureText);
      expect(sent['enableSuggestions'], !obscureText);
      if (obscureText) {
        expect(
          sent['smartDashesType'],
          SmartDashesType.disabled.index.toString(),
        );
        expect(
          sent['smartQuotesType'],
          SmartQuotesType.disabled.index.toString(),
        );
      }
    });
  }

  testWidgets('search: what the keyboard is told', (tester) async {
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    await pumpComponent(
      tester,
      RegulaTextField.search(label: 'Etiket ara', controller: controller),
    );
    await tester.showKeyboard(find.byType(TextField));
    final sent = tester.testTextInput.setClientArgs!;
    expect(sent['enableIMEPersonalizedLearning'], isFalse);
    expect(sent['inputAction'], 'TextInputAction.search');
  });
}
