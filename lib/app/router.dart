import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:regula/app/fresh_screens.dart';
import 'package:regula/app/main_shell.dart';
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
import 'package:regula/features/lock/app_lock_screen.dart';
import 'package:regula/features/lock/lock_screen.dart';
import 'package:regula/features/lock/other_pin_screen.dart';
import 'package:regula/features/lock/waiting_screen.dart';
import 'package:regula/features/log/log_screen.dart';
import 'package:regula/features/onboarding/welcome_last_period_screen.dart';
import 'package:regula/features/onboarding/welcome_lock_screen.dart';
import 'package:regula/features/onboarding/welcome_screen.dart';
import 'package:regula/features/onboarding/welcome_steps.dart';
import 'package:regula/features/onboarding/welcome_topics_screen.dart';
import 'package:regula/features/patterns/pattern_detail_screen.dart';
import 'package:regula/features/patterns/patterns_screen.dart';
import 'package:regula/features/paywall/paywall_screen.dart';
import 'package:regula/features/period/period_edit_screen.dart';
import 'package:regula/features/privacy/auto_delete_screen.dart';
import 'package:regula/features/privacy/delete_all_screen.dart';
import 'package:regula/features/privacy/diary_now_empty.dart';
import 'package:regula/features/privacy/lock_timeout_screen.dart';
import 'package:regula/features/privacy/privacy_screen.dart';
import 'package:regula/features/report/report_preview_screen.dart';
import 'package:regula/features/report/report_screen.dart';
import 'package:regula/features/settings/appearance_screen.dart';
import 'package:regula/features/settings/language_screen.dart';
import 'package:regula/features/settings/privacy_policy_screen.dart';
import 'package:regula/features/settings/reminder_screen.dart';
import 'package:regula/features/settings/report_problem_screen.dart';
import 'package:regula/features/settings/settings_screen.dart';
import 'package:regula/features/settings/sources_screen.dart';
import 'package:regula/features/settings/terms_screen.dart';
import 'package:regula/features/settings/tracked_topics_screen.dart';
import 'package:regula/features/settings/week_start_screen.dart';
import 'package:regula/features/today/today_screen.dart';
import 'package:regula/services/onboarding/onboarding_store.dart';
import 'package:regula/services/session/session.dart';
import 'package:regula/ui/gallery/component_gallery.dart';

/// The open diary, and whether the lock screen is shown.
final _openingProvider = Provider<(Object?, bool)>(
  (ref) => ref.watch(
    sessionProvider.select(
      (s) => (s is SessionOpen ? s.diary : null, s is SessionLocked),
    ),
  ),
);

/// The navigator above the tabs, a new one for every opening, every lock and
/// after a restore.
///
/// Everything with a [GlobalKey] depends on it, also the tabs. With an old key
/// Flutter would move the old screens into the new tree.
final _rootKeyProvider = Provider<GlobalKey<NavigatorState>>((ref) {
  ref
    ..watch(_openingProvider)
    ..watch(freshScreensProvider);
  return GlobalKey<NavigatorState>();
});

/// All screens that show the open diary. The first one has the path `/`.
final diaryRoutesProvider = Provider<List<RouteBase>>((ref) {
  final root = ref.watch(_rootKeyProvider);
  return [
    StatefulShellRoute.indexedStack(
      builder: (context, state, shell) =>
          DiaryNowEmpty(child: MainShell(shell: shell)),
      branches: [
        for (final tab in AppRoute.values)
          if (tab.place == RoutePlace.tab)
            StatefulShellBranch(routes: [_route(tab, root)]),
      ],
    ),
  ];
});

/// The introduction. It needs an open diary, so the lock comes first.
final welcomeRoutesProvider = Provider<List<RouteBase>>(
  (ref) => [_route(AppRoute.welcome, ref.watch(_rootKeyProvider))],
);

