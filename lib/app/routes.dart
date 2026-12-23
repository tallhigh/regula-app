import 'package:regula/domain/day.dart';

/// Where a screen lies.
enum RoutePlace {
  /// The first screen of a tab.
  tab,

  /// Inside a tab. The tab bar stays and the tab remembers the screen.
  inTab,

  /// Covers the tab bar. Leaving it shows the tab it was opened from.
  covering,

  /// Part of the introduction. Only there until that is done.
  welcome,
}

/// Every screen that has a path. The router builds its tables from this list,
/// so a screen that is not here cannot be opened.
///
/// The lock screen is missing on purpose. While locked it is the only screen
/// there is, see `lib/app/router.dart`.
///
/// A path never carries health data. It holds a day, a row number or the name
/// of a guide. Open a [RoutePlace.covering] screen with `context.push`, any
/// other one with `context.go`.
enum AppRoute {
  today('/', RoutePlace.tab),
  calendar('/calendar', RoutePlace.tab),
  patterns('/patterns', RoutePlace.tab),
  guides('/guides', RoutePlace.tab),
  settings('/settings', RoutePlace.tab),

  /// Use [logOf].
  log('/log/:day', RoutePlace.covering),
  periodNew('/period/new', RoutePlace.covering),

  /// Use [periodOf]. Stays below [periodNew], the first match counts.
  periodEdit('/period/:period', RoutePlace.covering),
  paywall('/plans', RoutePlace.covering),

  // Opened from more than one tab, or from a covering screen.
  labels('/labels', RoutePlace.covering),
  report('/report', RoutePlace.covering),
  reportPreview('/report/preview', RoutePlace.covering),

  /// Use [patternOf].
  patternDetail('/patterns/:pattern', RoutePlace.inTab),

  /// Use [articleOf].
  article('/guides/:article', RoutePlace.inTab),

  trackedTopics('/settings/topics', RoutePlace.inTab),
  reminder('/settings/reminder', RoutePlace.inTab),
  language('/settings/language', RoutePlace.inTab),
  appearance('/settings/appearance', RoutePlace.inTab),
  weekStart('/settings/week-start', RoutePlace.inTab),
  sources('/settings/sources', RoutePlace.inTab),
  privacyPolicy('/settings/privacy-policy', RoutePlace.inTab),
  reportProblem('/settings/report-problem', RoutePlace.inTab),
  privacy('/settings/privacy', RoutePlace.inTab),
  appLock('/settings/privacy/app-lock', RoutePlace.inTab),
  otherPin('/settings/privacy/other-pin', RoutePlace.inTab),
  lockTimeout('/settings/privacy/lock-timeout', RoutePlace.inTab),
  backup('/settings/privacy/backup', RoutePlace.inTab),
  restore('/settings/privacy/restore', RoutePlace.inTab),
  csvExport('/settings/privacy/csv', RoutePlace.inTab),
  autoDelete('/settings/privacy/auto-delete', RoutePlace.inTab),
  deleteAll('/settings/privacy/delete-all', RoutePlace.inTab),

  welcome('/welcome', RoutePlace.welcome),
  welcomeTopics('/welcome/topics', RoutePlace.welcome),
  welcomeLastPeriod('/welcome/last-period', RoutePlace.welcome),
  welcomeLock('/welcome/lock', RoutePlace.welcome),
  welcomeRestore('/welcome/restore', RoutePlace.welcome);

  const AppRoute(this.path, this.place);

  /// The whole path. A part with `:` stands for a parameter.
  final String path;

  final RoutePlace place;

  static String logOf(Day day) => _fill(log, day.iso);

  static String periodOf(int id) => _fill(periodEdit, '$id');

  /// [number] says nothing about the pattern. Its name would be a finding.
  static String patternOf(int number) => _fill(patternDetail, '$number');

  /// [name] is the file name in `assets/guides`, without its ending.
  static String articleOf(String name) =>
      _fill(article, Uri.encodeComponent(name));

  static String _fill(AppRoute route, String value) =>
      route.path.replaceFirst(RegExp(r':\w+'), value);

  /// The screen below this one, null for the first one of a tab or of the
  /// introduction. A link to a covering screen puts [today] below it.
  AppRoute? get parent {
    if (place == RoutePlace.tab || this == welcome) return null;
    for (
      var end = path.lastIndexOf('/');
      end > 0;
      end = path.lastIndexOf('/', end - 1)
    ) {
      final above = path.substring(0, end);
      for (final route in values) {
        if (route.path == above) return route;
      }
    }
    return today;
  }

  /// [path] without the part of [parent].
  String get segment => switch (parent) {
    null => path,
    today => path.substring(1),
    final above => path.substring(above.path.length + 1),
  };
}
