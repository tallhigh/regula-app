import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:regula/services/session/session.dart';
import 'package:regula/ui/gallery/component_gallery.dart';
import 'package:regula/ui/theme/regula_colors.dart';

/// All screens that show the open diary. The first one has the path `/`.
final diaryRoutesProvider = Provider<List<RouteBase>>(
  (ref) => [
    // Empty placeholder until the first screen lands.
    GoRoute(path: '/', builder: (context, state) => const _Blank()),
  ],
);

/// While the app starts, erases or has failed to start. `sessionProvider` tells
/// which. Nothing here asks for a PIN.
final waitingRoutesProvider = Provider<List<RouteBase>>(
  (ref) => [GoRoute(path: '/', builder: (context, state) => const _Blank())],
);

/// The lock screen goes here.
final lockedRoutesProvider = Provider<List<RouteBase>>(
  (ref) => [GoRoute(path: '/', builder: (context, state) => const _Blank())],
);

/// A new router for every opening and every lock.
///
/// While no diary is open its screens are not in the route table at all, so no
/// link can lead to one. The new navigator starts without the old back stack,
/// dialogs, sheets and unsaved text.
final routerProvider = Provider<GoRouter>((ref) {
  final (diary, locked) = ref.watch(
    sessionProvider.select(
      (s) => (s is SessionOpen ? s.diary : null, s is SessionLocked),
    ),
  );
  final routes = diary != null
      ? diaryRoutesProvider
      : locked
      ? lockedRoutesProvider
      : waitingRoutesProvider;
  final router = GoRouter(
    initialLocation: '/',
    // Otherwise a link that started the app would come back on every opening.
    overridePlatformDefaultLocation: true,
    onException: (context, state, router) => router.go('/'),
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

class _Blank extends StatelessWidget {
  const _Blank();

  @override
  Widget build(BuildContext context) =>
      ColoredBox(color: context.colors.bg, child: const SizedBox.expand());
}
