import { describe, expect, it } from "vitest";
import {
  bayesianRating,
  blendSearchScore,
  scoreB2bPeer,
  scoreConsumerBusiness,
  sortByScoreDesc,
} from "./business-ranking.js";

describe("bayesianRating", () => {
  it("pulls sparse 5-star toward the prior", () => {
    const sparse = bayesianRating(5, 1);
    const solid = bayesianRating(4.5, 40);
    expect(sparse).toBeLessThan(solid);
    expect(sparse).toBeGreaterThan(4);
  });

  it("approaches raw rating as review count grows", () => {
    expect(bayesianRating(4.2, 1000)).toBeCloseTo(4.2, 1);
  });
});

describe("scoreConsumerBusiness", () => {
  it("boosts city match and likes", () => {
    const base = scoreConsumerBusiness({
      city: "Пекин",
      preferredCity: "Шанхай",
      rating: 4,
      reviewCount: 10,
      likeCount: 0,
      verificationState: "APPROVED",
      servicesCount: 1,
    });
    const matched = scoreConsumerBusiness({
      city: "Шанхай",
      preferredCity: "Шанхай",
      rating: 4,
      reviewCount: 10,
      likeCount: 20,
      verificationState: "APPROVED",
      servicesCount: 1,
      couponsCount: 1,
      preferredCategories: ["Кафе"],
      category: "Кафе",
    });
    expect(matched).toBeGreaterThan(base);
  });

  it("boosts onboarding interest slugs against Russian categories", () => {
    const without = scoreConsumerBusiness({
      rating: 4,
      reviewCount: 10,
      likeCount: 0,
      category: "Кафе",
      preferredCategories: [],
    });
    const withSlug = scoreConsumerBusiness({
      rating: 4,
      reviewCount: 10,
      likeCount: 0,
      category: "Кафе",
      preferredCategories: ["cafe", "attraction"],
    });
    expect(withSlug).toBeGreaterThan(without);
  });

  it("prefers well-reviewed ratings over sparse perfect scores", () => {
    const sparseFive = scoreConsumerBusiness({
      rating: 5,
      reviewCount: 1,
      likeCount: 0,
    });
    const solidFourFive = scoreConsumerBusiness({
      rating: 4.5,
      reviewCount: 40,
      likeCount: 0,
    });
    expect(solidFourFive).toBeGreaterThan(sparseFive);
  });

  it("lifts businesses with stronger 7d CTR and velocity", () => {
    const quiet = scoreConsumerBusiness({
      rating: 4,
      reviewCount: 10,
      likeCount: 5,
      impressions7d: 100,
      clicks7d: 2,
      converts7d: 0,
      velocity7d: 0.1,
    });
    const hot = scoreConsumerBusiness({
      rating: 4,
      reviewCount: 10,
      likeCount: 5,
      impressions7d: 100,
      clicks7d: 40,
      converts7d: 12,
      velocity7d: 2.5,
    });
    expect(hot).toBeGreaterThan(quiet);
  });
});

describe("blendSearchScore", () => {
  it("prefers higher text similarity when consumer scores match", () => {
    const weak = blendSearchScore(0.2, 6);
    const strong = blendSearchScore(0.9, 6);
    expect(strong).toBeGreaterThan(weak);
  });

  it("still rewards strong consumer affinity at equal text match", () => {
    const low = blendSearchScore(0.5, 2);
    const high = blendSearchScore(0.5, 12);
    expect(high).toBeGreaterThan(low);
  });
});

describe("scoreB2bPeer", () => {
  it("boosts same city, peer social proof, and prior conversations", () => {
    const cold = scoreB2bPeer({
      city: "Пекин",
      actingCity: "Шанхай",
      peerRating: 0,
      peerReviewCount: 0,
      peerLikeCount: 0,
      hadB2bConversation: false,
    });
    const warm = scoreB2bPeer({
      city: "Шанхай",
      actingCity: "Шанхай",
      category: "Кафе",
      actingCategory: "Кафе",
      peerRating: 4.8,
      peerReviewCount: 12,
      peerLikeCount: 9,
      rating: 4.5,
      reviewCount: 30,
      hadB2bConversation: true,
      velocity7d: 1.5,
    });
    expect(warm).toBeGreaterThan(cold);
  });
});

describe("sortByScoreDesc", () => {
  it("orders highest score first", () => {
    expect(sortByScoreDesc([{ score: 1 }, { score: 5 }, { score: 3 }]).map((r) => r.score)).toEqual([
      5, 3, 1,
    ]);
  });
});
