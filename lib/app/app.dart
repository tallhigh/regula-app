import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:regula/app/appearance.dart';
import 'package:regula/app/router.dart';
import 'package:regula/ui/theme/regula_theme.dart';

class RegulaApp extends ConsumerWidget {
  const RegulaApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp.router(
      debugShowCheckedModeBanner: false,
      theme: RegulaTheme.light,
      darkTheme: RegulaTheme.dark,
      themeMode: ref.watch(appearanceProvider),
      routerConfig: ref.watch(routerProvider),
      builder: (context, child) {
        // The chosen appearance can differ from the system one, so the status
        // bar icons follow the theme.
        final brightness = Theme.of(context).brightness;
        final icons = brightness == Brightness.dark
            ? Brightness.light
            : Brightness.dark;
        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: SystemUiOverlayStyle(
            statusBarBrightness: brightness,
            statusBarIconBrightness: icons,
            systemNavigationBarIconBrightness: icons,
          ),
          child: child!,
        );
      },
    );
  }
}
