/// Kilit dosyalarında ve Gradle bağımlılık ağacında yasak SDK arar.
///
///     dart tool/check_banned_packages.dart [--gradle <ağaç.txt>]
///
/// `pubspec.lock` zorunludur. `Podfile.lock` ve `Package.resolved` varsa
/// taranır. Çıkış kodu: 0 temiz, 1 yasak paket, 2 girdi okunamadı.
library;

import 'dart:convert';
import 'dart:io';

import 'banned_packages.dart';

const _podLock = 'ios/Podfile.lock';
const _swiftResolved = [
  'ios/Runner.xcworkspace/xcshareddata/swiftpm/Package.resolved',
  'ios/Runner.xcodeproj/project.xcworkspace/xcshareddata/swiftpm/Package.resolved',
];

/// `pubspec.lock` içindeki paket adları.
List<String> parsePubspecLock(String content) {
  final names = <String>[];
  var inPackages = false;
  for (final line in const LineSplitter().convert(content)) {
    if (line.isNotEmpty && !line.startsWith(' ')) {
      inPackages = line.startsWith('packages:');
      continue;
    }
    final match = RegExp(r'^  "?([A-Za-z0-9_]+)"?:\s*$').firstMatch(line);
    if (inPackages && match != null) names.add(match[1]!);
  }
  return names;
}

/// `Podfile.lock` içindeki pod adları.
List<String> parsePodfileLock(String content) {
  final names = <String>{};
  var inSection = false;
  for (final line in const LineSplitter().convert(content)) {
    if (line.isNotEmpty && !line.startsWith(' ')) {
      inSection = line == 'PODS:' || line == 'DEPENDENCIES:';
      continue;
    }
    final match = RegExp(r'^\s+- "?([^\s"(:]+)').firstMatch(line);
    if (inSection && match != null) names.add(match[1]!);
  }
  return names.toList();
}

/// `Package.resolved` içindeki depo adresleri.
List<String> parsePackageResolved(String content) {
  final json = jsonDecode(content) as Map<String, Object?>;
  // Sürüm 1 `object.pins` ve `repositoryURL`, sonrakiler `pins` ve `location`.
  final root = (json['object'] as Map<String, Object?>?) ?? json;
  return [
    for (final pin in (root['pins']! as List).cast<Map<String, Object?>>())
      (pin['location'] ?? pin['repositoryURL'])! as String,
  ];
}

/// `gradlew dependencies` çıktısındaki `grup:artifact` değerleri. `->` ile
/// değiştirilen hedefler de sayılır.
Set<String> parseGradleTree(String content) {
  final line = RegExp(r'^[| ]*[+\\]--- (.*)$', multiLine: true);
  final coordinate = RegExp(
    r'([A-Za-z0-9_.\-]+\.[A-Za-z0-9_\-]+):([A-Za-z0-9_.\-]+)',
  );
  return {
    for (final match in line.allMatches(content))
      for (final c in coordinate.allMatches(match[1]!)) '${c[1]}:${c[2]}',
  };
}

void main(List<String> args) {
  final gradleFiles = <String>[];
  for (var i = 0; i < args.length; i++) {
    if (args[i] != '--gradle' || i + 1 >= args.length) {
      stderr.writeln('Kullanım: check_banned_packages.dart [--gradle <dosya>]');
      exitCode = 2;
      return;
    }
    gradleFiles.add(args[++i]);
  }

  final found = <String>[];
  var broken = false;

  void fail(String message) {
    stderr.writeln('HATA: $message');
    broken = true;
  }

  void scan(
    String path,
    Iterable<String> Function(String) parse,
    bool Function(String) banned, {
    bool mustHaveEntries = true,
  }) {
    final file = File(path);
    if (!file.existsSync()) return fail('$path yok.');
    final content = file.readAsStringSync();
    final entries = parse(content);
    if (mustHaveEntries && entries.isEmpty) {
      return fail('$path içinde hiç bağımlılık okunamadı.');
    }
    if (RegExp(r' FAILED$', multiLine: true).hasMatch(content)) {
      return fail('$path çözülemeyen bağımlılık içeriyor.');
    }
    stdout.writeln('Tarandı: $path (${entries.length} kayıt)');
    found.addAll(entries.where(banned).map((name) => '$path: $name'));
  }

  scan('pubspec.lock', parsePubspecLock, isBannedPub);
  if (File(_podLock).existsSync()) {
    scan(_podLock, parsePodfileLock, isBannedPod);
  } else {
    stdout.writeln('Atlandı: $_podLock yok.');
  }
  for (final path in _swiftResolved.where((p) => File(p).existsSync())) {
    scan(
      path,
      parsePackageResolved,
      isBannedSwiftLocation,
      mustHaveEntries: false,
    );
  }
  for (final path in gradleFiles) {
    scan(path, parseGradleTree, isBannedMaven);
  }

  if (found.isNotEmpty) {
    stderr.writeln('Yasak paket bulundu:');
    found.forEach(stderr.writeln);
    exitCode = 1;
  } else if (broken) {
    exitCode = 2;
  } else {
    stdout.writeln('Yasak paket yok.');
  }
}
