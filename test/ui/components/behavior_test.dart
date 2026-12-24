import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:regula/ui/components/duration_stepper.dart';
import 'package:regula/ui/components/flow_picker.dart';
import 'package:regula/ui/components/list_group.dart';
import 'package:regula/ui/components/mood_picker.dart';
import 'package:regula/ui/components/pain_scale.dart';
import 'package:regula/ui/components/regula_text_field.dart';
import 'package:regula/ui/components/segmented_control.dart';
import 'package:regula/ui/components/severity_chip.dart';

import 'harness.dart';

/// Taps [target] on a component that shows [value], returns the new value.
Future<Object?> _tapOn(
  WidgetTester tester,
  Finder target,
  Widget Function(ValueChanged<Object?> onChanged) build,
) async {
  Object? changed = 'untouched';
  await pumpComponent(tester, build((v) => changed = v));
  await tester.tap(target);
  return changed;
}

void main() {
  testWidgets('flow: select none, then clear it', (tester) async {
    final none = find.text('Yok');
    for (final (value, expected) in [(null, 0), (3, 0), (0, null)]) {
      expect(
        await _tapOn(
          tester,
          none,
          (f) => FlowPicker(value: value, onChanged: f),
        ),
        expected,
      );
    }
  });

  testWidgets('pain: select zero, then clear it', (tester) async {
    final zero = find.text('0');
    for (final (value, expected) in [(null, 0), (3, 0), (0, null)]) {
      expect(
        await _tapOn(
          tester,
          zero,
          (f) => PainScale(value: value, onChanged: f),
        ),
        expected,
      );
    }
  });

  testWidgets('mood: starts at 1, tapping again clears', (tester) async {
    final worst = find.text('Çok kötü');
    for (final (value, expected) in [(null, 1), (5, 1), (1, null)]) {
      expect(
        await _tapOn(
          tester,
          worst,
          (f) => MoodPicker(value: value, onChanged: f),
        ),
        expected,
      );
    }
  });

  testWidgets('severity: mild, moderate, strong, off', (tester) async {
    for (final (value, expected) in [(null, 1), (1, 2), (2, 3), (3, null)]) {
      expect(
        await _tapOn(
          tester,
          find.byType(SeverityChip),
          (f) => SeverityChip(label: 'Kramp', severity: value, onChanged: f),
        ),
        expected,
      );
    }
  });

  testWidgets('a symptom without a severity: on, off', (tester) async {
    for (final selected in [false, true]) {
      expect(
        await _tapOn(
          tester,
          find.byType(SeverityChip),
          (f) => SeverityChip.presence(
            label: 'Stres',
            selected: selected,
            onChanged: f,
          ),
        ),
        !selected,
      );
    }
  });

  testWidgets('duration: 15 minute steps between null and one day', (
    tester,
  ) async {
    final minus = find.bySemanticsLabel('15 dakika azalt');
    final plus = find.bySemanticsLabel('15 dakika artır');
    for (final (button, value, expected) in [
      (plus, null, 0),
      (plus, 0, 15),
      (plus, 50, 60),
      (plus, 1425, 1440),
      (plus, 1440, 'untouched'),
      (minus, 60, 45),
      (minus, 50, 45),
      (minus, 15, 0),
      (minus, 0, null),
      (minus, null, 'untouched'),
    ]) {
      expect(
        await _tapOn(
          tester,
          button,
          (f) => DurationStepper(
            semanticLabel: 'Uyku',
            minutes: value,
            onChanged: f,
          ),
        ),
        expected,
        reason: 'from $value',
      );
    }
  });

  testWidgets('duration: the first tap can start higher', (tester) async {
    expect(
      await _tapOn(
        tester,
        find.bySemanticsLabel('15 dakika artır'),
        (f) => DurationStepper(
          semanticLabel: 'Uyku',
          minutes: null,
          first: 420,
          onChanged: f,
        ),
      ),
      420,
    );
  });

  testWidgets('segmented control: the selected segment stays', (tester) async {
    for (final (label, expected) in [('6 ay', 6), ('12 ay', 'untouched')]) {
      expect(
        await _tapOn(
          tester,
          find.text(label),
          (f) => SegmentedControl<int>(
            semanticLabel: 'Süre',
            segments: const {6: '6 ay', 12: '12 ay'},
            value: 12,
            onChanged: f,
          ),
        ),
        expected,
      );
    }
  });

  testWidgets('text starts where the design has it', (tester) async {
    final controller = TextEditingController(text: 'Migren');
    addTearDown(controller.dispose);
    // The border and the padding in `design/html`.
    for (final (field, start) in [
      (RegulaTextField(label: 'Ad', controller: controller), 1.5 + 16),
      (RegulaTextField.search(label: 'Ara', controller: controller), 1.5 + 16),
      (
        RegulaTextField(label: 'Not', controller: controller, multiline: true),
        1.5 + 12,
      ),
    ]) {
      await pumpComponent(tester, field);
      expect(
        tester.getTopLeft(find.byType(EditableText)).dx -
            tester.getTopLeft(find.byType(TextField)).dx,
        start,
      );
    }
  });

  testWidgets('rows have room at the sides in a group, not in a card', (
    tester,
  ) async {
    const row = RegulaListRow(title: 'Magnezyum', value: 'Açık');
    for (final (group, room) in const [
      (RegulaListGroup(children: [row]), 16.0),
      (RegulaListGroup.inCard(children: [row]), 0.0),
    ]) {
      await pumpComponent(tester, group);
      final box = tester.getRect(find.byWidget(row));
      expect(tester.getTopLeft(find.text('Magnezyum')).dx - box.left, room);
      expect(box.right - tester.getTopRight(find.text('Açık')).dx, room);
    }
  });
}
