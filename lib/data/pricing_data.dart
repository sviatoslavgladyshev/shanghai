import 'package:flutter/widgets.dart';
import 'package:hugeicons/hugeicons.dart';
import '../core/theme/colors.dart';
import '../services/usage_service.dart';

class PaywallFeature {
  final Widget Function(BuildContext) icon;
  final String label;

  const PaywallFeature({required this.icon, required this.label});
}

/// Built fresh on each read (not a `const`/cached list) so it always
/// reflects the latest fetched usage stats rather than whatever was live the
/// first time this was accessed.
List<PaywallFeature> get paywallFeatures => [
  PaywallFeature(
    icon: (ctx) => HugeIcon(
      icon: HugeIcons.strokeRoundedSparkles,
      size: 14,
      color: IconTheme.of(ctx).color ?? AppColors.accent,
    ),
    label: 'Full room analysis & 3D model',
  ),
  PaywallFeature(
    icon: (ctx) => HugeIcon(
      icon: HugeIcons.strokeRoundedSofa01,
      size: 14,
      color: IconTheme.of(ctx).color ?? AppColors.accent,
    ),
    label: 'Curated furniture picks',
  ),
  PaywallFeature(
    icon: (ctx) => HugeIcon(
      icon: HugeIcons.strokeRoundedStars,
      size: 14,
      color: IconTheme.of(ctx).color ?? AppColors.accent,
    ),
    label:
        'Reimagine — ${UsageService.liveReimagineConceptsPerRun} design concepts per run',
  ),
  PaywallFeature(
    icon: (ctx) => HugeIcon(
      icon: HugeIcons.strokeRoundedRefresh,
      size: 14,
      color: IconTheme.of(ctx).color ?? AppColors.accent,
    ),
    label: '${UsageService.liveProGenerationLimit} Pro generations per month',
  ),
];

class PricingPlan {
  final String id;
  final String productId;
  final String title;
  final String price;
  final String billingPeriod;
  final String? description;
  final String? highlightLabel;
  final String? savingsBadge;
  final String? footerNote;
  final bool hasTrial;
  final int? trialLengthDays;

  const PricingPlan({
    required this.id,
    required this.productId,
    required this.title,
    required this.price,
    required this.billingPeriod,
    this.description,
    this.highlightLabel,
    this.savingsBadge,
    this.footerNote,
    this.hasTrial = false,
    this.trialLengthDays,
  });

  PricingPlan copyWith({String? price, String? billingPeriod}) {
    return PricingPlan(
      id: id,
      productId: productId,
      title: title,
      price: price ?? this.price,
      billingPeriod: billingPeriod ?? this.billingPeriod,
      description: description,
      highlightLabel: highlightLabel,
      savingsBadge: savingsBadge,
      footerNote: footerNote,
      hasTrial: hasTrial,
      trialLengthDays: trialLengthDays,
    );
  }

  /// Per-month equivalent for annual plans, derived from [price]. Returns null
  /// for non-annual plans. Preserves the currency prefix from the price string
  /// so it stays correct when the App Store overrides the price.
  String? get perMonthEquivalent {
    if (billingPeriod != '/ year') return null;
    final match = RegExp(r'^([^\d]*)(\d+(?:\.\d+)?)').firstMatch(price);
    if (match == null) return null;
    final prefix = match.group(1) ?? '';
    final amount = double.tryParse(match.group(2) ?? '');
    if (amount == null) return null;
    return '$prefix${(amount / 12).toStringAsFixed(2)}/mo';
  }
}

const List<PricingPlan> paywallPlans = [
  PricingPlan(
    id: 'annual',
    productId: 'ateno_pro_annual',
    title: 'Annual Plan',
    price: '\$169.99',
    billingPeriod: '/ year',
    savingsBadge: 'Save 17%',
    hasTrial: true,
    trialLengthDays: 7,
  ),
  PricingPlan(
    id: 'monthly',
    productId: 'ateno_pro_monthly',
    title: 'Monthly Plan',
    price: '\$16.99',
    billingPeriod: '/ month',
  ),
  PricingPlan(
    id: 'free',
    productId: 'ateno_free',
    title: 'Free',
    price: '\$0',
    billingPeriod: '/ month',
    description: 'Limited Refine designs with no Pro generation access.',
    hasTrial: false,
  ),
];

/// Resolves backend plan names and store product IDs to the product configured
/// in App Store Connect and Google Play Console.
String? storeProductIdForSubscriptionPlan(String? value) {
  final normalized = value?.trim().toLowerCase();
  if (normalized == null || normalized.isEmpty) return null;

  for (final plan in paywallPlans) {
    if (plan.productId == normalized) return plan.productId;
  }

  if (normalized.contains('annual') || normalized.contains('yearly')) {
    return 'ateno_pro_annual';
  }
  if (normalized == 'pro' || normalized.contains('monthly')) {
    return 'ateno_pro_monthly';
  }
  return null;
}
