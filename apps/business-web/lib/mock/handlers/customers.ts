import type { MockHandler } from "../helpers";
import { mockState } from "../state";

export const handleCustomers: MockHandler = ({ method, path, businessId }) => {
  if (method === "GET" && path === `/businesses/${businessId}/customers`) {
    return mockState.customers;
  }
  if (method === "GET" && path.startsWith(`/businesses/${businessId}/analytics`)) {
    const to = new Date().toISOString().slice(0, 10);
    const from = new Date(Date.now() - 29 * 86_400_000).toISOString().slice(0, 10);
    return {
      from,
      to,
      bookings: mockState.bookings.length,
      completed: 1,
      today: 0,
      revenueMinor: 33600,
      currency: "CNY",
      likes: 12,
      favorites: 4,
      reviews: 3,
      avgRating: 4.6,
      messages: mockState.conversations.length,
      couponsRedeemed: 1,
      impressions: 240,
      clicks: 48,
      converts: 9,
      ctr: 0.2,
      series: {
        bookings: [
          { day: from, bookings: 1, revenueMinor: 16800 },
          { day: to, bookings: mockState.bookings.length, revenueMinor: 16800 },
        ],
        engagement: [
          { day: from, impressions: 80, clicks: 12, converts: 2 },
          { day: to, impressions: 160, clicks: 36, converts: 7 },
        ],
      },
      funnel: {
        impressions: 240,
        clicks: 48,
        favoritesOrLikes: 16,
        bookings: mockState.bookings.length,
      },
      insights: [
        {
          id: "add_coupon",
          severity: "medium",
          title: "Добавьте купон",
          detail: "Активный купон повышает конверсию из каталога в визит.",
        },
        {
          id: "ask_reviews",
          severity: "low",
          title: "Просите отзывы после визита",
          detail: "Несколько свежих отзывов заметно поднимают рейтинг в каталоге.",
        },
      ],
    };
  }

  return undefined;
};
