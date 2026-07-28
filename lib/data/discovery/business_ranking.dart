import 'dart:math' as math;

import '../../features/discovery/discovery_interests.dart';
import 'business.dart';

/// Mirrors backend `business-ranking.ts` consumer weights (deterministic, no ML).
const double kCityMatchWeight = 3.0;
const double kCategoryAffinityWeight = 2.0;
const double kBayesianRatingWeight = 1.5;
const double kLikesWeight = 1.0;
const double kHasCouponWeight = 0.8;
const double kVerifiedWeight = 0.5;
const double kInventoryWeight = 0.3;
const double kAgePenaltyPerMonth = 0.05;
const double kCtr7dWeight = 1.2;
const double kConvertRate7dWeight = 1.0;
const double kVelocity7dWeight = 0.8;

const double kBayesianPrior = 4.0;
const double kBayesianM = 5;

double bayesianRating(double rating, int reviewCount) {
  final n = reviewCount < 0 ? 0 : reviewCount;
  return (n / (n + kBayesianM)) * rating +
      (kBayesianM / (n + kBayesianM)) * kBayesianPrior;
}

bool cityMatches(String? a, String? b) {
  final left = (a ?? '').trim().toLowerCase();
  final right = (b ?? '').trim().toLowerCase();
  if (left.isEmpty || right.isEmpty) return false;
  return left == right || left.contains(right) || right.contains(left);
}

double categoryAffinity(String category, Set<String> preferred) {
  final needle = category.trim().toLowerCase();
  if (needle.isEmpty || preferred.isEmpty) return 0;
  final prefs = expandInterestTokens(preferred);
  if (prefs.contains(needle)) return 1.0;
  for (final token in prefs) {
    if (token.isEmpty) continue;
    if (needle.contains(token) || token.contains(needle)) return 1.0;
  }
  return 0.0;
}

double ctrRate(int clicks, int impressions) {
  if (impressions <= 0) return 0;
  final rate = clicks / impressions;
  return rate > 1 ? 1.0 : (rate < 0 ? 0.0 : rate);
}

double convertRate(int converts, int clicks, int impressions) {
  final denom = clicks > 0 ? clicks : impressions;
  if (denom <= 0) return 0;
  final rate = converts / denom;
  return rate > 1 ? 1.0 : (rate < 0 ? 0.0 : rate);
}

double scoreConsumerBusiness(
  Business business, {
  String? preferredCity,
  Set<String> preferredCategories = const {},
}) {
  final hasCoupon = business.tags.any((t) => t.toLowerCase().contains('купон'));
  final hasInventory = business.tags.any((t) {
    final lower = t.toLowerCase();
    return lower.contains('забронировать') ||
        lower.contains('каталог') ||
        lower.contains('меню');
  });
  final ctr = ctrRate(business.clicks7d, business.impressions7d);
  final conv = convertRate(
    business.converts7d,
    business.clicks7d,
    business.impressions7d,
  );
  final velocity = business.velocity7d > 0
      ? business.velocity7d
      : math.log(1 + business.converts7d + business.likeCount * 0.25);
  return kCityMatchWeight * (cityMatches(business.city, preferredCity) ? 1 : 0) +
      kCategoryAffinityWeight *
          categoryAffinity(business.category, preferredCategories) +
      kBayesianRatingWeight *
          bayesianRating(business.rating, business.reviewCount) +
      kLikesWeight * math.log(1 + business.likeCount.toDouble()) +
      kHasCouponWeight * (hasCoupon ? 1 : 0) +
      kVerifiedWeight *
          (business.verification == VerificationStatus.verified ? 1 : 0) +
      kInventoryWeight * (hasInventory ? 1 : 0) +
      kCtr7dWeight * ctr +
      kConvertRate7dWeight * conv +
      kVelocity7dWeight * velocity -
      kAgePenaltyPerMonth * 0; // createdAt not on Business model; server applies
}

List<Business> rankBusinesses(
  Iterable<Business> items, {
  String? preferredCity,
  Set<String> preferredCategories = const {},
}) {
  final scored = items
      .map(
        (b) => (
          business: b,
          score: b.score ??
              scoreConsumerBusiness(
                b,
                preferredCity: preferredCity,
                preferredCategories: preferredCategories,
              ),
        ),
      )
      .toList();
  scored.sort((a, b) => b.score.compareTo(a.score));
  return scored.map((e) => e.business).toList(growable: false);
}
