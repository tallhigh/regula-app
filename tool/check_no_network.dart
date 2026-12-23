/// `lib/` içinde ağa çıkan API kullanımını arar.
///
///     dart tool/check_no_network.dart [klasör]
///
/// Yorumlar ve düz metinler sayılmaz. Çıkış kodu: 0 temiz, 1 ağ kullanımı,
/// 2 taranacak dosya yok.
library;

import 'dart:io';

/// Kaynaktaki bir ihlal.
typedef Finding = ({int line, String what});

const _bannedImportPrefixes = <String>[
  'dart:_http',
  'dart:html',
  'package:http/',
  'package:http2/',
  'package:dio/',
  'package:dio_',
  'package:chopper/',
  'package:graphql',
  'package:grpc/',
  'package:web_socket',
  'package:socket_io',
  'package:webview_',
  'package:flutter_inappwebview',
  'package:desktop_webview',
];

final _bannedIdentifiers = RegExp(
  r'(?<![A-Za-z0-9_$])('
  'HttpClient|HttpServer|'
  'Socket|SecureSocket|ServerSocket|SecureServerSocket|'
  'RawSocket|RawSecureSocket|RawServerSocket|RawSecureServerSocket|'
  'RawDatagramSocket|WebSocket|'
  'NetworkImage|NetworkAssetBundle|'
  'WebView|WebViewWidget|WebViewController|InAppWebView|'
  r'Image\s*\.\s*network|FadeInImage\s*\.\s*(?:assetNetwork|memoryNetwork)'
  r')(?![A-Za-z0-9_$])',
);

/// [source] içindeki ağ kullanımlarını satır numarasıyla döndürür.
List<Finding> findNetworkUses(String source) {
  final (:code, :strings) = _Lexer(source).run();
  int lineOf(int offset) =>
      '\n'.allMatches(source.substring(0, offset)).length + 1;

  final findings = <Finding>[];
  final directive = RegExp(
    r'^[ \t]*(?:import|export)\b[^;]*;',
    multiLine: true,
  );
  for (final match in directive.allMatches(code)) {
    for (final s in strings) {
      if (s.offset < match.start || s.offset >= match.end) continue;
      if (_bannedImportPrefixes.any(s.value.startsWith)) {
        findings.add((line: lineOf(s.offset), what: "import '${s.value}'"));
      }
    }
  }
  for (final match in _bannedIdentifiers.allMatches(code)) {
    findings.add((line: lineOf(match.start), what: match[1]!));
  }
  return findings..sort((a, b) => a.line.compareTo(b.line));
}

/// Yorumları ve metin içeriklerini boşlukla değiştirir. `${...}` içindeki kod
/// korunur. Satır ve konum bilgisi bozulmaz.
class _Lexer {
  _Lexer(this.source) : out = source.split('');

  final String source;
  final List<String> out;
  final strings = <({int offset, String value})>[];
  int i = 0;

  ({String code, List<({int offset, String value})> strings}) run() {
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

void main(List<String> args) {
  final root = Directory(args.isEmpty ? 'lib' : args.first);
  final files = root.existsSync()
      ? (root
            .listSync(recursive: true)
            .whereType<File>()
            .where((f) => f.path.endsWith('.dart'))
            .toList()
          ..sort((a, b) => a.path.compareTo(b.path)))
      : <File>[];
  if (files.isEmpty) {
    stderr.writeln('HATA: ${root.path} içinde Dart dosyası yok.');
    exitCode = 2;
    return;
  }

  var count = 0;
  for (final file in files) {
    for (final finding in findNetworkUses(file.readAsStringSync())) {
      stderr.writeln('${file.path}:${finding.line}: ${finding.what}');
      count++;
    }
  }
  if (count > 0) {
    stderr.writeln('Ağ kullanımı bulundu: $count. Uygulama ağa çıkamaz.');
    exitCode = 1;
  } else {
    stdout.writeln('Ağ kullanımı yok (${files.length} dosya).');
  }
}
