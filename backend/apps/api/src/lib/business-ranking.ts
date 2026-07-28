import {
  categoryMatchesInterest,
  expandInterestTokens,
} from "./discovery-interests.js";

/** Deterministic business ranking for consumer directory and B2B peer suggestions. */

export const CONSUMER_WEIGHTS = {
  cityMatch: 3.0,
  categoryAffinity: 2.0,
  bayesianRating: 1.5,
  likes: 1.0,
  hasCoupon: 0.8,
  verified: 0.5,
  inventory: 0.3,
  agePenaltyPerMonth: 0.05,
  ctr7d: 1.2,
  convertRate7d: 1.0,
  velocity7d: 0.8,
} as const;

export const B2B_WEIGHTS = {
  sameCity: 2.5,
  sameCategory: 2.0,
  peerBayesian: 2.0,
  peerLikes: 1.0,
  priorConversation: 1.5,
  consumerTrust: 0.5,
  consumerVelocity: 0.4,
} as const;

export const BAYESIAN_PRIOR = 4.0;
export const BAYESIAN_M = 5;

/** Dampen extreme ratings with few reviews. */
export function bayesianRating(
  rating: number,
  reviewCount: number,
  prior = BAYESIAN_PRIOR,
  m = BAYESIAN_M,
): number {
  const n = Math.max(0, reviewCount);
  const r = Number.isFinite(rating) ? rating : 0;
  return (n / (n + m)) * r + (m / (n + m)) * prior;
}

export function categoryAffinity(
  businessCategory: string | null | undefined,
  preferredCategories: ReadonlySet<string> | readonly string[],
): number {
  const prefs = expandInterestTokens(preferredCategories);
  return categoryMatchesInterest(businessCategory, prefs) ? 1 : 0;
}

export function cityMatches(
  businessCity: string | null | undefined,
  preferredCity: string | null | undefined,
): boolean {
  const a = (businessCity ?? "").trim().toLowerCase();
  const b = (preferredCity ?? "").trim().toLowerCase();
  if (!a || !b) return false;
  return a === b || a.includes(b) || b.includes(a);
}

/** Click-through rate over a window; impressions floor avoids div-by-zero. */
export function ctrRate(clicks: number, impressions: number): number {
  const i = Math.max(0, impressions);
  const c = Math.max(0, clicks);
  if (i <= 0) return 0;
  return Math.min(1, c / i);
}

/** Convert rate vs clicks (fallback impressions). */
export function convertRate(converts: number, clicks: number, impressions = 0): number {
  const denom = Math.max(0, clicks) > 0 ? Math.max(0, clicks) : Math.max(0, impressions);
  if (denom <= 0) return 0;
  return Math.min(1, Math.max(0, converts) / denom);
}

export type ConsumerRankInput = {
  city?: string | null;
  category?: string | null;
  rating?: number | null;
  reviewCount?: number | null;
  likeCount?: number | null;
  couponsCount?: number | null;
  servicesCount?: number | null;
  catalogsCount?: number | null;
  verificationState?: string | null;
  createdAt?: Date | string | null;
  preferredCity?: string | null;
  preferredCategories?: ReadonlySet<string> | readonly string[];
  impressions7d?: number | null;
  clicks7d?: number | null;
  converts7d?: number | null;
  velocity7d?: number | null;
};

