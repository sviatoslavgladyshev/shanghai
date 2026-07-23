import 'package:flutter/widgets.dart';

import '../../../core/theme/theme.dart';
import '../loaders/loader_shadcn.dart';
import 'immersive_loading_scene.dart';

class AppSurface extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? color;
  final double radius;
  final double? width;

  const AppSurface({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(AppDimens.gapM),
    this.color,
    this.radius = 16,
    this.width,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    return Container(
      width: width,
      padding: padding,
      decoration: AppDecorations.surface(
        theme: theme,
        color: color,
        radius: radius,
      ),
      child: child,
    );
  }
}

class AppSectionLabel extends StatelessWidget {
  final String text;

  const AppSectionLabel(this.text, {super.key});

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    return Text(
      text,
      style: AppTextStyles.caption.copyWith(
        color: theme.textSecondary,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.8,
      ),
    );
  }
}

/// Section heading style matching the Designs tab's list titles
/// (`_GalleryDesignListTitle` in designs_gallery_screen.dart) — a proper
/// bold heading rather than [AppSectionLabel]'s small eyebrow-style caption.
class AppSectionTitle extends StatelessWidget {
  final String text;
  final Widget? trailing;

  const AppSectionTitle(this.text, {super.key, this.trailing});

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyles.sectionTitle.copyWith(
              color: theme.textPrimary,
              letterSpacing: 0,
            ),
          ),
        ),
        if (trailing != null) ...[const SizedBox(width: 12), trailing!],
      ],
    );
  }
}

class AppLoadingState extends StatelessWidget {
  final String title;
  final String? subtitle;
  final bool fill;

  const AppLoadingState({
    super.key,
    required this.title,
    this.subtitle,
    this.fill = true,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    if (fill) {
      return AtenoLoadingScene(title: title, subtitle: subtitle, compact: true);
    }

    final content = Center(
      child: Padding(
        padding: const EdgeInsets.all(AppDimens.gapL),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const ShadLoader(size: 30, strokeWidth: 2.6),
            const SizedBox(height: AppDimens.gapM),
            Text(
              title,
              textAlign: TextAlign.center,
              style: AppTextStyles.sectionTitle,
            ),
            if (subtitle != null) ...[
              const SizedBox(height: AppDimens.gapS),
              Text(
                subtitle!,
                textAlign: TextAlign.center,
                style: AppTextStyles.body.copyWith(color: theme.textSecondary),
              ),
            ],
          ],
        ),
      ),
    );

    if (fill) return SizedBox.expand(child: content);
    return content;
  }
}

class AppEmptyState extends StatelessWidget {
  final String title;
  final String? subtitle;

  const AppEmptyState({super.key, required this.title, this.subtitle});

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppDimens.gapL),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              title,
              textAlign: TextAlign.center,
              style: AppTextStyles.sectionTitle,
            ),
            if (subtitle != null) ...[
              const SizedBox(height: AppDimens.gapS),
              Text(
                subtitle!,
                textAlign: TextAlign.center,
                style: AppTextStyles.body.copyWith(color: theme.textSecondary),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
