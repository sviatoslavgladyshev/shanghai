import 'package:flutter/cupertino.dart';

import '../../../core/config/legal_config.dart';
import '../../../core/theme/theme.dart';
import '../../../core/utils/external_link_launcher.dart';
import '../../../data/pricing_data.dart';
import '../../../services/purchase_service.dart';
import '../../../services/subscription_management_platform_service.dart';
import '../../../services/subscription_service.dart';
import '../../../services/usage_service.dart';
import '../../widgets/buttons/back_button.dart';
import '../../widgets/buttons/liquid_glass_cta_button.dart';
import '../../widgets/cards/pricing_card.dart';
import '../../widgets/misc/logo_ateno.dart';

enum PaywallReason {
  general,
  freeLimitReached,
  proFeature,
  monthlyLimitReached,
}

class PaywallScreen extends StatefulWidget {
  final VoidCallback? onComplete;
  final PaywallReason reason;
  final bool showCloseButton;

  const PaywallScreen({
    super.key,
    this.onComplete,
    this.reason = PaywallReason.general,
    this.showCloseButton = true,
  });

  @override
  State<PaywallScreen> createState() => _PaywallScreenState();
}

class _PaywallScreenState extends State<PaywallScreen> {
  final PurchaseService _purchaseService = PurchaseService.instance;
  late PricingPlan _selectedPlan;
  SubscriptionSummary? _subscriptionSummary;
  String? _legalMessage;
  bool _liveGlassEnabled = false;

