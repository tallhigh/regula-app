import 'dart:ui' show SemanticsRole, Tristate;

import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:regula/app/onboarding.dart';
import 'package:regula/app/routes.dart';
import 'package:regula/domain/day.dart';
import 'package:regula/features/backup/backup_screen.dart';
import 'package:regula/features/backup/csv_export_screen.dart';
import 'package:regula/features/backup/restore_screen.dart';
import 'package:regula/features/calendar/calendar_screen.dart';
import 'package:regula/features/guides/article_screen.dart';
import 'package:regula/features/guides/guides_screen.dart';
import 'package:regula/features/labels/labels_screen.dart';
import 'package:regula/features/lock/lock_screen.dart';
import 'package:regula/features/lock/waiting_screen.dart';
import 'package:regula/features/log/log_screen.dart';
import 'package:regula/features/onboarding/welcome_screen.dart';
import 'package:regula/features/patterns/patterns_screen.dart';
import 'package:regula/features/period/period_edit_screen.dart';
import 'package:regula/features/privacy/privacy_screen.dart';
import 'package:regula/features/settings/settings_screen.dart';
import 'package:regula/features/today/today_screen.dart';
import 'package:regula/services/session/session.dart';
import 'package:regula/ui/components/placeholder_screen.dart';
import 'package:regula/ui/components/regula_icon.dart';
import 'package:regula/ui/components/regula_icon_button.dart';
import 'package:regula/ui/components/regula_tab_bar.dart';
import 'package:regula/ui/gallery/component_gallery.dart';

import 'support.dart';

/// Every path in the table of [router], the debug gallery left out.
Set<String> _pathsIn(GoRouter router) {
  final paths = <String>{};
  void walk(List<RouteBase> routes, String above) {
    for (final route in routes) {
      var path = above;
      if (route is GoRoute) {
        path = route.path.startsWith('/')
            ? route.path
            : '${above == '/' ? '' : above}/${route.path}';
        paths.add(path);
      }
      walk(route.routes, path);
    }
  }

  walk(router.configuration.routes, '');
  return paths..remove(ComponentGallery.path);
}

Set<String> _listed({required bool welcome}) => {
  for (final route in AppRoute.values)
    if ((route.place == RoutePlace.welcome) == welcome) route.path,
};

final _anyScreen = find.byWidgetPredicate(
  (widget) =>
      widget is PlaceholderScreen ||
      widget is TodayScreen ||
      widget is LogScreen ||
      widget is PatternsScreen ||
      widget is BackupScreen ||
      widget is RestoreScreen ||
      widget is CsvExportScreen,
  skipOffstage: false,
);

