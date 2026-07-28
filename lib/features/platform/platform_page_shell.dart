import 'package:flutter/widgets.dart';

import '../../core/theme/theme.dart';
import '../../ui/widgets/misc/nav_header.dart';

/// Shared titled page chrome used by platform feature screens.
class PlatformPageShell extends StatelessWidget {
  final String title;
  final Widget child;
  const PlatformPageShell(this.title, this.child, {super.key});

  @override
  Widget build(BuildContext context) {
    final t = context.appTheme;
    return ColoredBox(
      color: t.background,
      child: SafeArea(
        child: Column(
          children: [
            AppNavHeader(title: title),
            Expanded(child: child),
          ],
        ),
      ),
    );
  }
}
