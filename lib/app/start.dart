import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:regula/app/error_upkeep.dart';
import 'package:regula/app/file_upkeep.dart';
import 'package:regula/app/reminder_upkeep.dart';
import 'package:regula/app/system_navigation.dart';
import 'package:regula/services/purchases/entitlement_providers.dart';

/// Everything of the app, with what works from the start and on every screen.
/// `main.dart` gets its container only from here, so none of it can be left out
/// there. [overrides] are for tests and for
/// services that `lib/app` may not know.
ProviderContainer startApp({List<Override> overrides = const []}) {
  final container = ProviderContainer(overrides: overrides)
    // A payment can be approved while the app is closed, and the store takes
    // it back if nobody confirms it. This does not depend on the lock.
    ..listen(entitlementProvider, (_, _) {});
  keepErrorTrace(container);
  closeFilesWithDiary(container);
  takeSystemNavigation(container);
  keepReminders(container);
  return container;
}
