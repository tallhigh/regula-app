import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../tool/banned_packages.dart';
import '../../tool/check_banned_packages.dart';

void main() {
  test('finds banned packages in pubspec.lock', () {
    const lock = '''
packages:
  firebase_analytics:
    dependency: "direct main"
    description:
      name: firebase_analytics
  go_router:
    dependency: "direct main"
sdks:
  dart: ">=3.0.0 <4.0.0"
''';
    expect(parsePubspecLock(lock), ['firebase_analytics', 'go_router']);
    expect(parsePubspecLock(lock).where(isBannedPub), ['firebase_analytics']);
  });

  test('finds banned pods, including transitive ones', () {
    const lock = '''
PODS:
  - Flutter (1.0.0)
  - "sqlite3 (3.0.0)":
    - sqlite3/common (= 3.0.0)
  - shared (1.0):
    - Firebase/Analytics (= 11.0)
  - Sentry/HybridSDK (8.0.0)

DEPENDENCIES:
  - Flutter (from `Flutter`)

SPEC CHECKSUMS:
  RevenueCat: abc
''';
    expect(parsePodfileLock(lock).where(isBannedPod), [
      'Firebase/Analytics',
      'Sentry/HybridSDK',
    ]);
  });

  test('finds banned Swift packages', () {
    const resolved = '''
{"pins": [
  {"identity": "a", "location": "https://github.com/getsentry/sentry-cocoa.git"},
  {"identity": "b", "location": "https://github.com/simolus3/CSQLite.git"}
], "version": 3}
''';
    expect(parsePackageResolved(resolved).where(isBannedSwiftLocation), [
      'https://github.com/getsentry/sentry-cocoa.git',
    ]);
  });

  test('finds banned libraries in a Gradle tree', () {
    const tree = r'''
releaseRuntimeClasspath - Runtime classpath of /release.
+--- io.flutter:flutter_embedding_release:1.0.0
|    \--- androidx.core:core:{strictly 1.13.1} (c)
+--- project :some_plugin
|    \--- com.google.android.gms:play-services-measurement-api:22.0.0
+--- com.example:wrapper:1.0 -> io.sentry:sentry-android:8.0.0
\--- com.google.android.datatransport:transport-runtime:3.0.0
''';
    expect(parseGradleTree(tree).where(isBannedMaven), [
      'com.google.android.gms:play-services-measurement-api',
      'io.sentry:sentry-android',
    ]);
  });

  test('allows what Play Billing brings', () {
    for (final coordinate in [
      'com.android.billingclient:billing',
      'com.google.android.datatransport:transport-backend-cct',
      'com.google.android.gms:play-services-base',
      'com.google.android.gms:play-services-location',
      'com.google.firebase:firebase-encoders',
      'com.google.firebase:firebase-encoders-json',
      'com.google.firebase:firebase-encoders-proto',
    ]) {
      expect(isBannedMaven(coordinate), isFalse, reason: coordinate);
    }
  });

  test('bans everything else from Firebase', () {
    const tree = '''
+--- com.google.firebase:firebase-encoders:17.0.0
+--- com.google.firebase:firebase-encoders-xyz:1.0.0
+--- com.google.firebase:firebase-encoders-json-extra:1.0.0
+--- com.google.firebase:firebase-analytics:22.0.0
+--- com.google.firebase:firebase-crashlytics:19.0.0
\\--- com.google.firebase.other:firebase-encoders:1.0.0
''';
    expect(parseGradleTree(tree).where(isBannedMaven), [
      'com.google.firebase:firebase-encoders-xyz',
      'com.google.firebase:firebase-encoders-json-extra',
      'com.google.firebase:firebase-analytics',
      'com.google.firebase:firebase-crashlytics',
      'com.google.firebase.other:firebase-encoders',
    ]);
  });

  test('docs/dependencies.md agrees with pubspec and the banned list', () {
    final documented = RegExp(r'^\| `([a-z0-9_]+)` \|', multiLine: true)
        .allMatches(File('docs/dependencies.md').readAsStringSync())
        .map((m) => m[1]!)
        .toSet();
    final direct = <String>{};
    var inDependencies = false;
    for (final line in File('pubspec.yaml').readAsLinesSync()) {
      if (line.isNotEmpty && !line.startsWith(' ')) {
        inDependencies =
            line.startsWith('dependencies:') ||
            line.startsWith('dev_dependencies:');
        continue;
      }
      final match = RegExp(r'^  ([a-z0-9_]+):').firstMatch(line);
      if (inDependencies && match != null) direct.add(match[1]!);
    }

    // `flutter` çerçevenin kendisidir, eklenen bir paket değildir.
    direct.remove('flutter');

    expect(direct.difference(documented), isEmpty, reason: 'belgesiz paket');
    expect(documented.where(isBannedPub), isEmpty, reason: 'yasak paket');
  });
}
