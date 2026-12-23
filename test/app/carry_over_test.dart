import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:regula/app/app.dart';
import 'package:regula/app/router.dart';
import 'package:regula/services/session/session.dart';

import '../services/key_vault/support.dart';
import '../services/session/support.dart';

/// The word stands for something the user wrote in the first diary.
const _word = 'note of the first diary';

/// Shows [_word] in one way after another. The real session, vault and files
/// run below it.
final _marker = find.textContaining(_word, skipOffstage: false);

class _Home extends StatefulWidget {
  const _Home();

  @override
  State<_Home> createState() => _HomeState();
}

class _HomeState extends State<_Home> {
  final text = TextEditingController();

  @override
  void dispose() {
    text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: ListView(
      key: const PageStorageKey('list'),
      children: [
        TextField(controller: text),
        const Hero(tag: 'hero', child: SizedBox(height: 20)),
        const Tooltip(message: _word, child: Text('tip')),
        for (var i = 0; i < 60; i++)
          SizedBox(height: 40, child: Text('row $i')),
      ],
    ),
  );
}

void main() {
  late TestPhone phone;
  late RunningApp app;

  /// Opens the first diary of a phone with two PINs.
  Future<void> pumpApp(WidgetTester tester) async {
    phone = TestPhone();
    // The introduction is over long before there are two PINs.
    File('${phone.root.path}/settings/onboarding')
      ..createSync(recursive: true)
      ..writeAsStringSync('done');
    app = (await tester.runAsync(phone.launchWithTwoPins))!;
    app.routes = [
      GoRoute(
        path: '/',
        builder: (_, _) => const _Home(),
        routes: [
          GoRoute(
            path: 'day',
            builder: (_, _) => const Scaffold(
              body: Column(
                children: [
                  Hero(tag: 'hero', child: SizedBox(height: 90)),
                  Text(_word),
                ],
              ),
            ),
          ),
        ],
      ),
    ];
    await tester.runAsync(() => app.unlock(ownPin));
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: app.container,
        child: const RegulaApp(),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(_Home), findsOneWidget);
  }

  /// Locks and opens the other diary, looking for [_word] after every step.
  Future<void> expectNothingLeft(WidgetTester tester) async {
    // The files close in real time. No frame is drawn meanwhile.
    await tester.runAsync(() async => app.session.lock());
    await tester.pump();
    expect(_marker, findsNothing, reason: 'first frame of the lock screen');
    await tester.pumpAndSettle();
    expect(_marker, findsNothing, reason: 'lock screen');
    expect(tester.testTextInput.isVisible, isFalse);
    expect(
      FocusManager.instance.primaryFocus?.context?.widget,
      isNot(isA<EditableText>()),
    );

    // The lock screen asks the vault in the time of the test, the PIN is tried
    // in real time. Both have to go on.
    UnlockAttempt? answer;
    unawaited(app.session.unlockWithPin(pin(otherPin)).then((a) => answer = a));
    while (answer == null) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 1)),
      );
      await tester.idle();
    }
    expect(answer, isA<UnlockDone>());
    await tester.pump();
    expect(_marker, findsNothing, reason: 'first frame of the other diary');
    await tester.pumpAndSettle();
    expect(find.byType(_Home), findsOneWidget);
    expect(_marker, findsNothing, reason: 'the other diary');
    expect(tester.takeException(), isNull);
  }

  BuildContext home(WidgetTester tester) =>
      tester.element(find.byType(ListView));

  testWidgets('a snack bar, also a waiting one, and its action', (
    tester,
  ) async {
    await pumpApp(tester);
    var undone = false;
    final messenger = ScaffoldMessenger.of(home(tester));
    for (var i = 0; i < 2; i++) {
      messenger.showSnackBar(
        SnackBar(
          content: const Text(_word),
          action: SnackBarAction(label: 'undo', onPressed: () => undone = true),
        ),
      );
    }
    await tester.pumpAndSettle();
    expect(_marker, findsOneWidget);
    await expectNothingLeft(tester);
    expect(find.text('undo'), findsNothing);
    await tester.pump(const Duration(seconds: 10));
    expect(_marker, findsNothing);
    expect(undone, isFalse);
    expect(messenger.mounted, isFalse);
  });

  testWidgets('a material banner', (tester) async {
    await pumpApp(tester);
    ScaffoldMessenger.of(home(tester)).showMaterialBanner(
      MaterialBanner(
        content: const Text(_word),
        actions: [TextButton(onPressed: () {}, child: const Text('ok'))],
      ),
    );
    await tester.pumpAndSettle();
    expect(_marker, findsOneWidget);
    await expectNothingLeft(tester);
  });

  testWidgets('a dialog on the root navigator', (tester) async {
    await pumpApp(tester);
    var answered = false;
    unawaited(
      showDialog<void>(
        context: home(tester),
        useRootNavigator: true,
        builder: (_) => const AlertDialog(content: Text(_word)),
      ).then((_) => answered = true),
    );
    await tester.pumpAndSettle();
    expect(_marker, findsOneWidget);
    await expectNothingLeft(tester);
    // Code after an `await` in the old diary does not go on either.
    expect(answered, isFalse);
  });

  testWidgets('a bottom sheet', (tester) async {
    await pumpApp(tester);
    unawaited(
      showModalBottomSheet<void>(
        context: home(tester),
        useRootNavigator: true,
        builder: (_) => const Text(_word),
      ),
    );
    await tester.pumpAndSettle();
    expect(_marker, findsOneWidget);
    await expectNothingLeft(tester);
  });

  testWidgets('an entry of the root overlay and a tooltip', (tester) async {
    await pumpApp(tester);
    final entry = OverlayEntry(builder: (_) => const Text(_word));
    Overlay.of(home(tester), rootOverlay: true).insert(entry);
    await tester.longPress(find.text('tip'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(_marker, findsNWidgets(2));
    await expectNothingLeft(tester);
  });

  testWidgets('a draft with its selection handles and the keyboard', (
    tester,
  ) async {
    await pumpApp(tester);
    await tester.enterText(find.byType(TextField), _word);
    await tester.longPress(find.byType(EditableText));
    await tester.pumpAndSettle();
    expect(tester.testTextInput.isVisible, isTrue);
    expect(find.byType(AdaptiveTextSelectionToolbar), findsOneWidget);
    await expectNothingLeft(tester);
    expect(find.byType(AdaptiveTextSelectionToolbar), findsNothing);
  });

  testWidgets('a pushed page, in the middle of its hero flight', (
    tester,
  ) async {
    await pumpApp(tester);
    final router = app.container.read(routerProvider);
    unawaited(router.push('/day'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(_marker, findsOneWidget);
    await expectNothingLeft(tester);
    expect(app.container.read(routerProvider), isNot(same(router)));
    expect(app.container.read(routerProvider).canPop(), isFalse);
  });

  testWidgets('the scroll position', (tester) async {
    await pumpApp(tester);
    await tester.drag(find.byType(ListView), const Offset(0, -700));
    await tester.pumpAndSettle();
    expect(find.text('row 0'), findsNothing);
    await expectNothingLeft(tester);
    expect(find.text('row 0'), findsOneWidget);
  });

  group('coming back', () {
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

    /// Nothing of the diary can be seen: it is gone or lies below the cover.
    void expectHidden(WidgetTester tester) {
      final rows = find.text('row 0').hitTestable();
      expect(rows, findsNothing);
    }

    /// The questions about the time away, still without an answer.
    late List<Completer<Duration?>> questions;

    Future<void> pumpWaiting(WidgetTester tester) async {
      await pumpApp(tester);
      await tester.runAsync(() => app.selectTimeout(LockTimeout.oneMinute));
      questions = [];
      phone.askAway = () {
        questions.add(Completer());
        return questions.last.future;
      };
      expect(find.text('row 0').hitTestable(), findsOneWidget);
    }

    testWidgets('a second return does not show the diary before the answer', (
      tester,
    ) async {
      await pumpWaiting(tester);
      lifecycle(tester, [...toBackground, ...toFront]);
      await tester.pump();
      expectHidden(tester);

      lifecycle(tester, [AppLifecycleState.inactive]);
      await tester.pump();
      lifecycle(tester, [AppLifecycleState.resumed]);
      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(milliseconds: 16));
        expectHidden(tester);
      }
      questions.first.complete(const Duration(hours: 1));
      await tester.pumpAndSettle();
      expect(app.state, isA<SessionLocked>());
      expect(find.byType(_Home), findsNothing);
    });

    testWidgets('leaving again does not forget the first absence', (
      tester,
    ) async {
      await pumpWaiting(tester);
      lifecycle(tester, [...toBackground, ...toFront]);
      await tester.pump();
      lifecycle(tester, [...toBackground]);
      questions.first.complete(const Duration(hours: 1));
      await tester.idle();
      expect(app.state, isA<SessionLocked>());
      lifecycle(tester, toFront);
      await tester.pump();
      questions.last.complete(Duration.zero);
      await tester.pumpAndSettle();
      expect(find.byType(_Home), findsNothing);
    });

    testWidgets('the cover waits for every open answer', (tester) async {
      await pumpWaiting(tester);
      lifecycle(tester, [...toBackground, ...toFront]);
      lifecycle(tester, [...toBackground, ...toFront]);
      await tester.pump();
      questions.first.complete(const Duration(seconds: 5));
      await tester.pump();
      await tester.pump();
      expectHidden(tester);
      expect(questions, hasLength(2));
      questions.last.complete(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      expect(app.state, isA<SessionOpen>());
      expect(find.text('row 0').hitTestable(), findsOneWidget);
    });

    testWidgets('no answer locks', (tester) async {
      await pumpWaiting(tester);
      lifecycle(tester, [...toBackground, ...toFront]);
      await tester.pump(const Duration(seconds: 1));
      expectHidden(tester);
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
      expect(app.state, isA<SessionLocked>());
      expect(find.byType(_Home), findsNothing);
    });
  });
}
