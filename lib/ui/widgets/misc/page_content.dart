import 'package:flutter/widgets.dart';

import '../../../core/theme/theme.dart';

class AppPageContent extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final double maxWidth;
  final Alignment alignment;
  final double minHorizontalPadding;
  final double maxHorizontalPadding;
  final double topPadding;
  final double bottomPadding;

  const AppPageContent({
    super.key,
    required this.child,
    this.padding,
    this.maxWidth = AppDimens.contentMaxWidth,
    this.alignment = Alignment.topCenter,
    this.minHorizontalPadding = AppDimens.gapM,
    this.maxHorizontalPadding = AppDimens.gapXL,
    this.topPadding = AppDimens.gapL,
    this.bottomPadding = AppDimens.gapL,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final horizontalPadding = (constraints.maxWidth * 0.045)
            .clamp(minHorizontalPadding, maxHorizontalPadding)
            .toDouble();

        return Align(
          alignment: alignment,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: maxWidth),
            child: Padding(
              padding:
                  padding ??
                  EdgeInsets.fromLTRB(
                    horizontalPadding,
                    topPadding,
                    horizontalPadding,
                    bottomPadding,
                  ),
              child: child,
            ),
          ),
        );
      },
    );
  }
}
