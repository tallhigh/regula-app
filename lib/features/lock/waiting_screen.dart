import 'package:flutter/widgets.dart';
import 'package:regula/ui/theme/regula_colors.dart';

/// While the app starts, erases or has failed to start. `sessionProvider` tells
/// which. Nothing here asks for a PIN.
class WaitingScreen extends StatelessWidget {
  const WaitingScreen({super.key});

  @override
  Widget build(BuildContext context) =>
      ColoredBox(color: context.colors.bg, child: const SizedBox.expand());
}
