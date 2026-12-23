import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:regula/app/router.dart';

class RegulaApp extends ConsumerWidget {
  const RegulaApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return WidgetsApp.router(
      color: const Color(0xFFFFFFFF),
      routerConfig: ref.watch(routerProvider),
    );
  }
}
