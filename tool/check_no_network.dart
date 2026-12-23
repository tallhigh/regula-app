/// `lib/` içinde ağa çıkan API kullanımını arar.
///
///     dart tool/check_no_network.dart [klasör]
///
/// Yorumlar ve düz metinler sayılmaz. Çıkış kodu: 0 temiz, 1 ağ kullanımı,
/// 2 taranacak dosya yok.
library;

import 'dart:io';

import 'dart_source.dart';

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
  final (:code, :strings) = lexDart(source);

  final findings = <Finding>[];
  final directive = RegExp(
    r'^[ \t]*(?:import|export)\b[^;]*;',
    multiLine: true,
  );
  for (final match in directive.allMatches(code)) {
    for (final s in strings) {
      if (s.offset < match.start || s.offset >= match.end) continue;
      if (_bannedImportPrefixes.any(s.value.startsWith)) {
        findings.add((
          line: lineOf(source, s.offset),
          what: "import '${s.value}'",
        ));
      }
    }
  }
  for (final match in _bannedIdentifiers.allMatches(code)) {
    findings.add((line: lineOf(source, match.start), what: match[1]!));
  }
  return findings..sort((a, b) => a.line.compareTo(b.line));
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
