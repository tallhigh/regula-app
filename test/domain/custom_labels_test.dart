import 'package:flutter_test/flutter_test.dart';
import 'package:regula/domain/custom_labels.dart';
import 'package:regula/domain/records.dart';

void main() {
  test('white space is cleaned', () {
    expect(cleanLabelName('  Soğuk \n\t hava '), 'Soğuk hava');
    expect(cleanLabelName(' \n '), '');
  });

  test('invisible characters are removed everywhere in a name', () {
    for (final (name, code) in [
      ...[('null', 0), ('bell', 7), ('delete', 0x7F), ('next line', 0x85)],
      ...[('soft hyphen', 0xAD), ('byte order mark', 0xFEFF)],
      ...[('zero width space', 0x200B), ('non-joiner', 0x200C)],
      ...[('word joiner', 0x2060), ('grapheme joiner', 0x34F)],
      ...[('left-to-right mark', 0x200E), ('right-to-left mark', 0x200F)],
      ...[('embedding', 0x202A), ('override', 0x202E)],
      ...[('isolate start', 0x2066), ('isolate end', 0x2069)],
      ...[('arabic letter mark', 0x61C), ('hangul filler', 0x3164)],
      ...[('empty braille', 0x2800), ('tag', 0xE0041)],
    ]) {
      final c = String.fromCharCode(code);
      expect(cleanLabelName(c), '', reason: name);
      expect(cleanLabelName('$c a${c}b $c c$c'), 'ab c', reason: name);
    }
    // Nothing visible is left of these.
    for (final name in ['\u200D', ' \u200D\u200D ', '\uFE0F', '\u0301']) {
      expect(cleanLabelName(name), '');
    }
    // Half of an emoji cannot be stored.
    expect(cleanLabelName('a\uD83D'), 'a');
  });

  test('the joiner stays inside a name, for emoji and Indic text', () {
    const family = '👩\u200D👧';
    expect(cleanLabelName(' $family '), family);
    expect(cleanLabelName('❤\uFE0F gün'), '❤\uFE0F gün');
    expect(cleanLabelName('क्\u200Dष'), 'क्\u200Dष');
    expect(cleanLabelName('\u200Da \u200D b\u200D'), 'a b');
    // It does not make a second label with the same look.
    expect(isSameLabelName('ab', 'a\u200Db'), isTrue);
    expect(isSameLabelName('❤', '❤\uFE0F'), isTrue);
  });

  // Dart has no Unicode normalization of its own. See docs/labels.md.
  test('known limit: composed and decomposed letters are different', () {
    expect(isSameLabelName('é', 'e\u0301'), isFalse);
    expect(isSameLabelName('Şişkinlik', 'S\u0327is\u0327kinlik'), isFalse);
  });

  // The visible character needs the package `characters`.
  test('known limit: a joined emoji counts with all its parts', () {
    expect(labelNameProblem('👩\u200D👧' * 10), isNull);
    expect(labelNameProblem('👩\u200D👧' * 11), LabelNameProblem.tooLong);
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

  test('a search knows both kinds of I', () {
    bool finds(String name, String query, {bool turkishOnly = true}) =>
        labelNameContains(name, query, turkishOnly: turkishOnly);
    for (final only in [true, false]) {
      for (final (name, query) in [
        ('Işığa duyarlılık', 'IŞIĞA'),
        ('IŞIK', 'ışı'),
        ('İshal', 'ishal'),
        ('ishal', 'İSHAL'),
        ('Baş ağrısı', ' AĞRISI '),
        ('Baş ağrısı', ''),
      ]) {
        expect(finds(name, query, turkishOnly: only), isTrue, reason: query);
      }
      expect(finds('ılık', 'ilik', turkishOnly: only), isFalse);
    }
    expect(finds('ilik', 'ILIK'), isFalse);
    expect(finds('ılık', 'İLİK'), isFalse);
    expect(finds('Migraine', 'MIGRAINE', turkishOnly: false), isTrue);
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
