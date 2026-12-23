import 'package:flutter_test/flutter_test.dart';

import '../../tool/check_no_network.dart';

List<String> found(String source) => [
  for (final f in findNetworkUses(source)) f.what,
];

void main() {
  test('catches dart:io network classes', () {
    for (final name in [
      'HttpClient',
      'Socket',
      'SecureSocket',
      'ServerSocket',
      'RawDatagramSocket',
      'WebSocket',
    ]) {
      expect(found('void f() { $name.toString(); }'), [name], reason: name);
    }
    expect(found("import 'dart:io' as io;\nfinal c = io.HttpClient();"), [
      'HttpClient',
    ]);
  });

  test('catches network and web view packages', () {
    for (final uri in [
      'package:http/http.dart',
      'package:dio/dio.dart',
      'package:web_socket_channel/io.dart',
      'package:webview_flutter/webview_flutter.dart',
      'package:flutter_inappwebview/flutter_inappwebview.dart',
    ]) {
      expect(found("import '$uri';"), ["import '$uri'"], reason: uri);
      expect(found('export "$uri" show X;'), ["import '$uri'"], reason: uri);
    }
    expect(
      found("import 'a.dart'\n    if (dart.library.io) 'package:dio/io.dart';"),
      ["import 'package:dio/io.dart'"],
    );
  });

  test('catches Flutter network loaders', () {
    expect(found("final a = Image.network('x');"), ['Image.network']);
    expect(found("const a = NetworkImage('x');"), ['NetworkImage']);
  });

  test('reports the line number', () {
    expect(findNetworkUses('\n\nfinal c = HttpClient();').single.line, 3);
  });

  test('catches code inside string interpolation', () {
    expect(found(r"final a = 'x ${HttpClient()} y';"), ['HttpClient']);
    expect(found(r"final a = '${{1: 2}} ${Socket}';"), ['Socket']);
  });

  test('ignores comments, strings and similar names', () {
    expect(
      found('// HttpClient\n/* Socket /* WebSocket */ Socket */'),
      isEmpty,
    );
    expect(found("final a = 'HttpClient';"), isEmpty);
    expect(
      found("final a = '''\nimport 'package:dio/dio.dart';\n''';"),
      isEmpty,
    );
    expect(
      found(r"final a = r'${Socket';  final b = 'it\'s Socket';"),
      isEmpty,
    );
    expect(found("import 'dart:io';\nfinal f = File('a');"), isEmpty);
    expect(found('final socketCount = MySocketLike();'), isEmpty);
    expect(found("import 'package:http_parser_x/a.dart';"), isEmpty);
  });

  test('resumes after comment markers inside strings', () {
    expect(found("final a = 'https://x'; final c = HttpClient();"), [
      'HttpClient',
    ]);
  });
}