  @override
  void initState() {
    super.initState();
    _selectedPlan = paywallPlans.first;
    final cachedSummary = SubscriptionService.cachedSummary;
    if (cachedSummary != null) {
      _subscriptionSummary = cachedSummary;
    }
    _purchaseService.addListener(_handlePurchaseStateChanged);
    SubscriptionService.notifier.addListener(_handleSubscriptionUpdated);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Future<void>.delayed(AppMotion.medium + AppMotion.micro, () {
        if (!mounted) return;
        setState(() => _liveGlassEnabled = true);
      });
      Future<void>.delayed(AppMotion.medium, () {
        if (!mounted) return;
        _loadSubscriptionSummary();
      });
    });
  }

  @override
  void dispose() {
    _purchaseService.removeListener(_handlePurchaseStateChanged);
    SubscriptionService.notifier.removeListener(_handleSubscriptionUpdated);
    super.dispose();
  }

  void _handleSubscriptionUpdated() {
    final summary = SubscriptionService.cachedSummary;
    if (!mounted ||
        summary == null ||
        identical(summary, _subscriptionSummary)) {
      return;
    }
    setState(() => _subscriptionSummary = summary);
  }

  void _handlePurchaseStateChanged() {
    if (!mounted) return;
    if (_purchaseService.state == PurchaseFlowState.purchased) {
      _dismiss(context);
    } else {
      setState(() {});
    }
  }

  void _dismiss(BuildContext context) {
    if (widget.onComplete != null) {
      widget.onComplete!();
    } else {
      Navigator.of(context).pop();
    }
  }

  Future<void> _handlePurchase(PricingPlan plan) {
    return _purchaseService.buy(plan);
  }

  Future<void> _handleRestorePurchases() {
    return _purchaseService.restore();
  }

  Future<void> _loadSubscriptionSummary({bool forceRefresh = false}) async {
    try {
      final summary = await SubscriptionService.fetchSummary(
        forceRefresh: forceRefresh,
      );
      if (!mounted) return;
      setState(() {
        _subscriptionSummary = summary;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _subscriptionSummary = null;
      });
    }
  }

  Future<void> _openSubscriptionManagement() async {
    final summary = _subscriptionSummary;
    if (summary == null) return;
    await SubscriptionManagementPlatformService.openManageSubscriptions(
      productId: _productIdForSummary(summary),
    );
  }

  Future<void> _openLegalUrl(String url) async {
    final opened = await ExternalLinkLauncher.open(url);
    if (!mounted) return;

    setState(() {
      _legalMessage = opened
          ? null
          : 'Unable to open legal document right now. Please try again.';
    });
  }

  String get _headline {
    switch (widget.reason) {
      case PaywallReason.freeLimitReached:
        return 'Keep designing with Pro';
      case PaywallReason.proFeature:
        return 'Unlock Ateno Pro';
      case PaywallReason.monthlyLimitReached:
        return 'Monthly generations used';
      case PaywallReason.general:
        return 'Unlock Ateno Pro';
    }
  }

  String get _bodyCopy {
    final proLimit = UsageService.liveProGenerationLimit;
    switch (widget.reason) {
      case PaywallReason.freeLimitReached:
        return 'Upgrade for Reimagine and $proLimit Pro generations each month.';
      case PaywallReason.proFeature:
        return 'Reimagine gets you ${UsageService.liveReimagineConceptsPerRun} design concepts per room in one run.';
      case PaywallReason.monthlyLimitReached:
        return 'Your $proLimit monthly Pro generations are used up. Upgrade to continue.';
      case PaywallReason.general:
        return 'Reimagine, $proLimit monthly generations, and curated furniture picks.';
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final text = context.appText;

    final selectedPlan = _planWithStorePrice(_selectedPlan);

    final annualPlan = _planWithStorePrice(
      paywallPlans.firstWhere((plan) => plan.id == 'annual'),
    );

    final monthlyPlan = _planWithStorePrice(
      paywallPlans.firstWhere((plan) => plan.id == 'monthly'),
    );
    final currentPlan = _subscriptionSummary;
    final isSubscribed = currentPlan?.isSubscribed == true;
    final primaryCtaText = isSubscribed
        ? currentPlan!.manageTitle
        : selectedPlan.hasTrial && selectedPlan.trialLengthDays != null
        ? 'Start ${selectedPlan.trialLengthDays}-day free trial'
        : 'Subscribe to ${selectedPlan.title}';

    return Container(
      color: theme.background,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // ── Header ──────────────────────────────────────────
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    widget.showCloseButton
                        ? Padding(
                            padding: const EdgeInsets.only(left: 8),
                            child: AppBackButton(
                              onTap: () => _dismiss(context),
                            ),
                          )
                        : const SizedBox(width: 44),
                    const AtenoLogo(size: 32),
                    const SizedBox(width: 44),
                  ],
                ),
              ),

              const SizedBox(height: 8),

              // ── Title + subtitle ────────────────────────────────
              Text(
                _headline,
                style: text.screenTitle.copyWith(
                  fontSize: 22,
                  color: theme.textPrimary,
                ),
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),

              const SizedBox(height: 4),

              Text(
                _bodyCopy,
                style: text.body.copyWith(
                  fontSize: 13,
                  color: theme.textSecondary,
                ),
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),

              const SizedBox(height: 8),

              // ── Pricing cards ────────────────────────────────────
              // top padding absorbs the badge that floats 14 px above the card
              Padding(
                padding: const EdgeInsets.only(top: 14),
                child: PricingCard(
                  plan: annualPlan,
                  isSelected: _selectedPlan.id == annualPlan.id,
                  liveGlass: _liveGlassEnabled,
                  onTap: () => setState(() => _selectedPlan = annualPlan),
                ),
              ),

              const SizedBox(height: 8),

              // top padding absorbs the trial badge on monthly
              Padding(
                padding: const EdgeInsets.only(top: 14),
                child: PricingCard(
                  plan: monthlyPlan,
                  isSelected: _selectedPlan.id == monthlyPlan.id,
                  liveGlass: _liveGlassEnabled,
                  onTap: () => setState(() => _selectedPlan = monthlyPlan),
                ),
              ),

              const Spacer(),

              // ── CTA ──────────────────────────────────────────────
              LiquidGlassCtaButton(
                text: primaryCtaText,
                light: theme.isDark,
                borderRadius: 26,
                solidFill: true,
                opaqueFill: true,
                liveGlass: _liveGlassEnabled,
                isLoading:
                    _purchaseService.state == PurchaseFlowState.purchasing,
                onTap: _purchaseService.isBusy
                    ? null
                    : isSubscribed
                    ? _openSubscriptionManagement
                    : () => _handlePurchase(_selectedPlan),
              ),

              const SizedBox(height: 10),

              // ── Fine print ────────────────────────────────────────
              Wrap(
                alignment: WrapAlignment.center,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    isSubscribed
                        ? currentPlan!.manageMessage
                        : selectedPlan.hasTrial &&
                              selectedPlan.trialLengthDays != null
                        ? '${selectedPlan.trialLengthDays}-day free trial, then auto-renews. '
                        : 'Auto-renews unless cancelled. ',
                    style: text.caption.copyWith(color: theme.textSecondary),
                    textAlign: TextAlign.center,
                  ),
                  GestureDetector(
                    onTap: () => _openLegalUrl(LegalConfig.termsOfUseUrl),
                    child: Text(
                      'Terms',
                      style: text.caption.copyWith(
                        color: theme.textSecondary,
                        decoration: TextDecoration.underline,
                        decorationColor: theme.textSecondary,
                      ),
                    ),
                  ),
                  Text(
                    ' · ',
                    style: text.caption.copyWith(color: theme.textSecondary),
                  ),
                  GestureDetector(
                    onTap: () => _openLegalUrl(LegalConfig.privacyPolicyUrl),
                    child: Text(
                      'Privacy',
                      style: text.caption.copyWith(
                        color: theme.textSecondary,
                        decoration: TextDecoration.underline,
                        decorationColor: theme.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),

              if (_legalMessage != null) ...[
                const SizedBox(height: 4),
                Text(
                  _legalMessage!,
                  style: text.caption.copyWith(color: theme.destructive),
                  textAlign: TextAlign.center,
                ),
              ],

              const SizedBox(height: 12),

              // ── Restore Purchases ─────────────────────────────────
              GestureDetector(
                onTap: _purchaseService.isBusy ? null : _handleRestorePurchases,
                child: Center(
                  child: _purchaseService.state == PurchaseFlowState.restoring
                      ? const CupertinoActivityIndicator()
                      : Text(
                          'Restore Purchases',
                          style: text.body.copyWith(
                            color: theme.textPrimary,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                ),
              ),

              if (_purchaseService.message != null) ...[
                const SizedBox(height: 6),
                Text(
                  _purchaseService.message!,
                  style: text.caption.copyWith(
                    color: _purchaseService.state == PurchaseFlowState.error
                        ? theme.destructive
                        : theme.textSecondary,
                  ),
                  textAlign: TextAlign.center,
                ),
              ],

              SizedBox(height: MediaQuery.paddingOf(context).bottom / 2 + 14),
            ],
          ),
        ),
      ),
    );
  }

  PricingPlan _planWithStorePrice(PricingPlan plan) {
    final product = _purchaseService.productForPlan(plan);
    if (product == null) return plan;
    return plan.copyWith(price: product.price);
  }

  String? _productIdForSummary(SubscriptionSummary summary) {
    return storeProductIdForSubscriptionPlan(summary.plan);
  }
}
