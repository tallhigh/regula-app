import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

final routerProvider = Provider<GoRouter>((ref) {
  final router = GoRouter(
    routes: [
      GoRoute(
        path: '/',
        // Empty placeholder until the first screen lands.
        builder: (context, state) => const ColoredBox(
          color: Color(0xFFFFFFFF),
          child: SizedBox.expand(),
        ),
      ),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});
