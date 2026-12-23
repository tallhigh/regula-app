/// `lib/` içinde çeviri dosyasından gelmeyen kullanıcı metnini arar.
///
///     dart tool/check_hardcoded_strings.dart [klasör]
///
/// Widget'a verilen düz metni (`Text('...')`, `label: '...'`) ve arayüz
/// klasörlerinde yerel bilmeyen `toUpperCase()` / `toLowerCase()` çağrısını
/// bulur. [untranslatedFiles] içindeki dosyaların düz metni sayılmaz.
/// Çıkış kodu: 0 temiz, 1 ihlal var, 2 taranacak dosya yok.
library;

import 'dart:io';

import 'dart_source.dart';

/// Sırayla verilen metni ekrana yazan ya da okutan çağrılar.
const _textCallees = {
  'Text',
  'SelectableText',
  'AttributedString',
  'announce',
  'sendAnnouncement',
};

/// Metin taşıyan adlı parametreler.
final _textParameter = RegExp(
  r'^(?:label|text|title|subtitle|tooltip|hint|placeholder|description|'
  r'caption|heading|headline|body|semanticsValue|increasedValue|'
  r'decreasedValue|\w+(?:Label|Text|Title|Subtitle|Tooltip|Hint))$',
);

/// Adı metne benzeyen ama ekrana çıkmayanlar.
const _ignoredParameters = {'debugLabel'};

/// Yalnızca bu çağrılarda metin sayılan genel adlar.
const _textParameterOf = {
  'message': {'Tooltip'},
  'value': {'Semantics'},
};

/// Metni çevrilmeyen dosyalar ve nedeni. Kullanıcının gördüğü hiçbir dosya
/// buraya yazılmaz.
const untranslatedFiles = {
  'lib/ui/gallery/component_gallery.dart':
      'yalnızca geliştirme derlemesinde açılan bileşen galerisi',
};

final _letter = RegExp(r'\p{L}', unicode: true);

/// `'$ad'` içindeki değişken adı metin değildir.
final _simpleInterpolation = RegExp(r'\$[A-Za-z_]\w*');
final _callee = RegExp(r'([\w$]+)\s*(?:<[^()]*>)?\s*$');
final _argumentName = RegExp(r'^\s*(\w+)\s*:');
final _bareCase = RegExp(r'\.\s*(to(?:Upper|Lower)Case)\s*\(');
final _uiPath = RegExp(r'(?:^|/)(?:app|features|ui)/');

/// Widget'a verilen düz metinler.
List<Finding> findHardcodedStrings(String source) {
  final (:code, :strings) = lexDart(source);
  final sorted = [...strings]..sort((a, b) => a.offset.compareTo(b.offset));
  return [
    for (final s in sorted)
      if (_letter.hasMatch(s.value.replaceAll(_simpleInterpolation, '')) &&
          !_isCompared(code, s.offset) &&
          _reachesUser(code, s.offset))
        (line: lineOf(source, s.offset), what: "'${s.value.trim()}'"),
  ];
}

/// Yerel bilmeyen harf dönüşümleri.
List<Finding> findBareCaseCalls(String source) {
  final code = lexDart(source).code;
  return [
    for (final match in _bareCase.allMatches(code))
      (
        line: lineOf(source, match.start),
        what: '${match[1]}() yerine ${match[1]}In(locale)',
      ),
  ];
}

/// `x == 'a'` içindeki metin bir değerdir, ekrana çıkmaz.
bool _isCompared(String code, int offset) =>
    RegExp(r'[=!]=\s*r?$').hasMatch(code.substring(0, offset));

/// Metni saran çağrıları içten dışa gezer. Metnin doğrudan aktığı ilk çağrı
/// ya da parametre sonucu belirler.
bool _reachesUser(String code, int offset) {
  var position = offset;
  while (true) {
    final (:open, :argumentStart) = _enclosing(code, position);
    if (open < 0) return false;
    final before = code.substring(0, open);
    switch (code[open]) {
      case '(':
        final callee = _callee.firstMatch(before)?[1];
        final name = _argumentName.firstMatch(
          code.substring(argumentStart, offset),
        )?[1];
        if (name != null) {
          return !_ignoredParameters.contains(name) &&
              (_textParameter.hasMatch(name) ||
                  (_textParameterOf[name]?.contains(callee) ?? false));
        }
        if (callee != null) return _textCallees.contains(callee);
      // Yalnızca gruplama parantezi.
      case '[':
        // `map['a']` bir anahtardır, `['a', 'b']` bir listedir.
        if (RegExp(r'[\w)\]!?]\s*$').hasMatch(before)) return false;
      case '{':
        final isInterpolation = before.endsWith(r'$');
        final switchStart = _switchStart(before);
        if (!isInterpolation && switchStart == null) return false;
        // `'a' => x` içindeki metin desendir.
        if (switchStart != null &&
            !code.substring(argumentStart, offset).contains('=>')) {
          return false;
        }
        if (switchStart != null) {
          position = switchStart;
          continue;
        }
    }
    position = open;
  }
}

/// [before] bir `switch (...)` ile bitiyorsa `switch` sözcüğünün yeri.
int? _switchStart(String before) {
  final end = before.trimRight().length - 1;
  if (end < 0 || before[end] != ')') return null;
  final open = _enclosing(before, end).open;
  if (open < 0) return null;
  return RegExp(r'\bswitch\s*$').firstMatch(before.substring(0, open))?.start;
}

/// [offset] konumunu saran açık ayraç ve içinde bulunulan bağımsız değişkenin
/// başı. Ayraç yoksa ya da ifade biterse `open` -1 olur.
({int open, int argumentStart}) _enclosing(String code, int offset) {
  var depth = 0;
  int? argumentStart;
  for (var i = offset - 1; i >= 0; i--) {
    final c = code[i];
    if (')]}'.contains(c)) {
      depth++;
    } else if ('([{'.contains(c)) {
      if (depth == 0) return (open: i, argumentStart: argumentStart ?? i + 1);
      depth--;
    } else if (depth == 0) {
      if (c == ';') break;
      if (c == ',') argumentStart ??= i + 1;
    }
  }
  return (open: -1, argumentStart: 0);
}

void main(List<String> args) {
  final root = args.isEmpty ? 'lib' : args.first;
  final files = dartFilesIn(root);
  if (files.isEmpty) {
    stderr.writeln('HATA: $root içinde Dart dosyası yok.');
    exitCode = 2;
    return;
  }

  var count = 0;
  for (final file in files) {
    final source = file.readAsStringSync();
    final findings = [
      if (!untranslatedFiles.containsKey(file.path))
        ...findHardcodedStrings(source),
      if (_uiPath.hasMatch(file.path)) ...findBareCaseCalls(source),
    ];
    for (final finding in findings) {
      stderr.writeln('${file.path}:${finding.line}: ${finding.what}');
      count++;
    }
  }
  if (count > 0) {
    stderr.writeln(
      'Bulunan: $count. Metin ARB dosyasından gelir, docs/l10n.md.',
    );
    exitCode = 1;
  } else {
    stdout.writeln('Sabit metin yok (${files.length} dosya).');
  }
}
