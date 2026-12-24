import 'package:regula/domain/day.dart';

/// Where a screen lies.
enum RoutePlace {
  /// The first screen of a tab.
  tab,

  /// Covers the tab bar, as every screen but the tabs does in the design.
  /// Leaving it shows the tab and the screen it was opened from.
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
/// of a guide. Open a [RoutePlace.covering] screen with `context.push` and
/// any other one with `context.go`.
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

  /// The same screen, for a feature of Plus.
  paywallPlus('/plus', RoutePlace.covering),

  labels('/labels', RoutePlace.covering),
  report('/report', RoutePlace.covering),
  reportPreview('/report/preview', RoutePlace.covering),

  /// Use [patternOf].
  patternDetail('/patterns/:pattern', RoutePlace.covering),

  /// Use [articleOf].
  article('/guides/:article', RoutePlace.covering),

  trackedTopics('/settings/topics', RoutePlace.covering),
  reminder('/settings/reminder', RoutePlace.covering),
  language('/settings/language', RoutePlace.covering),
  appearance('/settings/appearance', RoutePlace.covering),
  weekStart('/settings/week-start', RoutePlace.covering),
  sources('/settings/sources', RoutePlace.covering),
  privacyPolicy('/settings/privacy-policy', RoutePlace.covering),
  terms('/settings/terms', RoutePlace.covering),
  reportProblem('/settings/report-problem', RoutePlace.covering),
  privacy('/settings/privacy', RoutePlace.covering),
  appLock('/settings/privacy/app-lock', RoutePlace.covering),
  otherPin('/settings/privacy/other-pin', RoutePlace.covering),
  lockTimeout('/settings/privacy/lock-timeout', RoutePlace.covering),
  backup('/settings/privacy/backup', RoutePlace.covering),
  restore('/settings/privacy/restore', RoutePlace.covering),
  csvExport('/settings/privacy/csv', RoutePlace.covering),
  autoDelete('/settings/privacy/auto-delete', RoutePlace.covering),
  deleteAll('/settings/privacy/delete-all', RoutePlace.covering),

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

  /// [name] is the file name in `assets/guides`, without its ending. Only
  /// small letters, digits and `-` can be opened.
  static String articleOf(String name) => _fill(article, name);

  static String _fill(AppRoute route, String value) =>
      route.path.replaceFirst(RegExp(r':\w+'), value);

  /// The screen below this one, null for the first one of a tab or of the
  /// introduction. A link puts it there, [today] if the path names none.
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
