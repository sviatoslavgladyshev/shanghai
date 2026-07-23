import 'package:flutter/widgets.dart';

import '../../../core/theme/theme.dart';
import '../../widgets/misc/page_content.dart';
import '../../widgets/misc/screen_scaffold.dart';

class OnboardingStepScaffold extends StatelessWidget {
  final Widget child;
  final Widget? footer;
  final Color? backgroundColor;
  final EdgeInsetsGeometry? contentPadding;
  final EdgeInsetsGeometry? footerPadding;
  final double maxWidth;
  final AlignmentGeometry bodyAlignment;
  final ScrollPhysics physics;

  const OnboardingStepScaffold({
    super.key,
    required this.child,
    this.footer,
    this.backgroundColor,
    this.contentPadding,
    this.footerPadding,
    this.maxWidth = AppDimens.compactContentMaxWidth,
    this.bodyAlignment = Alignment.topCenter,
    this.physics = const BouncingScrollPhysics(),
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final resolvedBackground = backgroundColor ?? theme.background;

    return ScreenScaffold(
      bodyColor: resolvedBackground,
      statusBarColor: resolvedBackground,
      bottomSafeAreaColor: resolvedBackground,
      footer: footer == null
          ? null
          : AppPageContent(
              maxWidth: maxWidth,
              topPadding: 0,
              bottomPadding: AppDimens.gapL,
              padding: footerPadding,
              child: footer!,
            ),
      children: [
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              return SingleChildScrollView(
                physics: physics,
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: constraints.maxHeight),
                  child: Align(
                    alignment: bodyAlignment,
                    child: AppPageContent(
                      maxWidth: maxWidth,
                      padding: contentPadding,
                      child: child,
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
