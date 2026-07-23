import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';
import 'package:liquid_glass_widgets/liquid_glass_renderer.dart';

import '../../../core/theme/theme.dart';
import '../../../data/pricing_data.dart';
import '../../../services/usage_service.dart';

class PricingCard extends StatelessWidget {
  final PricingPlan plan;
  final bool isSelected;
  final VoidCallback onTap;
  final bool liveGlass;

  const PricingCard({
    super.key,
    required this.plan,
    required this.isSelected,
    required this.onTap,
    this.liveGlass = true,
  });

  @override
  Widget build(BuildContext context) {
    final fTheme = context.theme;
    final theme = context.appTheme;
    final features = paywallFeatures;
    final hasSavingsBadge = plan.savingsBadge != null;
    final hasTrialBadge = plan.hasTrial && plan.trialLengthDays != null;
    final hasCornerBadges = hasSavingsBadge || hasTrialBadge;
    final List<String> badgeParts = [
      if (hasSavingsBadge) plan.savingsBadge!,
      if (hasTrialBadge) '${plan.trialLengthDays}-day free trial',
    ];
    final String cornerBadgeLabel = badgeParts.join(' • ');
    const contentTopPadding = 14.0;
    final selectedContentColor = theme.isDark
        ? AppColors.black
        : AppColors.white;
    final selectedMutedContentColor = selectedContentColor.withValues(
      alpha: theme.isDark ? 0.72 : 0.78,
    );

    final cardBody = TweenAnimationBuilder<double>(
      tween: Tween(end: isSelected ? 1 : 0),
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      builder: (context, selectedT, child) {
        final borderColor = Color.lerp(
          theme.isDark ? const Color(0x66FFFFFF) : theme.glassBorder,
          theme.isDark ? const Color(0xD9FFFFFF) : AppColors.primary,
          selectedT,
        )!;
        final fillColor = Color.lerp(
          theme.isDark ? const Color(0x1AFFFFFF) : const Color(0x72FFFFFF),
          theme.isDark ? AppColors.white : AppColors.black,
          selectedT,
        )!;

        return Transform.translate(
          offset: Offset(0, -2 * selectedT),
          child: Transform.scale(
            scale: 1 + (0.012 * selectedT),
            child: FTappable(
              onPress: onTap,
              selected: isSelected,
              child: Container(
                width: double.infinity,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(18),
                  boxShadow: [
                    BoxShadow(
                      color: theme.shadow.withValues(
                        alpha: theme.isDark
                            ? 0.28 + (0.04 * selectedT)
                            : 0.06 + (0.10 * selectedT),
                      ),
                      blurRadius: 18 + (10 * selectedT),
                      offset: Offset(0, 6 + (3 * selectedT)),
                    ),
                  ],
                ),
                foregroundDecoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: borderColor, width: 1 + selectedT),
                ),
                child: _PricingCardSurface(
                  fillColor: fillColor,
                  liveGlass: liveGlass,
                  isSelected: isSelected,
                  child: child!,
                ),
              ),
            ),
          ),
        );
      },
      child: Padding(
        padding: EdgeInsets.fromLTRB(20, contentTopPadding, 20, 14),
        child: AnimatedDefaultTextStyle(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOutCubic,
          style: AppTextStyles.body.copyWith(
            color: isSelected ? selectedContentColor : theme.textPrimary,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: Text(
                      plan.title,
                      style: AppTextStyles.body.copyWith(
                        fontSize: 16,
                        fontWeight: isSelected
                            ? FontWeight.w700
                            : FontWeight.w600,
                        color: isSelected
                            ? selectedContentColor
                            : theme.textPrimary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Padding(
                    padding: const EdgeInsets.only(top: 16),
                    child: _SelectionIndicator(isSelected: isSelected),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    plan.price,
                    style: AppTextStyles.screenTitle.copyWith(
                      fontSize: 30,
                      color: isSelected
                          ? selectedContentColor
                          : theme.textPrimary,
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4, left: 4),
                    child: Text(
                      plan.billingPeriod,
                      style: AppTextStyles.body.copyWith(
                        fontSize: 16,
                        color: isSelected
                            ? selectedMutedContentColor
                            : theme.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
              if (plan.perMonthEquivalent != null) ...[
                const SizedBox(height: 2),
                Text(
                  '(${plan.perMonthEquivalent})',
                  style: AppTextStyles.caption.copyWith(
                    fontSize: 12,
                    color: isSelected
                        ? selectedMutedContentColor
                        : theme.textSecondary,
                  ),
                ),
              ],
              const SizedBox(height: 8),
              AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutCubic,
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: isSelected
                      ? (theme.isDark
                            ? AppColors.black.withValues(alpha: 0.08)
                            : AppColors.white.withValues(alpha: 0.12))
                      : (theme.isDark
                            ? AppColors.white.withValues(alpha: 0.10)
                            : AppColors.white.withValues(alpha: 0.34)),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: isSelected
                        ? AppColors.white.withValues(alpha: 0.22)
                        : (theme.isDark
                              ? AppColors.white.withValues(alpha: 0.18)
                              : fTheme.colors.border),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Included in this plan',
                      style: AppTextStyles.caption.copyWith(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: isSelected
                            ? selectedContentColor.withValues(alpha: 0.9)
                            : theme.textPrimary,
                        letterSpacing: 0.2,
                      ),
                    ),
                    const SizedBox(height: 6),
                    for (var i = 0; i < features.length; i++) ...[
                      Row(
                        children: [
                          IconTheme(
                            data: IconThemeData(
                              color: isSelected
                                  ? selectedContentColor
                                  : theme.accent,
                              size: 14,
                            ),
                            child: Builder(
                              builder: (iconCtx) =>
                                  features[i].icon(iconCtx),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              features[i].label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTextStyles.caption.copyWith(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: isSelected
                                    ? selectedContentColor.withValues(
                                        alpha: 0.88,
                                      )
                                    : theme.textSecondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (i != features.length - 1)
                        const SizedBox(height: 3),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );

    return Stack(
      clipBehavior: Clip.none,
      children: [
        cardBody,
        if (hasCornerBadges)
          Positioned(
            top: -14,
            right: -2,
            child: IgnorePointer(
              child: _CornerBadge(
                label: cornerBadgeLabel,
                isSelected: isSelected,
              ),
            ),
          ),
      ],
    );
  }
}

class _PricingCardSurface extends StatelessWidget {
  final Color fillColor;
  final bool liveGlass;
  final bool isSelected;
  final Widget child;

  const _PricingCardSurface({
    required this.fillColor,
    required this.liveGlass,
    required this.isSelected,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final content = ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: DecoratedBox(
        decoration: BoxDecoration(color: fillColor),
        child: child,
      ),
    );

    if (!liveGlass) return content;

    return LiquidGlass.withOwnLayer(
      settings: LiquidGlassSettings(
        thickness: theme.isDark ? 24 : 18,
        blur: theme.isDark ? 20 : 18,
        glassColor: isSelected
            ? (theme.isDark ? const Color(0xD9FFFFFF) : const Color(0xF2000000))
            : (theme.isDark
                  ? const Color(0x1AFFFFFF)
                  : const Color(0x72FFFFFF)),
        lightIntensity: theme.isDark ? 1.05 : theme.glassLightIntensity,
        ambientStrength: theme.isDark ? 0.5 : theme.glassAmbientStrength,
        saturation: theme.isDark ? 1.08 : 1.16,
      ),
      shape: const LiquidRoundedSuperellipse(borderRadius: 18),
      clipBehavior: Clip.none,
      child: content,
    );
  }
}

class _CornerBadge extends StatelessWidget {
  final String label;
  final bool isSelected;

  const _CornerBadge({required this.label, required this.isSelected});

  @override
  Widget build(BuildContext context) {
    const Color unselectedBorder = Color(0xFF111827);

    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOutCubic,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: isSelected ? const Color(0xFF111111) : AppColors.white,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: isSelected ? AppColors.white : unselectedBorder,
          width: 1.1,
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x26000000),
            blurRadius: 8,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: isSelected ? AppColors.white : unselectedBorder,
          height: 1.1,
        ),
      ),
    );
  }
}

class _SelectionIndicator extends StatelessWidget {
  final bool isSelected;

  const _SelectionIndicator({required this.isSelected});

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final selectedFill = theme.isDark ? AppColors.black : AppColors.white;
    final selectedCheck = theme.isDark ? AppColors.white : AppColors.primary;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      width: 22,
      height: 22,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: isSelected ? selectedFill : const Color(0x00FFFFFF),
        border: Border.all(
          color: isSelected
              ? selectedFill
              : theme.textSecondary.withValues(alpha: 0.30),
          width: 1.5,
        ),
      ),
      child: isSelected
          ? Align(
              alignment: const Alignment(0, 0.4),
              child: Text(
                '✓',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: selectedCheck,
                  height: 1,
                ),
              ),
            )
          : null,
    );
  }
}

class CurrentPlanCard extends StatelessWidget {
  final bool isPro;
  final String title;
  final String subtitle;
  final String? badgeText;

  const CurrentPlanCard({
    super.key,
    required this.isPro,
    required this.title,
    required this.subtitle,
    this.badgeText,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;

    return FCard.raw(
      style: FCardStyleDelta.delta(
        decoration: DecorationDelta.value(
          BoxDecoration(
            color: theme.card,
            borderRadius: BorderRadius.circular(AppDimens.radiusL),
            border: Border.all(
              color: isPro ? theme.accent : theme.border,
              width: isPro ? 2 : 1,
            ),
            boxShadow: AppShadows.card(theme),
          ),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: AppTextStyles.body.copyWith(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: theme.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        subtitle,
                        style: AppTextStyles.body.copyWith(
                          fontSize: 14,
                          height: 1.4,
                          color: theme.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                if (badgeText != null) ...[
                  const SizedBox(width: AppDimens.gapS),
                  _PlanBadge(text: badgeText!),
                ],
              ],
            ),
            if (!isPro) ...[
              const SizedBox(height: 14),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: theme.surface,
                  borderRadius: BorderRadius.circular(AppDimens.radiusM),
                  border: Border.all(color: theme.border, width: 1),
                ),
                child: Text(
                  'Free gives you ${UsageService.liveFreeDesignLimit} designs to try it out. '
                  'Pro unlocks Reimagine (${UsageService.liveReimagineConceptsPerRun} concepts per run) '
                  'and ${UsageService.liveProGenerationLimit} monthly generations.',
                  style: AppTextStyles.caption.copyWith(
                    color: theme.textSecondary,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ] else ...[
              const SizedBox(height: 14),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: theme.accent.withValues(
                    alpha: theme.isDark ? 0.12 : 0.08,
                  ),
                  borderRadius: BorderRadius.circular(AppDimens.radiusM),
                  border: Border.all(
                    color: theme.accent.withValues(
                      alpha: theme.isDark ? 0.28 : 0.18,
                    ),
                  ),
                ),
                child: Text(
                  'Your Pro plan includes ${UsageService.liveProGenerationLimit} monthly generations '
                  'plus Reimagine mode — ${UsageService.liveReimagineConceptsPerRun} design concepts per room run.',
                  style: AppTextStyles.caption.copyWith(
                    color: theme.textSecondary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _PlanBadge extends StatelessWidget {
  final String text;

  const _PlanBadge({required this.text});

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: theme.accent.withValues(alpha: theme.isDark ? 0.18 : 0.12),
        borderRadius: BorderRadius.circular(AppDimens.radiusS),
      ),
      child: Text(
        text,
        style: AppTextStyles.caption.copyWith(
          color: theme.accent,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
