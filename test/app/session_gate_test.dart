import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:regula/app/app.dart';
import 'package:regula/app/router.dart';
import 'package:regula/data/regula_database.dart';
import 'package:regula/services/session/session.dart';
import 'package:regula/services/session/session_controller.dart';
import 'package:regula/ui/theme/regula_colors.dart';

/// Behaves like a session with a PIN, without a vault or files.
class _FakeSession extends SessionController {
  int left = 0;
  Completer<void>? deciding;

  @override
  SessionState build() => const SessionLocked();

  void open(RegulaDatabase diary) => state = SessionOpen(diary);

  void become(SessionState next) => state = next;

  @override
  void lock() => state = const SessionLocked();

  @override
  void appLeft() => left++;

  @override
  Future<void> appReturned() async => deciding?.future;
}

/// Stands for a query of the open diary: ready at once in the first diary,
/// never in the second.
final _names = <RegulaDatabase, String>{};
final _reading = FutureProvider<String>((ref) async {
  final diary = ref.watch(diaryProvider);
  return _names[diary] ?? await Completer<String>().future;
}, dependencies: [diaryProvider]);

/// The same mistake a screen could make: no `dependencies`.
final _careless = Provider<RegulaDatabase>((ref) => ref.watch(diaryProvider));

class _Home extends ConsumerWidget {
  const _Home();

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    body: Column(
      children: [
        Text('value: ${ref.watch(_reading).value}'),
        TextButton(
          onPressed: () => showDialog<void>(
            context: context,
            builder: (_) => const AlertDialog(content: TextField()),
          ),
          child: const Text('dialog'),
        ),
      ],
    ),
  );
}

/// How many frames the last question of iOS took.
int frames = 0;

