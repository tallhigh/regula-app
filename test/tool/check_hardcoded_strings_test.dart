import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../tool/check_hardcoded_strings.dart';

List<String> found(String source) => [
  for (final f in findHardcodedStrings(source)) f.what,
];

void main() {
  test('catches text given to a widget', () {
    for (final source in [
      "final a = Text('Merhaba');",
      "final a = const Text(\n  'Merhaba',\n  style: s,\n);",
      "final a = Text(key: k, 'Merhaba');",
      "final a = m.Text('Merhaba');",
      "final a = SelectableText('Merhaba');",
      "final a = TextSpan(text: 'Merhaba');",
      "final a = Tooltip(message: 'Merhaba');",
      "final a = Semantics(label: 'Merhaba');",
      "final a = Semantics(value: 'Merhaba');",
      "final a = Text(x, semanticsLabel: 'Merhaba');",
      "final a = InputDecoration(hintText: 'Merhaba');",
      "final a = IconButton(tooltip: 'Merhaba', onPressed: f);",
      "final a = RegulaCard(title: 'Merhaba');",
    ]) {
      expect(found(source), ["'Merhaba'"], reason: source);
    }
  });

  test('catches text inside an expression', () {
    expect(found("final a = Text(x ? 'Var' : 'Yok');"), ["'Var'", "'Yok'"]);
    expect(found("final a = B(label: x ? 'Var' : 'Yok');"), ["'Var'", "'Yok'"]);
    expect(found("final a = Text((x ?? 'Yok'));"), ["'Yok'"]);
    expect(found("final a = Text(['Var', n].join());"), ["'Var'"]);
    expect(found(r"final a = Text('${n} gün');"), ["'gün'"]);
    expect(found(r"final a = Text('${x ? 'Var' : ''}');"), ["'Var'"]);
    expect(found("final a = Text(switch (x) { 1 => 'Bir', _ => 'Yok' });"), [
      "'Bir'",
      "'Yok'",
    ]);
  });

  test('ignores text that does not reach the user', () {
    for (final source in [
      "const a = Key('Merhaba');",
      "final a = Text(l10n.title, key: const Key('title'));",
      "final a = GoRoute(path: '/ayarlar', name: 'ayarlar');",
      "const a = TextStyle(fontFamily: 'IBM Plex Sans');",
      "final a = Image.asset('assets/a.png');",
      "final a = FocusNode(debugLabel: 'arama');",
      "void f() => throw StateError('Merhaba');",
      "void f() { assert(x, 'Merhaba'); }",
      "void f() => debugPrint('Merhaba');",
      "import 'package:a/a.dart';",
      "const names = {'title': 'Merhaba'};",
      "final a = DropdownMenuItem(value: 'tr', child: b);",
      "final a = Text(map['title']!);",
      "final a = Text(format('yMMM'));",
      "final a = Text(x == 'tr' ? l10n.a : l10n.b);",
      "final a = Text(switch (x) { 'tr' => l10n.a, _ => l10n.b });",
      "// Text('Merhaba')\n/* Text('Merhaba') */",
    ]) {
      expect(found(source), isEmpty, reason: source);
    }
  });

  test('ignores text without letters', () {
    expect(found("final a = Text('—');"), isEmpty);
    expect(found(r"final a = Text('$n');"), isEmpty);
    expect(found(r"final a = Text('${n}/${m}');"), isEmpty);
  });

  test('reports the line number', () {
    expect(findHardcodedStrings("\n\nfinal a = Text('A');").single.line, 3);
  });

  test('catches case calls that ignore the language', () {
    expect(findBareCaseCalls('final a = b.toUpperCase();'), hasLength(1));
    expect(findBareCaseCalls('final a = b\n  .toLowerCase();').single.line, 2);
    expect(findBareCaseCalls('final a = b.toUpperCaseIn(l);'), isEmpty);
    expect(findBareCaseCalls('// b.toUpperCase()'), isEmpty);
  });

  test('only the component gallery may hold untranslated text', () {
    expect(untranslatedFiles.keys, ['lib/ui/gallery/component_gallery.dart']);
    final source = File(untranslatedFiles.keys.single).readAsStringSync();
    expect(findHardcodedStrings(source), isNotEmpty);
  });
}