/// While the app starts, erases or has failed to start.
final waitingRoutesProvider = Provider<List<RouteBase>>(
  (ref) => [
    GoRoute(path: '/', builder: (context, state) => const WaitingScreen()),
  ],
);

final lockedRoutesProvider = Provider<List<RouteBase>>(
  (ref) => [
    GoRoute(path: '/', builder: (context, state) => const LockScreen()),
  ],
);

/// A new router for every opening and every lock.
///
/// While no diary is open its screens are not in the route table at all, so no
/// link can lead to one. The new navigator starts without the old back stack,
/// dialogs, sheets and unsaved text. A link that came while locked is not kept.
final routerProvider = Provider<GoRouter>((ref) {
  final (diary, locked) = ref.watch(_openingProvider);
  // Listened to all the time, because it has to notice a lock. Only an open
  // diary needs a new router for it.
  ref.listen(onboardingDoneProvider, (_, _) {});
  final done = diary == null ? true : ref.watch(onboardingDoneProvider);
  final welcome = done == false;
  final routes = welcome
      ? welcomeRoutesProvider
      : diary != null && done != null
      ? diaryRoutesProvider
      : locked
      ? lockedRoutesProvider
      : waitingRoutesProvider;
  final home = welcome ? AppRoute.welcome.path : '/';
  final router = _Router(
    home: home,
    // Read once: the steps open each other without a new router.
    start: welcome ? welcomeRouteOf(ref.read(onboardingProvider)).path : home,
    navigatorKey: ref.watch(_rootKeyProvider),
    routes: [
      ...ref.watch(routes),
      // The constant removes the route and the gallery from other builds.
      if (kDebugMode)
        GoRoute(
          path: ComponentGallery.path,
          builder: (context, state) => const ComponentGallery(),
        ),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});

/// Whether every `%` in [uri] stands for readable text.
bool canDecode(Uri uri) {
  try {
    Uri.decodeComponent('$uri');
    return true;
  } on FormatException {
    return false;
  } on ArgumentError {
    return false;
  }
}

/// Goes to [home] instead of a location that leads nowhere or cannot be read.
///
/// [GoRouter] would throw for some of them. A push would put its replacement on
/// top of the open screens, so it is turned into [go] and leaves nothing below.
class _Router extends GoRouter {
  _Router({
    required this.home,
    required String start,
    required super.navigatorKey,
    required List<RouteBase> routes,
  }) : super.routingConfig(
         routingConfig: ValueNotifier(RoutingConfig(routes: routes)),
         initialLocation: start,
         // Otherwise a link that started the app would come back on every
         // opening.
         overridePlatformDefaultLocation: true,
         // Paths hold days, they must not be written to the log.
         debugLogDiagnostics: false,
         onException: (context, state, router) => router.go(home),
       );

  /// The first screen of this table.
  final String home;

  bool _leadsSomewhere(String location) {
    final uri = Uri.tryParse(location);
    if (uri == null || !canDecode(uri)) return false;
    final found = configuration.findMatch(uri);
    if (found.isError) return false;
    for (final route in AppRoute.values) {
      if (route.path == found.fullPath) {
        return _screen(route, found.pathParameters) != null;
      }
    }
    return true;
  }

  @override
  void go(String location, {Object? extra}) =>
      super.go(_leadsSomewhere(location) ? location : home, extra: extra);

  @override
  Future<T?> push<T extends Object?>(String location, {Object? extra}) =>
      _open(location, () => super.push<T>(location, extra: extra));

  @override
  Future<T?> pushReplacement<T extends Object?>(
    String location, {
    Object? extra,
  }) => _open(location, () => super.pushReplacement<T>(location, extra: extra));

  @override
  Future<T?> replace<T>(String location, {Object? extra}) =>
      _open(location, () => super.replace<T>(location, extra: extra));

  Future<T?> _open<T>(String location, Future<T?> Function() open) {
    if (_leadsSomewhere(location)) return open();
    go(home);
    return Future.value();
  }
}

/// [route] with every screen that lies on it.
GoRoute _route(AppRoute route, GlobalKey<NavigatorState> root) => GoRoute(
  path: route.segment,
  parentNavigatorKey: route.place == RoutePlace.covering ? root : null,
  redirect: (context, state) =>
      _screen(route, state.pathParameters) == null ? AppRoute.today.path : null,
  builder: (context, state) => _screen(route, state.pathParameters)!,
  routes: [
    for (final child in AppRoute.values)
      if (child.parent == route) _route(child, root),
  ],
);

/// Null if a parameter in the path cannot be read.
Widget? _screen(AppRoute route, Map<String, String> parameters) {
  switch (route) {
    case AppRoute.log:
      final day = _day(parameters['day']!);
      return day == null ? null : LogScreen(day: day);
    case AppRoute.periodEdit:
      final period = int.tryParse(parameters['period']!);
      return period == null ? null : PeriodEditScreen(period: period);
    case AppRoute.patternDetail:
      final pattern = int.tryParse(parameters['pattern']!);
      return pattern == null ? null : PatternDetailScreen(pattern: pattern);
    case AppRoute.article:
      final article = parameters['article']!;
      return _articleName.hasMatch(article)
          ? ArticleScreen(article: article)
          : null;
    case AppRoute.today:
      return const TodayScreen();
    case AppRoute.calendar:
      return const CalendarScreen();
    case AppRoute.patterns:
      return const PatternsScreen();
    case AppRoute.guides:
      return const GuidesScreen();
    case AppRoute.settings:
      return const SettingsScreen();
    case AppRoute.periodNew:
      return const PeriodEditScreen(period: null);
    case AppRoute.paywall:
      return const PaywallScreen();
    case AppRoute.paywallPlus:
      return const PaywallScreen.plus();
    case AppRoute.labels:
      return const LabelsScreen();
    case AppRoute.report:
      return const ReportScreen();
    case AppRoute.reportPreview:
      return const ReportPreviewScreen();
    case AppRoute.trackedTopics:
      return const TrackedTopicsScreen();
    case AppRoute.reminder:
      return const ReminderScreen();
    case AppRoute.language:
      return const LanguageScreen();
    case AppRoute.appearance:
      return const AppearanceScreen();
    case AppRoute.weekStart:
      return const WeekStartScreen();
    case AppRoute.sources:
      return const SourcesScreen();
    case AppRoute.privacyPolicy:
      return const PrivacyPolicyScreen();
    case AppRoute.terms:
      return const TermsScreen();
    case AppRoute.reportProblem:
      return const ReportProblemScreen();
    case AppRoute.privacy:
      return const PrivacyScreen();
    case AppRoute.appLock:
      return const AppLockScreen();
    case AppRoute.otherPin:
      return const OtherPinScreen();
    case AppRoute.lockTimeout:
      return const LockTimeoutScreen();
    case AppRoute.backup:
      return const BackupScreen();
    case AppRoute.restore:
      return const RestoreScreen();
    case AppRoute.csvExport:
      return const CsvExportScreen();
    case AppRoute.autoDelete:
      return const AutoDeleteScreen();
    case AppRoute.deleteAll:
      return const DeleteAllScreen();
    case AppRoute.welcome:
      return const WelcomeScreen();
    case AppRoute.welcomeTopics:
      return const WelcomeTopicsScreen();
    case AppRoute.welcomeLastPeriod:
      return const WelcomeLastPeriodScreen();
    case AppRoute.welcomeLock:
      return const WelcomeLockScreen();
    case AppRoute.welcomeRestore:
      return const RestoreScreen();
  }
}

final _articleName = RegExp(r'^[a-z0-9-]+$');

Day? _day(String text) {
  try {
    return Day.parse(text);
  } on FormatException {
    return null;
  }
}
