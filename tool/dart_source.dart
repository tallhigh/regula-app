/// `tool/` denetimlerinin ortak Dart kaynağı okuyucusu.
library;

import 'dart:io';

/// Kaynaktaki bir ihlal.
typedef Finding = ({int line, String what});

/// Yorumsuz kod ve metin değerleri. `offset` açılış tırnağının yeridir.
typedef LexedSource = ({
  String code,
  List<({int offset, String value})> strings,
});

/// Yorumları ve metin içeriklerini boşlukla değiştirir. `${...}` içindeki kod
/// korunur. Satır ve konum bilgisi bozulmaz.
LexedSource lexDart(String source) => _Lexer(source).run();

int lineOf(String source, int offset) =>
    '\n'.allMatches(source.substring(0, offset)).length + 1;

/// [root] altındaki Dart dosyaları, ada göre sıralı.
List<File> dartFilesIn(String root) {
  final directory = Directory(root);
  if (!directory.existsSync()) return [];
  return directory
      .listSync(recursive: true)
      .whereType<File>()
      .where((f) => f.path.endsWith('.dart'))
      .toList()
    ..sort((a, b) => a.path.compareTo(b.path));
}

class _Lexer {
  _Lexer(this.source) : out = source.split('');

  final String source;
  final List<String> out;
  final strings = <({int offset, String value})>[];
  int i = 0;

  LexedSource run() {
    _code(inInterpolation: false);
    return (code: out.join(), strings: strings);
  }

  bool _at(String s) => source.startsWith(s, i);

  void _blank(int count) {
    for (var n = 0; n < count && i < source.length; n++, i++) {
      if (source[i] != '\n') out[i] = ' ';
    }
  }

  void _code({required bool inInterpolation}) {
    var depth = 0;
    while (i < source.length) {
      final c = source[i];
      if (_at('//')) {
        while (i < source.length && source[i] != '\n') {
          _blank(1);
        }
      } else if (_at('/*')) {
        _blockComment();
      } else if (c == "'" || c == '"') {
        _string(raw: i > 0 && source[i - 1] == 'r');
      } else {
        if (c == '{') depth++;
        if (c == '}') {
          if (inInterpolation && depth == 0) return;
          depth--;
        }
        i++;
      }
    }
  }

  void _blockComment() {
    var depth = 0;
    do {
      if (_at('/*')) {
        depth++;
        _blank(2);
      } else if (_at('*/')) {
        depth--;
        _blank(2);
      } else {
        _blank(1);
      }
    } while (depth > 0 && i < source.length);
  }

  void _string({required bool raw}) {
    final start = i;
    final triple = source[i] * 3;
    final quote = _at(triple) ? triple : source[i];
    i += quote.length;
    final value = StringBuffer();
    while (i < source.length && !_at(quote)) {
      if (!raw && source[i] == r'\') {
        _blank(2);
      } else if (!raw && _at(r'${')) {
        i += 2;
        _code(inInterpolation: true);
        i++;
      } else {
        value.write(source[i]);
        _blank(1);
      }
    }
    i += quote.length;
    strings.add((offset: start, value: value.toString()));
  }
}