void main() {
  group('the list of screens', () {
    testWidgets('is the whole route table', (tester) async {
      final app = await pumpNavigation(tester);
      expect(_pathsIn(app.router), {'/'}, reason: 'locked');
      app.session.open();
      await tester.pumpAndSettle();
      expect(_pathsIn(app.router), _listed(welcome: false));
    });

    testWidgets('is the whole table of the introduction', (tester) async {
      final app = await pumpNavigation(tester, onboardingDone: () => false);
      app.session.open();
      await tester.pumpAndSettle();
      expect(_pathsIn(app.router), _listed(welcome: true));
    });

    testWidgets('opens the right place for every path', (tester) async {
      final app = await pumpNavigation(tester);
      app.session.open();
      await tester.pumpAndSettle();
      for (final route in AppRoute.values) {
        if (route.place == RoutePlace.welcome) continue;
        await app.go(locationOf(route));
        expect(app.router.state.uri.path, locationOf(route));
        expect(app.router.state.fullPath, route.path);
        final covering = route.place == RoutePlace.covering;
        expect(
          find.byType(RegulaTabBar),
          covering ? findsNothing : findsOneWidget,
          reason: route.path,
        );
        expect(app.router.canPop(), route.parent != null, reason: route.path);
      }
      expect(tester.takeException(), isNull);
    });

    test('has typed locations', () {
      expect(AppRoute.logOf(Day(2026, 12, 23)), '/log/2026-12-23');
      expect(AppRoute.periodOf(7), '/period/7');
      expect(AppRoute.patternOf(2), '/patterns/2');
      expect(
        AppRoute.articleOf('irregular-cycles'),
        '/guides/irregular-cycles',
      );
    });

    testWidgets('passes the parameters on', (tester) async {
      final app = await pumpNavigation(tester);
      app.session.open();
      await tester.pumpAndSettle();
      await app.push(AppRoute.logOf(Day(2026, 12, 23)));
      expect(
        tester.widget<LogScreen>(find.byType(LogScreen)).day,
        Day(2026, 12, 23),
      );
      await app.push(AppRoute.periodOf(7));
      expect(
        tester.widget<PeriodEditScreen>(find.byType(PeriodEditScreen)).period,
        7,
      );
      await app.push(AppRoute.periodNew.path);
      expect(
        tester.widget<PeriodEditScreen>(find.byType(PeriodEditScreen)).period,
        isNull,
      );
      await app.go(AppRoute.articleOf('irregular-cycles'));
      expect(
        tester.widget<ArticleScreen>(find.byType(ArticleScreen)).article,
        'irregular-cycles',
      );
    });

    const unreadable = [
      '/log/2026-02-30',
      '/log/today',
      '/log/%E0%A4',
      '/period/x',
      '/patterns/x',
      '/guides/%ff',
      '/guides/%2F..%2F',
      '/guides/Irregular',
      '/guides/a.md',
      '/?x=%ff',
      '/#%ff',
      '/%ff',
      '/nowhere',
      '/welcome/lock',
    ];

    for (final (how, open)
        in <(String, Future<void> Function(TestApp, String))>[
          ('go', (app, path) => app.go(path)),
          ('push', (app, path) => app.push(path)),
          ('replace', (app, path) => app.replace(path)),
          ('push replacement', (app, path) => app.pushReplacement(path)),
          ('a link', (app, path) => app.link(path)),
        ]) {
      testWidgets('leads a path that cannot be read to Today: $how', (
        tester,
      ) async {
        final app = await pumpNavigation(tester);
        app.session.open();
        await tester.pumpAndSettle();
        for (final path in unreadable) {
          await app.tab(4);
          await app.push(AppRoute.privacy.path);
          expect(find.byType(PrivacyScreen), findsOneWidget);
          await open(app, path);
          expect(tester.takeException(), isNull, reason: path);
          expect(find.byType(TodayScreen), findsOneWidget, reason: path);
          expect(app.selectedTab, 0, reason: path);
          expect(app.router.canPop(), isFalse, reason: path);
          expect(find.byType(PrivacyScreen, skipOffstage: false), findsNothing);
        }
      });

      testWidgets('stays on the lock screen without an error: $how', (
        tester,
      ) async {
        final app = await pumpNavigation(tester);
        for (final path in unreadable) {
          await open(app, path);
          expect(tester.takeException(), isNull, reason: path);
          expect(find.byType(LockScreen), findsOneWidget, reason: path);
          expect(_anyScreen, findsNothing);
        }
      });
    }

    testWidgets('leads text that is no location to Today', (tester) async {
      final app = await pumpNavigation(tester);
      app.session.open();
      await tester.pumpAndSettle();
      for (final open in [app.go, app.push, app.link]) {
        await app.tab(4);
        await open('http://[');
        expect(tester.takeException(), isNull);
        expect(find.byType(TodayScreen), findsOneWidget);
        expect(app.router.canPop(), isFalse);
      }
    });
  });

  group('while no diary is open', () {
    for (final (state, screen) in const [
      (SessionLocked(), LockScreen),
      (SessionStarting(), WaitingScreen),
      (SessionErasing(), WaitingScreen),
      (SessionFailed(SessionProblem.storage), WaitingScreen),
    ]) {
      for (final onboardingDone in [true, false]) {
        testWidgets('every path ends at $screen: ${state.runtimeType}, '
            'introduction done: $onboardingDone', (tester) async {
          final app = await pumpNavigation(
            tester,
            onboardingDone: () => onboardingDone,
          );
          app.session.become(state);
          await tester.pumpAndSettle();
          for (final route in AppRoute.values) {
            final path = locationOf(route);
            for (final open in [app.go, app.push, app.link]) {
              await open(path);
              expect(find.byType(screen), findsOneWidget, reason: path);
              expect(_anyScreen, findsNothing, reason: path);
              expect(find.byType(RegulaTabBar), findsNothing);
            }
            await app.go('/');
          }
          expect(tester.takeException(), isNull);
        });
      }
    }

    testWidgets('a link is forgotten, opening shows Today', (tester) async {
      final app = await pumpNavigation(tester);
      await app.link('/log/2026-12-22');
      expect(find.byType(LockScreen), findsOneWidget);
      app.session.open();
      await tester.pumpAndSettle();
      expect(find.byType(TodayScreen), findsOneWidget);
      expect(app.router.canPop(), isFalse);
    });

    testWidgets('a link that started the app is forgotten too', (tester) async {
      tester.platformDispatcher.defaultRouteNameTestValue = '/log/2026-12-22';
      addTearDown(tester.platformDispatcher.clearDefaultRouteNameTestValue);
      final app = await pumpNavigation(tester);
      expect(find.byType(LockScreen), findsOneWidget);
      app.session.open();
      await tester.pumpAndSettle();
      expect(find.byType(TodayScreen), findsOneWidget);
      expect(_anyScreen, findsOneWidget);
    });

    testWidgets('no way back leads from the lock to a diary', (tester) async {
      final app = await pumpNavigation(tester);
      app.session.open();
      await tester.pumpAndSettle();
      await app.go(AppRoute.privacy.path);
      await app.push('/log/2026-12-22');
      app.session.lock();
      await tester.pumpAndSettle();

      expect(app.router.canPop(), isFalse);
      expect(await _predictiveBack(tester), isFalse);
      expect(find.byType(LockScreen), findsOneWidget);
      expect(await app.back(), isFalse, reason: 'leaves the app');
      expect(find.byType(LockScreen), findsOneWidget);
      expect(_anyScreen, findsNothing);
    }, variant: TargetPlatformVariant.only(TargetPlatform.android));
  });

  group('an open diary with a link', () {
    testWidgets('puts Today below a covering screen', (tester) async {
      final app = await pumpNavigation(tester);
      app.session.open();
      await tester.pumpAndSettle();
      await app.go(AppRoute.settings.path);
      await app.link('/log/2026-12-22');
      expect(find.byType(LogScreen), findsOneWidget);
      expect(await app.back(), isTrue);
      expect(find.byType(TodayScreen), findsOneWidget);
    });
  });

  group('the introduction', () {
    testWidgets('is the only thing to open until it is done', (tester) async {
      final app = await pumpNavigation(tester, onboardingDone: () => false);
      expect(find.byType(LockScreen), findsOneWidget, reason: 'lock first');
      app.session.open();
      await tester.pumpAndSettle();
      expect(find.byType(WelcomeScreen), findsOneWidget);
      for (final route in AppRoute.values) {
        await app.go(locationOf(route));
        final path = app.router.state.uri.path;
        if (route.place == RoutePlace.welcome) {
          expect(path, route.path);
        } else {
          expect(path, AppRoute.welcome.path, reason: route.path);
          expect(find.byType(WelcomeScreen), findsOneWidget);
        }
        expect(find.byType(RegulaTabBar), findsNothing);
      }
      expect(tester.takeException(), isNull);
    });

    testWidgets('gives way to Today without a way back', (tester) async {
      var done = false;
      final app = await pumpNavigation(tester, onboardingDone: () => done);
      app.session.open();
      await tester.pumpAndSettle();
      await app.go(AppRoute.welcomeLock.path);
      done = true;
      app.container.invalidate(onboardingDoneProvider);
      await tester.pumpAndSettle();
      expect(find.byType(TodayScreen), findsOneWidget);
      expect(_anyScreen, findsOneWidget);
      expect(app.router.canPop(), isFalse);
    });
  });

  group('locking and opening', () {
    for (final frame in [true, false]) {
      testWidgets('starts at Today with nothing left, '
          'frame in between: $frame', (tester) async {
        final app = await pumpNavigation(tester);
        app.session.open();
        await tester.pumpAndSettle();
        await app.tab(4);
        await app.tab(3);
        await app.push(AppRoute.articleOf('irregular-cycles'));
        await app.push('/log/2026-12-22');
        await app.push(AppRoute.labels.path);
        final shell = tester.state(
          find.byType(StatefulNavigationShell, skipOffstage: false),
        );

        app.session.lock();
        if (frame) {
          await tester.pumpAndSettle();
          expect(find.byType(LockScreen), findsOneWidget);
          expect(_anyScreen, findsNothing);
        }
        // Another diary.
        app.session.open();
        await tester.pump();
        expect(_anyScreen, findsOneWidget, reason: 'first frame');
        await tester.pumpAndSettle();
        expect(find.byType(TodayScreen), findsOneWidget);
        expect(app.selectedTab, 0);
        expect(app.router.canPop(), isFalse);
        expect(shell.mounted, isFalse);

        // The tabs have forgotten that they were open.
        expect(find.byType(SettingsScreen, skipOffstage: false), findsNothing);
        await app.tab(3);
        expect(find.byType(GuidesScreen), findsOneWidget);
        expect(find.byType(ArticleScreen, skipOffstage: false), findsNothing);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('builds providers of the diary from zero', (tester) async {
      final app = await pumpNavigation(
        tester,
        diaryRoutes: [
          GoRoute(path: '/', builder: (_, _) => const _CounterScreen()),
        ],
      );
      app.session.open();
      await tester.pumpAndSettle();
      expect(find.text('0'), findsOneWidget);
      await tester.tap(find.text('0'));
      await tester.pumpAndSettle();
      expect(find.text('1'), findsOneWidget);

      app.session.lock();
      await tester.pumpAndSettle();
      app.session.open();
      await tester.pumpAndSettle();
      expect(find.text('0'), findsOneWidget);
    });
  });

  group('tabs', () {
    testWidgets('keep their state and what they opened', (tester) async {
      final app = await pumpNavigation(tester);
      app.session.open();
      await tester.pumpAndSettle();
      await app.tab(4);
      final settings = tester.element(find.byType(SettingsScreen));
      // A page inside the tab, below the tab bar.
      // ignore: unawaited_futures
      Navigator.of(settings)
          .push(MaterialPageRoute<void>(builder: (_) => const Text('inside')));
      await tester.pumpAndSettle();
      await app.tab(1);
      expect(find.byType(CalendarScreen), findsOneWidget);
      expect(find.text('inside'), findsNothing);

      await app.tab(4);
      expect(find.text('inside'), findsOneWidget);
      expect(settings.mounted, isTrue);
      expect(app.router.canPop(), isTrue);
      expect(await app.back(), isTrue);
      expect(find.byType(SettingsScreen), findsOneWidget);
    });

    for (final cover in [
      '/log/2026-12-22',
      '/period/3',
      AppRoute.paywall.path,
      AppRoute.labels.path,
      AppRoute.report.path,
      AppRoute.patternOf(2),
      AppRoute.articleOf('irregular-cycles'),
      AppRoute.deleteAll.path,
    ]) {
      testWidgets('are still there after $cover', (tester) async {
        final app = await pumpNavigation(tester);
        app.session.open();
        await tester.pumpAndSettle();
        await app.tab(4);
        await app.push(AppRoute.privacy.path);
        expect(find.byType(RegulaTabBar), findsNothing);
        await app.push(cover);
        expect(find.byType(RegulaTabBar), findsNothing);
        // Its own back or close button. The record screen has others too.
        final isLog = find.byType(LogScreen).evaluate().isNotEmpty;
        await tester.tap(
          isLog
              ? find.byWidgetPredicate(
                  (widget) =>
                      widget is RegulaIconButton &&
                      widget.glyph == RegulaGlyph.close,
                )
              // Others can follow it.
              : find.byType(RegulaIconButton).first,
        );
        await tester.pumpAndSettle();
        expect(find.byType(PrivacyScreen), findsOneWidget);
        await tester.tap(find.byType(RegulaIconButton));
        await tester.pumpAndSettle();
        expect(find.byType(SettingsScreen), findsOneWidget);
        expect(app.selectedTab, 4);
        expect(app.router.canPop(), isFalse);
      });
    }
  });

  group('back on Android', () {
    final android = TargetPlatformVariant.only(TargetPlatform.android);

    testWidgets('every open screen, the tab, Today, out', (tester) async {
      final app = await pumpNavigation(tester);
      app.session.open();
      await tester.pumpAndSettle();
      await app.go(AppRoute.deleteAll.path);
      await app.push('/log/2026-12-22');
      await app.push(AppRoute.labels.path);
      expect(find.byType(LabelsScreen), findsOneWidget);

      expect(await app.back(), isTrue);
      expect(find.byType(LogScreen), findsOneWidget);
      expect(await app.back(), isTrue);
      expect(app.router.state.uri.path, AppRoute.deleteAll.path);
      expect(await app.back(), isTrue);
      expect(find.byType(PrivacyScreen), findsOneWidget);
      expect(await app.back(), isTrue);
      expect(find.byType(SettingsScreen), findsOneWidget);
      expect(app.selectedTab, 4);
      expect(await app.back(), isTrue);
      expect(find.byType(TodayScreen), findsOneWidget);
      expect(app.selectedTab, 0);
      expect(await app.back(), isFalse, reason: 'leaves the app');
    }, variant: android);

    testWidgets('tells the system who handles it', (tester) async {
      bool? handled;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'SystemNavigator.setFrameworkHandlesBack') {
            handled = call.arguments as bool;
          }
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );
      // Only sent while the app is in front.
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      final app = await pumpNavigation(tester);
      app.session.open();
      await tester.pumpAndSettle();
      await app.tab(4);
      expect(handled, isTrue, reason: 'Settings');
      await app.go(AppRoute.privacy.path);
      expect(handled, isTrue, reason: 'a screen of Settings');
      await app.go('/');
      expect(handled, isFalse, reason: 'Today');
      await app.push('/log/2026-12-22');
      expect(handled, isTrue, reason: 'a covering screen');
      app.session.lock();
      await tester.pumpAndSettle();
      expect(handled, isFalse, reason: 'locked');
    }, variant: android);

    testWidgets('the predictive gesture leaves a covering screen', (
      tester,
    ) async {
      final app = await pumpNavigation(tester);
      app.session.open();
      await tester.pumpAndSettle();
      await app.push('/log/2026-12-22');
      expect(await _predictiveBack(tester), isTrue);
      expect(find.byType(LogScreen), findsNothing);
      expect(find.byType(TodayScreen), findsOneWidget);
    }, variant: android);
  });

  testWidgets('the screen reader names tabs and buttons', (tester) async {
    tester.platformDispatcher.localesTestValue = const [Locale('tr')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    final app = await pumpNavigation(tester);
    app.session.open();
    await tester.pumpAndSettle();
    await app.tab(1);
    SemanticsData data(String label) => tester
        .getSemantics(
          find.descendant(
            of: find.byType(RegulaTabBar),
            matching: find.bySemanticsLabel(RegExp('^$label\n')),
          ),
        )
        .getSemanticsData();
    const names = ['Bugün', 'Takvim', 'Örüntüler', 'Rehber', 'Ayarlar'];
    final material = MaterialLocalizations.of(
      tester.element(find.byType(RegulaTabBar)),
    );
    for (final (index, name) in names.indexed) {
      final position = material.tabLabel(tabIndex: index + 1, tabCount: 5);
      expect(position, allOf(contains('${index + 1}'), contains('5')));
      expect(data(name).label, '$name\n$position');
      expect(data(name).role, SemanticsRole.tab);
      expect(
        data(name).flagsCollection.isSelected,
        name == 'Takvim' ? Tristate.isTrue : Tristate.isFalse,
        reason: name,
      );
      expect(data(name).hasAction(SemanticsAction.tap), isTrue);
    }
    await app.push('/period/3');
    expect(find.bySemanticsLabel('Geri'), findsOneWidget);
    await app.push('/log/2026-12-22');
    expect(find.bySemanticsLabel('Kapat'), findsOneWidget);
  });

  for (final language in ['ar', 'he']) {
    testWidgets('$language mirrors the tabs and the back button', (
      tester,
    ) async {
      tester.platformDispatcher.localesTestValue = [Locale(language)];
      addTearDown(tester.platformDispatcher.clearLocalesTestValue);
      final app = await pumpNavigation(tester);
      app.session.open();
      await tester.pumpAndSettle();
      final centers = [
        for (final tab in find.byType(RegulaTabButton).evaluate())
          tester.getCenter(find.byWidget(tab.widget)).dx,
      ];
      expect(centers, hasLength(5));
      expect(centers, [...centers]..sort((a, b) => b.compareTo(a)));

      await app.push('/period/3');
      final width = tester.getSize(find.byType(PeriodEditScreen)).width;
      expect(
        tester.getCenter(find.byType(RegulaIconButton)).dx,
        greaterThan(width / 2),
      );
    });
  }
}

/// The back gesture of Android 14. False if no screen takes it.
Future<bool> _predictiveBack(WidgetTester tester) async {
  Future<Object?> send(String method, [Object? arguments]) async {
    Object? answer;
    await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
      'flutter/backgesture',
      const StandardMethodCodec().encodeMethodCall(
        MethodCall(method, arguments),
      ),
      (reply) => answer = reply == null
          ? null
          : const StandardMethodCodec().decodeEnvelope(reply),
    );
    await tester.pump();
    return answer;
  }

  Map<String, Object> at(double x, double progress) => {
    'touchOffset': [x, 300.0],
    'progress': progress,
    'swipeEdge': 0,
  };
  final taken = await send('startBackGesture', at(5, 0));
  await send('updateBackGestureProgress', at(200, 0.5));
  await send('commitBackGesture');
  await tester.pumpAndSettle();
  return taken == true;
}

/// Something a screen keeps about the open diary.
class _Counter extends Notifier<int> {
  @override
  int build() {
    ref.watch(diaryProvider);
    return 0;
  }

  void add() => state++;
}

final _counter = NotifierProvider<_Counter, int>(
  _Counter.new,
  dependencies: [diaryProvider],
);

class _CounterScreen extends ConsumerWidget {
  const _CounterScreen();

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    body: TextButton(
      onPressed: ref.read(_counter.notifier).add,
      child: Text('${ref.watch(_counter)}'),
    ),
  );
}