export function scoreConsumerBusiness(input: ConsumerRankInput): number {
  const ageDays = ageInDays(input.createdAt);
  const impressions = Number(input.impressions7d ?? 0);
  const clicks = Number(input.clicks7d ?? 0);
  const converts = Number(input.converts7d ?? 0);
  const ctr = ctrRate(clicks, impressions);
  const conv = convertRate(converts, clicks, impressions);
  const velocity =
    input.velocity7d != null && Number.isFinite(Number(input.velocity7d))
      ? Math.max(0, Number(input.velocity7d))
      : Math.log1p(converts + Number(input.likeCount ?? 0) * 0.25);
  return (
    CONSUMER_WEIGHTS.cityMatch *
      (cityMatches(input.city, input.preferredCity) ? 1 : 0) +
    CONSUMER_WEIGHTS.categoryAffinity *
      categoryAffinity(input.category, input.preferredCategories ?? []) +
    CONSUMER_WEIGHTS.bayesianRating *
      bayesianRating(Number(input.rating ?? 0), Number(input.reviewCount ?? 0)) +
    CONSUMER_WEIGHTS.likes * Math.log1p(Number(input.likeCount ?? 0)) +
    CONSUMER_WEIGHTS.hasCoupon * (Number(input.couponsCount ?? 0) > 0 ? 1 : 0) +
    CONSUMER_WEIGHTS.verified *
      ((input.verificationState ?? "").toUpperCase() === "APPROVED" ? 1 : 0) +
    CONSUMER_WEIGHTS.inventory *
      (Number(input.servicesCount ?? 0) > 0 || Number(input.catalogsCount ?? 0) > 0
        ? 1
        : 0) +
    CONSUMER_WEIGHTS.ctr7d * ctr +
    CONSUMER_WEIGHTS.convertRate7d * conv +
    CONSUMER_WEIGHTS.velocity7d * velocity -
    CONSUMER_WEIGHTS.agePenaltyPerMonth * (ageDays / 30)
  );
}

export type B2bRankInput = {
  city?: string | null;
  category?: string | null;
  peerRating?: number | null;
  peerReviewCount?: number | null;
  peerLikeCount?: number | null;
  rating?: number | null;
  reviewCount?: number | null;
  actingCity?: string | null;
  actingCategory?: string | null;
  hadB2bConversation?: boolean;
  velocity7d?: number | null;
};

export function scoreB2bPeer(input: B2bRankInput): number {
  const velocity = Math.max(0, Number(input.velocity7d ?? 0));
  return (
    B2B_WEIGHTS.sameCity * (cityMatches(input.city, input.actingCity) ? 1 : 0) +
    B2B_WEIGHTS.sameCategory *
      (categoryAffinity(input.category, input.actingCategory ? [input.actingCategory] : [])) +
    B2B_WEIGHTS.peerBayesian *
      bayesianRating(Number(input.peerRating ?? 0), Number(input.peerReviewCount ?? 0)) +
    B2B_WEIGHTS.peerLikes * Math.log1p(Number(input.peerLikeCount ?? 0)) +
    B2B_WEIGHTS.priorConversation * (input.hadB2bConversation ? 1 : 0) +
    B2B_WEIGHTS.consumerTrust *
      bayesianRating(Number(input.rating ?? 0), Number(input.reviewCount ?? 0)) +
    B2B_WEIGHTS.consumerVelocity * velocity
  );
}

function ageInDays(createdAt?: Date | string | null): number {
  if (!createdAt) return 0;
  const then = createdAt instanceof Date ? createdAt : new Date(createdAt);
  if (Number.isNaN(then.getTime())) return 0;
  return Math.max(0, (Date.now() - then.getTime()) / 86_400_000);
}

export function sortByScoreDesc<T extends { score: number }>(rows: T[]): T[] {
  return [...rows].sort((a, b) => b.score - a.score);
}

/** Text weight when blending trigram similarity with consumer affinity. */
export const SEARCH_TEXT_WEIGHT = 0.35;
export const SEARCH_CONSUMER_WEIGHT = 0.65;

/**
 * Normalize pg_trgm similarity (0..1) and consumer score into one rank key.
 * Consumer scores are typically ~0–15; scale by soft cap so text still matters.
 */
export function blendSearchScore(
  textSimilarity: number,
  consumerScore: number,
  textWeight = SEARCH_TEXT_WEIGHT,
  consumerWeight = SEARCH_CONSUMER_WEIGHT,
): number {
  const text = Math.min(1, Math.max(0, Number(textSimilarity) || 0));
  const consumer = Math.min(1, Math.max(0, Number(consumerScore) || 0) / 12);
  return textWeight * text + consumerWeight * consumer;
}
