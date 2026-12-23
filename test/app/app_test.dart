import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:regula/app/app.dart';

void main() {
  testWidgets('app opens on the empty root route', (tester) async {
    await tester.pumpWidget(const ProviderScope(child: RegulaApp()));
    await tester.pumpAndSettle();

    final context = tester.element(find.byType(ColoredBox).last);
    expect(GoRouterState.of(context).uri.path, '/');
    expect(find.byType(Text), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
