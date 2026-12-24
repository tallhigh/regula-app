import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:regula/app/routes.dart';
import 'package:regula/domain/entitlement.dart';
import 'package:regula/services/error_trace.dart';
import 'package:regula/services/notifications/notification_channel.dart';
import 'package:regula/services/notifications/reminders.dart';
import 'package:regula/services/outside.dart';

import '../../support/golden.dart';
import '../../support/overflow.dart';
import 'support.dart';

ErrorTrace _trace() => ErrorTrace()
  ..note(
    StateError('never shown'),
    StackTrace.fromString(
      '#0 _LogScreenState._save (package:regula/features/log/log_screen.dart:120:7)\n'
      '#1 saveLog (package:regula/features/log/log_changes.dart:48:3)',
    ),
  );

typedef _State = ({
  AppRoute? route,
  Entitlement entitlement,
  OutsideApps? outside,
  String? model,
  ErrorTrace? trace,
});

_State _state({
  AppRoute? route,
  Entitlement entitlement = Entitlement.free,
  OutsideApps? outside,
  String? model,
  ErrorTrace? trace,
}) => (
  route: route,
  entitlement: entitlement,
  outside: outside,
  model: model,
  trace: trace,
);

final _states = <String, _State>{
  // `Settings.png`, `Dark-Settings.png`.
  'main': _state(),
  // Not in the design.
  'plus': _state(entitlement: Entitlement.plus),
  'pro': _state(entitlement: Entitlement.pro, outside: FakeOutside()),
  'language': _state(route: AppRoute.language),
  'appearance': _state(route: AppRoute.appearance),
  'week_start': _state(route: AppRoute.weekStart),
  'reminder': _state(route: AppRoute.reminder),
  'topics': _state(route: AppRoute.trackedTopics),
  'sources': _state(route: AppRoute.sources),
  'privacy_policy': _state(route: AppRoute.privacyPolicy),
  'report': _state(route: AppRoute.reportProblem),
  'report_ready': _state(
    route: AppRoute.reportProblem,
    outside: FakeOutside(),
    model: 'iPhone17,1',
    trace: _trace(),
  ),
};

/// Long enough to scroll on a phone.
const _long = {'main', 'plus', 'pro', 'language', 'topics'};

void main() {
  setUpAll(loadAppFonts);

  // The design is drawn for iOS.
  final ios = TargetPlatformVariant.only(TargetPlatform.iOS);

  Future<void> expectGolden(WidgetTester tester, String name) async {
    expect(tester.takeException(), isNull);
    expect(clippedTexts(tester), isEmpty);
    await expectLater(
      captureScreen(tester),
      matchesGoldenFile('goldens/$name.png'),
    );
  }

  // The whole screen at once, as the design shows it.
  for (final brightness in Brightness.values) {
    testWidgets('design golden: ${brightness.name}', (tester) async {
      useDesignDevice(tester, brightness: brightness);
      tester.view.physicalSize = const Size(390, 1583) * goldenPixelRatio;
      await pumpSettings(tester);
      await expectGolden(tester, 'design_${brightness.name}');
    }, variant: ios);
  }

  for (final (variant, brightness, locale, scale, small) in [
    ('light', Brightness.light, const Locale('tr', 'TR'), 1.0, false),
    ('dark', Brightness.dark, const Locale('tr', 'TR'), 1.0, false),
    ('light_rtl', Brightness.light, const Locale('ar'), 1.0, false),
    ('light_text_200', Brightness.light, const Locale('tr', 'TR'), 2.0, false),
    ('small', Brightness.light, const Locale('tr', 'TR'), 1.0, true),
    ('small_text_200', Brightness.light, const Locale('tr', 'TR'), 2.0, true),
  ]) {
    for (final MapEntry(key: name, value: state) in _states.entries) {
      testWidgets('$name golden: $variant', (tester) async {
        useDesignDevice(
          tester,
          brightness: brightness,
          locale: locale,
          scale: scale,
        );
        if (small) {
          tester.view
            ..physicalSize = const Size(320, 568) * goldenPixelRatio
            ..padding = FakeViewPadding.zero;
        }
        await pumpSettings(
          tester,
          entitlement: state.entitlement,
          outside: state.outside,
          model: state.model,
          trace: state.trace,
        );
        if (state.route case final route?) await openPath(tester, route.path);
        await expectGolden(tester, '${name}_$variant');
        if (_long.contains(name) || scale == 2) {
          await tester.drag(
            find.byType(SingleChildScrollView).last,
            const Offset(0, -9000),
          );
          await tester.pumpAndSettle();
          await expectGolden(tester, '${name}_${variant}_end');
        }
      }, variant: ios);
    }
  }

  for (final brightness in Brightness.values) {
    testWidgets('problems golden: ${brightness.name}', (tester) async {
      useDesignDevice(tester, brightness: brightness);
      tester.view.physicalSize = const Size(390, 1700) * goldenPixelRatio;
      await pumpSettings(
        tester,
        reminder: const DailyReminder(
          on: true,
          access: NotificationAccess.refused,
        ),
        beforeOpening: (diary) => diary.topicsBroken = true,
      );
      expect(find.text(tr.loadFailed), findsOneWidget);
      expect(find.text(tr.settingsReminderBlocked), findsOneWidget);
      await expectGolden(tester, 'problems_${brightness.name}');
    }, variant: ios);
  }
}
