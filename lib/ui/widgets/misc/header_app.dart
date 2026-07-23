import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import '../buttons/back_button.dart';
import '../buttons/close_button.dart';
import '../navigation/step_indicator.dart';
import '../../../core/theme/theme.dart';

class AppHeader extends StatelessWidget {
  final bool showBackButton;
  final bool showCloseButton;
  final bool showDoneButton;
  final bool showZoomControls;

  final String? title;
  final String? subtitle;

  final int? totalSteps;
  final int currentStep;

  final VoidCallback? onBack;
  final VoidCallback? onClose;
  final VoidCallback? onDone;
  final VoidCallback? onZoomIn;
  final VoidCallback? onZoomOut;

  final TextStyle? titleStyle;
  final List<Widget>? actions;
  final Color? backgroundColor;
  final double height;
  final bool showBorder;

  const AppHeader({
    super.key,
    this.showBackButton = false,
    this.showCloseButton = false,
    this.showDoneButton = false,
    this.showZoomControls = false,
    this.title,
    this.subtitle,
    this.totalSteps,
    this.currentStep = 0,
    this.onBack,
    this.onClose,
    this.onDone,
    this.onZoomIn,
    this.onZoomOut,
    this.titleStyle,
    this.actions,
    this.backgroundColor,
    this.height = AppDimens.headerHeight,
    this.showBorder = false,
  });

  bool get _hasNav =>
      showBackButton ||
      showCloseButton ||
      showDoneButton ||
      showZoomControls ||
      title != null ||
      subtitle != null ||
      actions != null;

  @override
  Widget build(BuildContext context) {
    final hasProgress = totalSteps != null;
    final theme = context.appTheme;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: backgroundColor ?? theme.background,
        border: showBorder
            ? Border(bottom: BorderSide(color: theme.border, width: 1))
            : null,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_hasNav)
            SizedBox(
              height: height,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppDimens.gapM),
                child: Row(
                  children: [
                    if (showBackButton) ...[
                      AppBackButton(onTap: onBack),
                      const SizedBox(width: AppDimens.backButtonSpacing),
                    ],

                    if (title != null || subtitle != null)
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (title != null)
                              Text(
                                title!,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style:
                                    titleStyle ??
                                    AppTextStyles.subheading.copyWith(
                                      color: theme.textPrimary,
                                      fontWeight: FontWeight.w600,
                                    ),
                              ),
                            if (subtitle != null && subtitle!.trim().isNotEmpty)
                              Text(
                                subtitle!,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTextStyles.caption.copyWith(
                                  color: theme.textSecondary,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                          ],
                        ),
                      )
                    else
                      const Spacer(),

                    if (showZoomControls) ...[
                      const SizedBox(width: 8),
                      _HeaderGlassIconButton(
                        icon: HugeIcons.strokeRoundedPlusSign,
                        onTap: onZoomIn,
                        theme: theme,
                      ),
                      const SizedBox(width: 6),
                      _HeaderGlassIconButton(
                        icon: HugeIcons.strokeRoundedMinusSign,
                        onTap: onZoomOut,
                        theme: theme,
                      ),
                    ],

                    if (actions != null) ...[
                      if (showZoomControls) const SizedBox(width: 4),
                      ...actions!,
                    ],

                    if (showDoneButton) ...[
                      if (actions != null || showZoomControls)
                        const SizedBox(width: 8),
                      _HeaderDoneButton(onTap: onDone),
                    ] else if (showCloseButton) ...[
                      if (actions != null || showZoomControls)
                        const SizedBox(width: AppDimens.backButtonSpacing),
                      AppCloseButton(onTap: onClose),
                    ],
                  ],
                ),
              ),
            ),

          if (hasProgress)
            StepIndicator(totalSteps: totalSteps!, currentStep: currentStep),
        ],
      ),
    );
  }
}

class _HeaderGlassIconButton extends StatelessWidget {
  const _HeaderGlassIconButton({
    required this.icon,
    required this.onTap,
    required this.theme,
  });

  final List<List<dynamic>> icon;
  final VoidCallback? onTap;
  final AppThemeData theme;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: theme.shadow.withValues(alpha: theme.isDark ? 0.24 : 0.05),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: GlassButton(
        width: 30,
        height: 30,
        iconSize: 16,
        label: 'Zoom',
        enabled: onTap != null,
        useOwnLayer: true,
        shape: const LiquidOval(),
        settings: LiquidGlassSettings(
          thickness: 16,
          blur: 16,
          glassColor: theme.glassControl,
          lightIntensity: theme.isDark ? 1.0 : theme.glassLightIntensity,
          ambientStrength: theme.isDark ? 0.5 : theme.glassAmbientStrength,
          saturation: theme.isDark ? 1.1 : 1.18,
        ),
        interactionScale: 1.04,
        stretch: 0.18,
        glowColor: theme.glassHighlight.withValues(
          alpha: theme.isDark ? 0.12 : 0.35,
        ),
        icon: HugeIcon(icon: icon, size: 16, color: theme.textPrimary),
        onTap: onTap ?? () {},
      ),
    );
  }
}

class _HeaderDoneButton extends StatelessWidget {
  final VoidCallback? onTap;

  static const double _size = 42;

  const _HeaderDoneButton({this.onTap});

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: theme.shadow.withValues(alpha: theme.isDark ? 0.26 : 0.055),
            blurRadius: 5,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: GlassButton.custom(
        width: _size,
        height: _size,
        label: 'Done',
        useOwnLayer: true,
        shape: const LiquidOval(),
        settings: const LiquidGlassSettings(
          thickness: 22,
          blur: 10,
          glassColor: Color(0xF2000000),
          lightIntensity: 1.3,
          ambientStrength: 0.55,
          saturation: 1.1,
        ),
        interactionScale: 1.04,
        stretch: 0.22,
        glowColor: theme.glassHighlight.withValues(
          alpha: theme.isDark ? 0.22 : 0.5,
        ),
        child: DecoratedBox(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: const Color(0xF2000000),
            border: Border.all(color: const Color(0x59FFFFFF), width: 0.75),
          ),
          child: Center(
            child: HugeIcon(
              icon: HugeIcons.strokeRoundedTick02,
              size: AppDimens.iconSizeL,
              color: const Color(0xFFFFFFFF),
            ),
          ),
        ),
        onTap: () {
          HapticFeedback.lightImpact();
          onTap?.call();
        },
      ),
    );
  }
}
