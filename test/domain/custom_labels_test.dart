import 'package:flutter_test/flutter_test.dart';
import 'package:regula/domain/custom_labels.dart';
import 'package:regula/domain/records.dart';

void main() {
  test('white space is cleaned', () {
    expect(cleanLabelName('  Soğuk \n\t hava '), 'Soğuk hava');
    expect(cleanLabelName(' \n '), '');
  });

  test('a name has 1 to 30 characters', () {
    expect(labelNameProblem(''), LabelNameProblem.empty);
    expect(labelNameProblem('a'), isNull);
    expect(labelNameProblem('ğ' * 30), isNull);
    expect(labelNameProblem('ğ' * 31), LabelNameProblem.tooLong);
    // Two UTF-16 units each.
    expect(labelNameProblem('😀' * 30), isNull);
  });

  test('names are compared without case, with both kinds of I', () {
    for (final (a, b) in [
      ('Ofis günü', 'OFİS GÜNÜ'),
      ('Office', 'OFFICE'),
      ('Işık', 'ışık'),
      ('IŞIK', 'ışık'),
      ('Migraine', 'MIGRAINE'),
    ]) {
      expect(isSameLabelName(a, b), isTrue, reason: '$a $b');
      expect(isSameLabelName(b, a), isTrue, reason: '$b $a');
    }
    expect(isSameLabelName('ılık', 'ilik'), isFalse);
    expect(isSameLabelName('Ofis', 'Ofis günü'), isFalse);
  });

  test('no result shows the name as text', () {
    const label = Label(
      id: 1,
      key: null,
      customName: 'secret',
      group: 'custom',
      kind: LabelKind.presence,
      enabled: true,
      position: 0,
    );
    expect('$label', isNot(contains('secret')));
    expect('${const CustomLabelSaved(label)}', isNot(contains('secret')));
  });
}
