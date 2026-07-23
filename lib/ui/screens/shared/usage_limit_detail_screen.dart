import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:liquid_glass_widgets/liquid_glass_renderer.dart';

import '../../../core/theme/theme.dart';
import '../../../core/utils/date_utils.dart';
import '../../../data/pricing_data.dart';
import '../../../services/subscription_management_platform_service.dart';
import '../../../services/subscription_service.dart';
import '../../../services/usage_service.dart';
import '../../widgets/buttons/liquid_glass_cta_button.dart';
import '../../widgets/loaders/loader_shadcn.dart';
import '../../widgets/misc/header_app.dart';
import '../../widgets/misc/page_content.dart';
import '../../widgets/misc/screen_scaffold.dart';
import '../../widgets/misc/slide_route.dart';
import '../paywall/paywall_screen.dart';

class UsageLimitDetailScreen extends StatefulWidget {
  final int used;
  final int total;
  final UsageStats? stats;

  const UsageLimitDetailScreen({
    super.key,
    required this.used,
    required this.total,
    this.stats,
  });

  @override
  State<UsageLimitDetailScreen> createState() => _UsageLimitDetailScreenState();
}

class _UsageLimitDetailScreenState extends State<UsageLimitDetailScreen> {
  UsageStats? _usageStats;
  SubscriptionSummary? _subscriptionSummary;
  bool _isOpeningSubscriptionManager = false;
  bool _isLoadingAccess = true;
  bool _hasLoadedSubscriptionSummary = false;
  String? _subscriptionMessage;

  @override
  void initState() {
    super.initState();
    _usageStats = UsageService.cachedStats ?? widget.stats;
    UsageService.notifier.addListener(_onUsageUpdated);
    SubscriptionService.notifier.addListener(_onSubscriptionUpdated);
    final cachedSummary = SubscriptionService.cachedSummary;
    if (cachedSummary != null) {
      _subscriptionSummary = cachedSummary;
      _hasLoadedSubscriptionSummary = true;
    }
    _isLoadingAccess = _usageStats == null;
    _loadAccessData();
  }

  @override
  void dispose() {
    UsageService.notifier.removeListener(_onUsageUpdated);
    SubscriptionService.notifier.removeListener(_onSubscriptionUpdated);
    super.dispose();
  }

  void _onUsageUpdated() {
    final stats = UsageService.cachedStats;
    if (!mounted || stats == null || identical(stats, _usageStats)) return;
    setState(() {
      _usageStats = stats;
      _isLoadingAccess = false;
    });
  }

  void _onSubscriptionUpdated() {
    final summary = SubscriptionService.cachedSummary;
    if (!mounted ||
        summary == null ||
        identical(summary, _subscriptionSummary)) {
      return;
    }
    setState(() {
      _subscriptionSummary = summary;
      _hasLoadedSubscriptionSummary = true;
      _subscriptionMessage = null;
    });
  }

  Future<void> _loadAccessData({bool forceRefresh = false}) async {
    if (_usageStats == null && mounted) {
      setState(() => _isLoadingAccess = true);
    }

    final results = await Future.wait([
      UsageService.fetchUsageStats(forceRefresh: forceRefresh),
      _loadSubscriptionSummary(forceRefresh: forceRefresh),
    ]);

    if (!mounted) return;
    final stats = results.first as UsageStats?;
    setState(() {
      if (stats != null) {
        _usageStats = stats;
      }
      _isLoadingAccess = false;
    });
  }

  Future<SubscriptionSummary?> _loadSubscriptionSummary({
    bool forceRefresh = false,
  }) async {
    try {
      final summary = await SubscriptionService.fetchSummary(
        forceRefresh: forceRefresh,
      );
      if (!mounted) return summary;
      setState(() {
        _subscriptionSummary = summary;
        _hasLoadedSubscriptionSummary = true;
        _subscriptionMessage = null;
      });
      return summary;
    } catch (_) {
      if (!mounted) return null;
      // Subscription endpoint failures are not actionable on this screen and
      // should never leak raw backend text to users.
      setState(() {
        _hasLoadedSubscriptionSummary = true;
        _subscriptionSummary = null;
      });
      return null;
    }
  }

  Future<void> _openUpgrade() async {
    await Navigator.of(context).push(
      PaywallRoute(
        builder: (_) => const PaywallScreen(reason: PaywallReason.proFeature),
      ),
    );
    if (mounted) {
      await _loadAccessData(forceRefresh: true);
    }
  }

