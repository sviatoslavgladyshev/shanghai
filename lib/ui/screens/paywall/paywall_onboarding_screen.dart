import 'dart:async';

import 'package:flutter/cupertino.dart';

import '../../../core/config/legal_config.dart';
import '../../../core/theme/theme.dart';
import '../../../core/utils/external_link_launcher.dart';
import '../../../data/pricing_data.dart';
import '../../../services/purchase_service.dart';
import '../../../services/usage_service.dart';
import '../../widgets/buttons/liquid_glass_cta_button.dart';
import '../../widgets/cards/pricing_card.dart';
import '../../widgets/misc/logo_ateno.dart';

class PaywallOnboardingScreen extends StatefulWidget {
  final VoidCallback onComplete;

  const PaywallOnboardingScreen({super.key, required this.onComplete});

  @override
  State<PaywallOnboardingScreen> createState() =>
      _PaywallOnboardingScreenState();
}

class _PaywallOnboardingScreenState extends State<PaywallOnboardingScreen> {
  late PricingPlan _selectedPlan;
  final PurchaseService _purchaseService = PurchaseService.instance;
  String? _legalMessage;

  @override
  void initState() {
    super.initState();
    _selectedPlan = paywallPlans.first;
    _purchaseService.addListener(_handlePurchaseStateChanged);
  }

  @override
  void dispose() {
    _purchaseService.removeListener(_handlePurchaseStateChanged);
    super.dispose();
  }

  void _handlePurchaseStateChanged() {
    if (!mounted) return;
    if (_purchaseService.state == PurchaseFlowState.purchased) {
      widget.onComplete();
    } else {
      setState(() {});
    }
  }

  Future<void> _handlePurchase(PricingPlan plan) {
    return _purchaseService.buy(plan);
  }

  Future<void> _handleRestorePurchases() {
    return _purchaseService.restore();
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

  PricingPlan _planWithStorePrice(PricingPlan plan) {
    final product = _purchaseService.productForPlan(plan);
    if (product == null) return plan;
    return plan.copyWith(price: product.price);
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

    final primaryCtaText =
        selectedPlan.hasTrial && selectedPlan.trialLengthDays != null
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
              const Padding(
                padding: EdgeInsets.only(top: 8),
                child: Center(child: AtenoLogo(size: 32)),
              ),

              const SizedBox(height: 12),

              // ── Title + subtitle ────────────────────────────────
              Text(
                'Unlock Ateno Pro',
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
                'Reimagine your room — ${UsageService.liveReimagineConceptsPerRun} concepts per run, '
                '${UsageService.liveProGenerationLimit} generations a month.',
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
              Padding(
                padding: const EdgeInsets.only(top: 14),
                child: PricingCard(
                  plan: annualPlan,
                  isSelected: _selectedPlan.id == annualPlan.id,
                  onTap: () => setState(() => _selectedPlan = annualPlan),
                ),
              ),

              const SizedBox(height: 8),

              Padding(
                padding: const EdgeInsets.only(top: 14),
                child: PricingCard(
                  plan: monthlyPlan,
                  isSelected: _selectedPlan.id == monthlyPlan.id,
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
                isLoading:
                    _purchaseService.state == PurchaseFlowState.purchasing,
                onTap: _purchaseService.isBusy
                    ? null
                    : () => unawaited(_handlePurchase(_selectedPlan)),
              ),

              const SizedBox(height: 10),

              // ── Fine print ────────────────────────────────────────
              Wrap(
                alignment: WrapAlignment.center,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    selectedPlan.hasTrial &&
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
                onTap: _purchaseService.isBusy
                    ? null
                    : () => unawaited(_handleRestorePurchases()),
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

              SizedBox(height: MediaQuery.paddingOf(context).bottom / 2 + 17),
            ],
          ),
        ),
      ),
    );
  }
}
