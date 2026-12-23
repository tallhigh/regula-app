import 'package:flutter/widgets.dart';
import 'package:regula/ui/theme/regula_colors.dart';

/// Empty until the lock screen lands, see `design/png/Lock.png`. It works with
/// `lockControlsProvider`. No page lies below it.
class LockScreen extends StatelessWidget {
  const LockScreen({super.key});

  @override
  Widget build(BuildContext context) =>
      ColoredBox(color: context.colors.bg, child: const SizedBox.expand());
}