  Future<void> _openSubscriptionManager() async {
    final summary = _subscriptionSummary;
    final productId = storeProductIdForSubscriptionPlan(
      summary?.plan ?? _usageStats?.subscriptionPlan,
    );
    final providerLabel =
        summary?.providerLabel ??
        (defaultTargetPlatform == TargetPlatform.android
            ? 'Google Play'
            : 'App Store');
    setState(() {
      _isOpeningSubscriptionManager = true;
      _subscriptionMessage = null;
    });

    try {
      await SubscriptionManagementPlatformService.openManageSubscriptions(
        productId: productId,
      );
      if (!mounted) return;
      setState(() {
        _isOpeningSubscriptionManager = false;
        _subscriptionMessage =
            'Subscription settings are handled by $providerLabel.';
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isOpeningSubscriptionManager = false;
        _subscriptionMessage =
            'Subscription settings are not available right now.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final stats = _usageStats;
    final showLoadingState =
        stats == null ||
        (_isLoadingAccess && widget.stats == null) ||
        (stats.isSubscribed &&
            _subscriptionSummary == null &&
            !_hasLoadedSubscriptionSummary);

    final model = _PlanUsageModel.from(
      stats: stats,
      summary: _subscriptionSummary,
      fallbackUsed: widget.used,
      fallbackTotal: widget.total,
    );

    return ScreenScaffold(
      header: AppHeader(
        showBackButton: true,
        title: 'Plan & usage',
        showBorder: false,
        onBack: () => Navigator.of(context).pop(),
        backgroundColor: context.appTheme.background,
      ),
      children: [
        Expanded(
          child: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            clipBehavior: Clip.none,
            child: AppPageContent(
              maxWidth: AppDimens.compactContentMaxWidth,
              minHorizontalPadding: AppDimens.gapL,
              maxHorizontalPadding: AppDimens.gapXL,
              child: AnimatedSwitcher(
                duration: AppMotion.fast,
                switchInCurve: AppMotion.standard,
                switchOutCurve: AppMotion.standard,
                child: showLoadingState
                    ? const _UsageDetailLoadingState()
                    : Column(
                        key: const ValueKey('usage-detail-content'),
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _UsageSummaryCard(model: model),
                          const SizedBox(height: 14),
                          if (model.isSubscribed)
                            _SubscribedPlanCard(
                              model: model,
                              isBusy: _isOpeningSubscriptionManager,
                              message: _subscriptionMessage,
                              onManageTap: _openSubscriptionManager,
                            )
                          else
                            _ProUpsellCard(
                              isExhausted: model.isExhausted,
                              onUpgradeTap: _openUpgrade,
                            ),
                        ],
                      ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _UsageDetailLoadingState extends StatelessWidget {
  const _UsageDetailLoadingState();

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;

    return Container(
      key: const ValueKey('usage-detail-loading'),
      padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 18),
      decoration: BoxDecoration(
        color: theme.card.withValues(alpha: theme.isDark ? 0.72 : 0.9),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: theme.isDark ? const Color(0x42FFFFFF) : theme.glassBorder,
          width: 0.9,
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          ShadLoader(size: 18, surface: false, color: theme.textPrimary),
          const SizedBox(width: 10),
          Text(
            'Loading plan details',
            style: AppTextStyles.body.copyWith(
              color: theme.textSecondary,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _PlanUsageModel {
  final String planLabel;
  final bool isSubscribed;
  final bool isLoading;
  final int used;
  final int limit;
  final int remaining;
  final DateTime? resetAt;

  const _PlanUsageModel({
    required this.planLabel,
    required this.isSubscribed,
    required this.isLoading,
    required this.used,
    required this.limit,
    required this.remaining,
    required this.resetAt,
  });

  bool get hasQuota => limit > 0;
  bool get isExhausted => !isSubscribed && hasQuota && remaining <= 0;
  double get progress => hasQuota ? (used / limit).clamp(0.0, 1.0) : 0.0;
  String get usedLabel => isSubscribed && !hasQuota && remaining >= 9999
      ? 'Admin unlimited access'
      : hasQuota
      ? '$used of $limit used'
      : 'Usage syncing';

  String get remainingHeadline {
    if (isSubscribed && !hasQuota && remaining >= 9999) {
      return 'Unlimited design generations';
    }
    if (isLoading && !hasQuota) return 'Checking your usage';
    if (isExhausted) return "You've used all $limit free design generations";
    if (isSubscribed) return '$remaining design generations left';
    return '$remaining free design generations left';
  }

  String? get resetLabel {
    final reset = resetAt;
    if (reset == null) return null;
    return 'Resets on ${DateFormatUtils.relative(reset)}';
  }

  static _PlanUsageModel from({
    required UsageStats? stats,
    required SubscriptionSummary? summary,
    required int fallbackUsed,
    required int fallbackTotal,
  }) {
    final isSubscribed =
        stats?.isSubscribed == true || summary?.isSubscribed == true;
    final isAdmin = stats?.isAdmin == true;
    final planLabel = isSubscribed
        ? (summary?.planLabel.trim().isNotEmpty == true
              ? '${summary!.planLabel} plan'
              : '${stats?.accessLabel ?? 'Pro'} plan')
        : 'Free plan';

    final rawLimit = isAdmin
        ? 0
        : stats?.activeGenerationLimit ?? fallbackTotal;
    final safeLimit = rawLimit < 0 ? 0 : rawLimit;
    final rawUsed = stats?.activeGenerationsUsed ?? fallbackUsed;
    final used = safeLimit > 0 ? rawUsed.clamp(0, safeLimit).toInt() : 0;
    final rawRemaining = stats?.activeGenerationsRemaining;
    final remaining = isAdmin
        ? 9999
        : safeLimit > 0
        ? (rawRemaining ?? (safeLimit - used)).clamp(0, safeLimit).toInt()
        : 0;

    return _PlanUsageModel(
      planLabel: planLabel,
      isSubscribed: isSubscribed,
      isLoading: stats == null,
      used: used,
      limit: safeLimit,
      remaining: remaining,
      resetAt: stats?.usageResetAt,
    );
  }
}

class _UsageSummaryCard extends StatelessWidget {
  final _PlanUsageModel model;

  const _UsageSummaryCard({required this.model});

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final secondaryText = model.isExhausted
        ? 'Upgrade to continue creating designs.'
        : model.usedLabel;

    return _AccessGlassSurface(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            model.planLabel,
            style: AppTextStyles.caption.copyWith(
              color: theme.textSecondary,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            model.remainingHeadline,
            style: AppTextStyles.title.copyWith(
              color: theme.textPrimary,
              fontWeight: FontWeight.w800,
              height: 1.08,
            ),
          ),
          const SizedBox(height: 12),
          Semantics(
            label: model.hasQuota
                ? '${model.used} of ${model.limit} design generations used'
                : 'Design generation usage is syncing',
            child: _UsageSegmentBar(
              used: model.used,
              limit: model.limit,
              progress: model.progress,
              isExhausted: model.isExhausted,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: Text(
                  secondaryText,
                  style: AppTextStyles.label.copyWith(
                    color: theme.textSecondary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              if (model.resetLabel != null) ...[
                const SizedBox(width: 10),
                Flexible(
                  child: Text(
                    model.resetLabel!,
                    textAlign: TextAlign.end,
                    style: AppTextStyles.caption.copyWith(
                      color: theme.textMuted,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _UsageSegmentBar extends StatelessWidget {
  final int used;
  final int limit;
  final double progress;
  final bool isExhausted;

  const _UsageSegmentBar({
    required this.used,
    required this.limit,
    required this.progress,
    required this.isExhausted,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final showSegments = limit > 0 && limit <= 6;
    final activeColor = isExhausted ? theme.destructive : theme.textPrimary;
    final inactiveColor = theme.border.withValues(alpha: 0.72);

    if (showSegments) {
      return Row(
        children: List.generate(limit, (index) {
          final isUsed = index < used;
          return Expanded(
            child: Padding(
              padding: EdgeInsets.only(right: index == limit - 1 ? 0 : 6),
              child: AnimatedContainer(
                duration: AppMotion.fast,
                curve: AppMotion.emphasize,
                height: 8,
                decoration: BoxDecoration(
                  color: isUsed ? activeColor : inactiveColor,
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
            ),
          );
        }),
      );
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(99),
      child: SizedBox(
        height: 8,
        child: Stack(
          fit: StackFit.expand,
          children: [
            ColoredBox(color: inactiveColor),
            FractionallySizedBox(
              alignment: Alignment.centerLeft,
              widthFactor: progress,
              child: ColoredBox(color: activeColor),
            ),
          ],
        ),
      ),
    );
  }
}

class _ProUpsellCard extends StatelessWidget {
  final bool isExhausted;
  final VoidCallback onUpgradeTap;

  const _ProUpsellCard({required this.isExhausted, required this.onUpgradeTap});

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;

    return _AccessGlassSurface(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Unlock more with Pro',
            style: AppTextStyles.subheading.copyWith(
              color: theme.textPrimary,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            isExhausted
                ? 'Upgrade to continue creating designs.'
                : 'Create more concepts, use Reimagine, and get furniture suggestions.',
            style: AppTextStyles.body.copyWith(
              color: theme.textSecondary,
              height: 1.36,
            ),
          ),
          const SizedBox(height: 16),
          const _BenefitRow(
            icon: HugeIcons.strokeRoundedSparkles,
            label: 'More design generations',
          ),
          const SizedBox(height: 10),
          const _BenefitRow(
            icon: HugeIcons.strokeRoundedRefresh,
            label: 'Reimagine your room',
          ),
          const SizedBox(height: 10),
          const _BenefitRow(
            icon: HugeIcons.strokeRoundedSofa01,
            label: 'Furniture suggestions',
          ),
          const SizedBox(height: 18),
          Semantics(
            button: true,
            label: 'View Pro plans',
            child: LiquidGlassCtaButton(
              text: 'View Pro plans',
              icon: HugeIcons.strokeRoundedArrowRight01,
              onTap: onUpgradeTap,
              height: 50,
              borderRadius: 22,
              solidFill: true,
            ),
          ),
          const SizedBox(height: 8),
          Center(
            child: Text(
              'Monthly and annual options',
              style: AppTextStyles.caption.copyWith(
                color: theme.textMuted,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SubscribedPlanCard extends StatelessWidget {
  final _PlanUsageModel model;
  final bool isBusy;
  final String? message;
  final VoidCallback onManageTap;

  const _SubscribedPlanCard({
    required this.model,
    required this.isBusy,
    required this.message,
    required this.onManageTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;

    return _AccessGlassSurface(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Your Pro benefits',
            style: AppTextStyles.subheading.copyWith(
              color: theme.textPrimary,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 12),
          const _BenefitRow(
            icon: HugeIcons.strokeRoundedSparkles,
            label: 'More design generations',
          ),
          const SizedBox(height: 10),
          const _BenefitRow(
            icon: HugeIcons.strokeRoundedRefresh,
            label: 'Reimagine your room',
          ),
          const SizedBox(height: 10),
          const _BenefitRow(
            icon: HugeIcons.strokeRoundedSofa01,
            label: 'Furniture suggestions',
          ),
          if (message != null && message!.trim().isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(
              message!,
              style: AppTextStyles.caption.copyWith(color: theme.textSecondary),
            ),
          ],
          const SizedBox(height: 18),
          Semantics(
            button: true,
            label: 'Manage subscription',
            child: LiquidGlassCtaButton(
              text: isBusy ? 'Opening...' : 'Manage subscription',
              onTap: isBusy ? null : onManageTap,
              height: 50,
              borderRadius: 22,
              solidFill: true,
            ),
          ),
        ],
      ),
    );
  }
}

class _BenefitRow extends StatelessWidget {
  final List<List<dynamic>> icon;
  final String label;

  const _BenefitRow({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;

    return Row(
      children: [
        Container(
          width: 30,
          height: 30,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: theme.textPrimary.withValues(
              alpha: theme.isDark ? 0.16 : 0.06,
            ),
            border: Border.all(
              color: theme.isDark
                  ? const Color(0x30FFFFFF)
                  : const Color(0xE6FFFFFF),
              width: 0.8,
            ),
          ),
          child: Center(
            child: HugeIcon(icon: icon, size: 16, color: theme.textPrimary),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            label,
            style: AppTextStyles.body.copyWith(
              color: theme.textPrimary,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}

class _AccessGlassSurface extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;

  const _AccessGlassSurface({
    required this.child,
    this.padding = EdgeInsets.zero,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    const radius = 24.0;

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        boxShadow: [
          BoxShadow(
            color: theme.shadow.withValues(alpha: theme.isDark ? 0.3 : 0.06),
            blurRadius: theme.isDark ? 22 : 18,
            offset: const Offset(0, 7),
          ),
        ],
      ),
      foregroundDecoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(
          color: theme.isDark ? const Color(0x42FFFFFF) : theme.glassBorder,
          width: 0.9,
        ),
      ),
      child: LiquidGlass.withOwnLayer(
        settings: LiquidGlassSettings(
          thickness: theme.isDark ? 24 : 18,
          blur: theme.isDark ? 20 : 18,
          glassColor: theme.isDark
              ? const Color(0x24000000)
              : const Color(0x72FFFFFF),
          lightIntensity: theme.glassLightIntensity,
          ambientStrength: theme.isDark ? 0.5 : theme.glassAmbientStrength,
          saturation: theme.isDark ? 1.1 : 1.18,
        ),
        shape: const LiquidRoundedSuperellipse(borderRadius: radius),
        clipBehavior: Clip.antiAlias,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(radius),
          child: Padding(padding: padding, child: child),
        ),
      ),
    );
  }
}
