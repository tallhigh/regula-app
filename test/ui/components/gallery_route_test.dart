import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:regula/app/app.dart';
import 'package:regula/app/router.dart';
import 'package:regula/ui/gallery/component_gallery.dart';

void main() {
  testWidgets('the gallery opens in a debug build, not at the root', (
    tester,
  ) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(container: container, child: const RegulaApp()),
    );
    await tester.pumpAndSettle();
    expect(find.byType(ComponentGallery), findsNothing);

    container.read(routerProvider).go(ComponentGallery.path);
    await tester.pumpAndSettle();
    expect(find.byType(ComponentGallery), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
