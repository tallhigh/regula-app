import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:regula/app/app.dart';
import 'package:regula/app/reminder_upkeep.dart';
import 'package:regula/app/system_navigation.dart';
import 'package:regula/services/error_trace.dart';
import 'package:regula/services/purchases/entitlement_providers.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final container = ProviderContainer()
    // A payment can be approved while the app is closed, and the store takes
    // it back if nobody confirms it. This does not depend on the lock.
    ..listen(entitlementProvider, (_, _) {});
  keepErrorTrace(container);
  takeSystemNavigation(container);
  keepReminders(container);
  runApp(
    UncontrolledProviderScope(container: container, child: const RegulaApp()),
  );
}
