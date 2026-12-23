import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:regula/ui/gallery/component_gallery.dart';
import 'package:regula/ui/theme/regula_colors.dart';

final routerProvider = Provider<GoRouter>((ref) {
  final router = GoRouter(
    routes: [
      GoRoute(
        path: '/',
        // Empty placeholder until the first screen lands.
        builder: (context, state) => ColoredBox(
          color: context.colors.bg,
          child: const SizedBox.expand(),
        ),
      ),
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
