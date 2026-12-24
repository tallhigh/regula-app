import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:regula/app/error_upkeep.dart';
import 'package:regula/app/routes.dart';
import 'package:regula/domain/entitlement.dart';
import 'package:regula/features/settings/app_version.dart';
import 'package:regula/services/error_trace.dart';

import '../../services/session/support.dart' show otherPin, ownPin;
import '../../services/session/support.dart' as session;
import '../lock/support.dart' show LockSteps, startWithTwoPins;
import '../lock/support.dart' as lock;
import 'support.dart';

/// Hopefully in no text of the app.
const _word = 'Zyxwort';

void main() {
  /// An error whose message holds what the user wrote.
  void failWith(ErrorTrace trace, String word) => trace.note(
    StateError('INSERT INTO day_logs (note) VALUES ("note $word", 4)'),
    StackTrace.fromString(
      '#0 save (package:regula/features/log/log_changes.dart:48:3)',
    ),
  );

  testWidgets('nothing of a full diary is in the report', (tester) async {
    final trace = ErrorTrace();
    failWith(trace, _word);
    final outside = FakeOutside();
    final app = await pumpSettings(
      tester,
      prepare: (diary) => session.writeEverything(diary, _word),
      entitlement: Entitlement.pro,
      outside: outside,
      model: 'Pixel 9',
      trace: trace,
    );
    await openPath(tester, AppRoute.reportProblem.path);
    final shown = textsOn(tester).singleWhere((text) => text.contains(':48'));
    await app.press(tr.reportProblemOpen);
    final (subject, body) = outside.mails.single;

    // Sent exactly as shown, and exactly this.
    expect(body, shown);
    expect(body.split('\n'), [
      tr.reportVersion(appVersion),
      tr.reportBuild(appBuild),
      tr.reportPlatform('Android'),
      tr.reportModel('Pixel 9'),
      tr.reportTrace,
      'StateError',
      '  features/log/log_changes.dart:48',
    ]);
    for (final text in [subject, body]) {
      expect(text, isNot(contains(_word)));
      expect(text, isNot(contains('INSERT')));
      for (final label in await app.diary.readLabels()) {
        if (label.customName case final name?) {
          expect(text, isNot(contains(name)));
        }
      }
      for (final plan in [tr.settingsPlanPro, 'Pro']) {
        expect(text, isNot(contains(plan)));
      }
    }
  });

  testWidgets('the same words in both diaries, also after an error', (
    tester,
  ) async {
    final app = await startWithTwoPins(tester);
    final flutter = FlutterError.onError;
    final other = PlatformDispatcher.instance.onError;
    keepErrorTrace(app.container);
    FlutterError.onError = flutter;
    PlatformDispatcher.instance.onError = other;

    final seen = <List<String>>[];
    for (final (pin, word) in [
      (ownPin, _word),
      (otherPin, 'Other'),
      (ownPin, _word),
    ]) {
      await app.unlock(pin);
      if (seen.length < 2) {
        await app.io(() => session.writeEverything(app.diary, word));
      }
      await app.openSettings();
      await app.press(tr.screenReportProblem);
      await app.until(
        () => find.text(tr.reportProblemClosed).evaluate().isNotEmpty,
        'the report',
      );
      seen.add(lock.textsOn(tester));
      failWith(app.container.read(errorTraceProvider), word);
      expect(app.container.read(errorTraceProvider).lines, isNotEmpty);
      await app.lockNow();
    }
    expect(seen[0].join(), contains(tr.reportTraceNone));
    expect(seen[1], seen[0]);
    expect(seen[2], seen[0]);
  });

  testWidgets('without a mail app the button is off and says why', (
    tester,
  ) async {
    final app = await pumpSettings(tester);
    await app.press(tr.screenReportProblem);
    expect(find.text(tr.reportProblemClosed), findsOneWidget);
    expect(find.textContaining(tr.reportModelUnknown), findsOneWidget);
  });

  testWidgets('a mail app that does not open is told', (tester) async {
    final outside = FakeOutside()..opens = false;
    final app = await pumpSettings(tester, outside: outside);
    await app.press(tr.screenReportProblem);
    await app.press(tr.reportProblemOpen);
    expect(find.text(tr.reportProblemFailed), findsOneWidget);
  });

  test('the report cannot reach a diary, the lock or the plan', () {
    for (final file in [
      'lib/features/settings/problem_report.dart',
      'lib/services/error_trace.dart',
    ]) {
      final imports = [
        for (final line in File(file).readAsLinesSync())
          if (line.startsWith('import')) line.split("'")[1],
      ];
      expect(
        {...imports}.difference({
          'package:flutter/foundation.dart',
          'package:flutter_riverpod/flutter_riverpod.dart',
          'package:regula/features/settings/app_version.dart',
          'package:regula/l10n/generated/app_localizations.dart',
        }),
        isEmpty,
      );
    }
  });
}