void main() {
  late ProviderContainer container;
  late _FakeSession session;

  RegulaDatabase memoryDiary([String? name]) {
    // Never opened, only its identity counts.
    final diary = RegulaDatabase.withExecutor(NativeDatabase.memory());
    if (name != null) _names[diary] = name;
    return diary;
  }

  Future<void> pumpApp(WidgetTester tester) async {
    container = ProviderContainer(
      overrides: [
        sessionControllerProvider.overrideWith(_FakeSession.new),
        lockedRoutesProvider.overrideWithValue([
          GoRoute(
            path: '/',
            builder: (_, _) => const Material(child: Text('locked')),
          ),
        ]),
        waitingRoutesProvider.overrideWithValue([
          GoRoute(
            path: '/',
            builder: (_, _) => const Material(child: Text('waiting')),
          ),
        ]),
        diaryRoutesProvider.overrideWithValue([
          GoRoute(
            path: '/',
            builder: (_, _) => const _Home(),
            routes: [
              GoRoute(
                path: 'day',
                builder: (_, _) => const Material(child: Text('day')),
              ),
            ],
          ),
        ]),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(container: container, child: const RegulaApp()),
    );
    await tester.pumpAndSettle();
    session =
        container.read(sessionControllerProvider.notifier) as _FakeSession;
  }

  void lifecycle(WidgetTester tester, List<AppLifecycleState> states) =>
      states.forEach(tester.binding.handleAppLifecycleStateChanged);

  const toBackground = [
    AppLifecycleState.inactive,
    AppLifecycleState.hidden,
    AppLifecycleState.paused,
  ];
  const toFront = [
    AppLifecycleState.hidden,
    AppLifecycleState.inactive,
    AppLifecycleState.resumed,
  ];

  final cover = find.byWidgetPredicate(
    (w) =>
        w is ColoredBox && w.child == null && w.color == RegulaColors.light.bg,
  );

  testWidgets('while locked no link leads to a diary screen', (tester) async {
    await pumpApp(tester);
    expect(find.text('locked'), findsOneWidget);
    for (final path in ['/day', '/', '/nowhere?x=1']) {
      container.read(routerProvider).go(path);
      await tester.pumpAndSettle();
      expect(find.text('locked'), findsOneWidget, reason: path);
      expect(find.text('day'), findsNothing);
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('locking drops screens, dialog, draft and keyboard', (
    tester,
  ) async {
    await pumpApp(tester);
    final diary = memoryDiary('first');
    session.open(diary);
    await tester.pumpAndSettle();
    container.read(routerProvider).go('/day');
    await tester.pumpAndSettle();
    container.read(routerProvider).go('/');
    await tester.pumpAndSettle();
    await tester.tap(find.text('dialog'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'draft');
    expect(tester.testTextInput.isVisible, isTrue);

    session.lock();
    await tester.pumpAndSettle();
    expect(find.text('locked'), findsOneWidget);
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.text('draft', skipOffstage: false), findsNothing);
    expect(tester.testTextInput.isVisible, isFalse);
    expect(container.read(routerProvider).canPop(), isFalse);

    session.open(diary);
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.text('draft', skipOffstage: false), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('no provider carries a value into the other diary', (
    tester,
  ) async {
    await pumpApp(tester);
    session.open(memoryDiary('first'));
    await tester.pumpAndSettle();
    expect(find.text('value: first'), findsOneWidget);

    // No frame between the two: the hardest case.
    session
      ..lock()
      ..open(memoryDiary());
    await tester.pump();
    expect(find.text('value: null'), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('value: null'), findsOneWidget);
  });

  testWidgets('a provider outside the scope cannot reach a diary', (
    tester,
  ) async {
    await pumpApp(tester);
    session.open(memoryDiary('first'));
    await tester.pumpAndSettle();
    expect(() => container.read(diaryProvider), throwsA(anything));
    expect(() => container.read(_careless), throwsA(anything));
    final inside = ProviderScope.containerOf(
      tester.element(find.byType(_Home)),
    );
    expect(() => inside.read(_careless), throwsA(anything));
  });

  testWidgets('a system window covers the app but does not lock it', (
    tester,
  ) async {
    await pumpApp(tester);
    session.open(memoryDiary('first'));
    await tester.pumpAndSettle();
    expect(cover, findsNothing);
    expect(find.semantics.byLabel(RegExp('value')), findsOne);

    lifecycle(tester, [AppLifecycleState.inactive]);
    await tester.pump();
    expect(cover, findsOneWidget);
    expect(find.semantics.byLabel(RegExp('value')), findsNothing);
    expect(session.left, 0);

    lifecycle(tester, [AppLifecycleState.resumed]);
    await tester.pump();
    await tester.pump();
    expect(cover, findsNothing);
    expect(find.text('value: first'), findsOneWidget);
  });

  testWidgets('the cover stays until the session has decided', (tester) async {
    await pumpApp(tester);
    session.open(memoryDiary('first'));
    await tester.pumpAndSettle();
    lifecycle(tester, toBackground);
    expect(session.left, 1);

    session.deciding = Completer();
    lifecycle(tester, toFront);
    await tester.pump(const Duration(seconds: 1));
    expect(cover, findsOneWidget);
    session
      ..lock()
      ..deciding!.complete();
    await tester.pump();
    await tester.pump();
    expect(cover, findsNothing);
    expect(find.text('locked'), findsOneWidget);
  });

  testWidgets('a lock in the background drops the screens at once', (
    tester,
  ) async {
    await pumpApp(tester);
    session.open(memoryDiary('first'));
    await tester.pumpAndSettle();
    lifecycle(tester, toBackground);
    await tester.pump();
    expect(find.byType(_Home), findsOneWidget);

    session.lock();
    // Microtasks only. No frame comes from the test.
    await tester.idle();
    expect(find.byType(_Home), findsNothing);
    lifecycle(tester, toFront);
    await tester.pumpAndSettle();
  });

  testWidgets('the lock screen is shown only while locked', (tester) async {
    await pumpApp(tester);
    session.open(memoryDiary('first'));
    await tester.pumpAndSettle();
    for (final state in const [
      SessionErasing(),
      SessionStarting(),
      SessionFailed(SessionProblem.storage),
    ]) {
      session.become(state);
      await tester.pumpAndSettle();
      expect(find.text('waiting'), findsOneWidget, reason: '$state');
      expect(find.text('locked'), findsNothing);
      container.read(routerProvider).go('/day');
      await tester.pumpAndSettle();
      expect(find.text('waiting'), findsOneWidget);
    }
    session.lock();
    await tester.pumpAndSettle();
    expect(find.text('locked'), findsOneWidget);
  });

  group('the window of iOS over the app', () {
    /// What iOS gets when it asks whether it may take its window away.
    Future<bool> ask(WidgetTester tester) async {
      bool? answer;
      unawaited(
        tester.binding.defaultBinaryMessenger.handlePlatformMessage(
          'regula/native_cover',
          const StandardMethodCodec().encodeMethodCall(
            const MethodCall('mayUncover'),
          ),
          (reply) => answer =
              const StandardMethodCodec().decodeEnvelope(reply!) as bool,
        ),
      );
      await tester.pump();
      frames = 1;
      while (answer == null && frames < 10) {
        await tester.pump(const Duration(milliseconds: 16));
        frames++;
      }
      return answer ?? false;
    }

    testWidgets('goes only after frames of the decided app', (tester) async {
      await pumpApp(tester);
      session.open(memoryDiary('first'));
      await tester.pumpAndSettle();
      lifecycle(tester, toBackground);
      expect(await ask(tester), isFalse);

      session.deciding = Completer();
      lifecycle(tester, toFront);
      expect(await ask(tester), isFalse, reason: 'not decided');
      session.deciding!.complete();
      await tester.pump();
      expect(await ask(tester), isTrue);
      expect(frames, greaterThanOrEqualTo(3));
      expect(cover, findsNothing);
    });

    testWidgets('stays if the app leaves again meanwhile', (tester) async {
      await pumpApp(tester);
      lifecycle(tester, toBackground);
      lifecycle(tester, toFront);
      final asked = ask(tester);
      lifecycle(tester, [AppLifecycleState.inactive]);
      expect(await asked, isFalse);
    });
  });
}
