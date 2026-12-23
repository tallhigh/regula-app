import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:regula/app/router.dart';

/// Takes links and the back button from the system in place of Flutter.
///
/// Flutter hands a link to every [WidgetsBindingObserver], and most of them
/// throw for one like `/log/%ff`. Some are older than anything the app can add.
/// The router alone needs the link, and its `go` can read them all. Call this
/// once, after the binding is there.
void takeSystemNavigation(ProviderContainer container) {
  SystemChannels.navigation.setMethodCallHandler((call) async {
    switch (call.method) {
      case 'popRoute':
        // What Flutter itself does here. There is no public way to it.
        // ignore: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member
        return WidgetsBinding.instance.handlePopRoute();
      case 'pushRoute' || 'pushRouteInformation':
        final location = switch (call.arguments) {
          final String location => location,
          {'location': final String location} => location,
          _ => '/',
        };
        container.read(routerProvider).go(location);
        return true;
      default:
        return false;
    }
  });
}
