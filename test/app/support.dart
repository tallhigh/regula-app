import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:regula/app/app.dart';
import 'package:regula/app/onboarding.dart';
import 'package:regula/app/router.dart';
import 'package:regula/app/routes.dart';
import 'package:regula/app/system_navigation.dart';
import 'package:regula/data/regula_database.dart';
import 'package:regula/domain/entitlement.dart';
import 'package:regula/services/purchases/entitlement_providers.dart';
import 'package:regula/services/session/session.dart';
import 'package:regula/services/session/session_controller.dart';
import 'package:regula/ui/components/regula_tab_bar.dart';

import '../services/purchases/fake_store.dart';

/// Behaves like a session with a PIN, without a vault or files.
class FakeSession extends SessionController {
  @override
  SessionState build() => const SessionLocked();

  /// Another diary on every call, as in the real session.
  void open() => state = SessionOpen(
    // Never opened, only its identity counts.
    RegulaDatabase.withExecutor(NativeDatabase.memory()),
  );

  void become(SessionState next) => state = next;

  @override
  void lock() => state = const SessionLocked();

  @override
  void appLeft() {}

  @override
  Future<void> appReturned() async {}
}

class TestApp {
  TestApp(this.tester, this.container);

  final WidgetTester tester;
  final ProviderContainer container;

  FakeSession get session =>
      container.read(sessionControllerProvider.notifier) as FakeSession;
  GoRouter get router => container.read(routerProvider);

  Future<void> go(String path) async {
    router.go(path);
    await tester.pumpAndSettle();
  }

  Future<void> push(String path) async {
    // Completes when the screen is left.
    // ignore: unawaited_futures
    router.push<void>(path);
    await tester.pumpAndSettle();
  }

  Future<void> replace(String path) async {
    // ignore: unawaited_futures
    router.replace<void>(path);
    await tester.pumpAndSettle();
  }

  Future<void> pushReplacement(String path) async {
    // ignore: unawaited_futures
    router.pushReplacement<void>(path);
    await tester.pumpAndSettle();
  }

  /// A link from a notification or a widget.
  Future<void> link(String path) async {
    await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
      'flutter/navigation',
      const JSONMethodCodec().encodeMethodCall(
        MethodCall('pushRouteInformation', {'location': path, 'state': null}),
      ),
      (_) {},
    );
    await tester.pumpAndSettle();
  }

  /// The back button of Android. False if the app would be left.
  Future<bool> back() async {
    var left = false;
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'SystemNavigator.pop') left = true;
      return null;
    });
    await messenger.handlePlatformMessage(
      'flutter/navigation',
      const JSONMethodCodec().encodeMethodCall(const MethodCall('popRoute')),
      (_) {},
    );
    await tester.pumpAndSettle();
    messenger.setMockMethodCallHandler(SystemChannels.platform, null);
    return !left;
  }

  Future<void> tab(int index) async {
    await tester.tap(
      find
          .descendant(
            of: find.byType(RegulaTabBar),
            matching: find.byType(RegulaTabButton),
          )
          .at(index),
    );
    await tester.pumpAndSettle();
  }

  int get selectedTab =>
      tester.widget<RegulaTabBar>(find.byType(RegulaTabBar)).selected;
}

/// Never asks a store, whose answer would be waited for after the test.
class _NoStore extends EntitlementNotifier {
  @override
  Entitlement build() => Entitlement.free;
}

/// Starts locked.
Future<TestApp> pumpNavigation(
  WidgetTester tester, {
  bool Function()? onboardingDone,
  List<RouteBase>? diaryRoutes,
}) async {
  // One memory database for each opening, none of them is ever used.
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  final container = ProviderContainer(
    overrides: [
      sessionControllerProvider.overrideWith(FakeSession.new),
      // The screen about the plans asks a store.
      storeGatewayProvider.overrideWithValue(FakeStore()),
      entitlementStoreProvider.overrideWithValue(MemoryEntitlementStore()),
      entitlementProvider.overrideWith(_NoStore.new),
      if (onboardingDone != null)
        onboardingDoneProvider.overrideWith((ref) => onboardingDone()),
      if (diaryRoutes != null)
        diaryRoutesProvider.overrideWithValue(diaryRoutes),
    ],
  );
  addTearDown(container.dispose);
  // As in `start.dart`.
  takeSystemNavigation(container);
  await tester.pumpWidget(
    UncontrolledProviderScope(container: container, child: const RegulaApp()),
  );
  await tester.pumpAndSettle();
  return TestApp(tester, container);
}

/// A real location for [route].
String locationOf(AppRoute route) => route.path
    .replaceFirst(':day', '2026-12-22')
    .replaceFirst(':period', '3')
    .replaceFirst(':pattern', '2')
    .replaceFirst(':article', 'irregular-cycles');
