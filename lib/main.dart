import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:regula/app/app.dart';
import 'package:regula/app/start.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(
    UncontrolledProviderScope(container: startApp(), child: const RegulaApp()),
  );
}
