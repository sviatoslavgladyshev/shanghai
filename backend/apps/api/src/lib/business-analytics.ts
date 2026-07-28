import { pool } from "../database/pool.js";

export type BusinessAnalyticsPayload = {
  from: string;
  to: string;
  bookings: number;
  completed: number;
  today: number;
  revenueMinor: number;
  currency: string;
  likes: number;
  favorites: number;
  reviews: number;
  avgRating: number;
  messages: number;
  couponsRedeemed: number;
  impressions: number;
  clicks: number;
  converts: number;
  ctr: number;
  series: {
    bookings: Array<{ day: string; bookings: number; revenueMinor: number }>;
    engagement: Array<{
      day: string;
      impressions: number;
      clicks: number;
      converts: number;
    }>;
  };
  funnel: {
    impressions: number;
    clicks: number;
    favoritesOrLikes: number;
    bookings: number;
  };
  insights: Array<{
    id: string;
    severity: string;
    title: string;
    detail: string;
  }>;
};

function defaultRange(from?: string, to?: string): { fromDate: string; toDate: string } {
  const toDate = to ?? new Date().toISOString().slice(0, 10);
  const fromDate =
    from ?? new Date(Date.now() - 29 * 86_400_000).toISOString().slice(0, 10);
  return { fromDate, toDate };
}

export async function buildBusinessAnalytics(
  businessId: string,
  from?: string,
  to?: string,
): Promise<BusinessAnalyticsPayload> {
  const { fromDate, toDate } = defaultRange(from, to);

  const [
    bookingKpis,
    socialKpis,
    messageKpis,
    couponKpis,
    engagementKpis,
    bookingSeries,
    engagementSeries,
    businessMeta,
    peerCtr,
    catalogCount,
    activeCoupons,
    openConversations,
  ] = await Promise.all([
    pool.query(
      `SELECT count(*)::int AS bookings,
              count(*) FILTER(WHERE status='COMPLETED')::int AS completed,
              count(*) FILTER(WHERE starts_at::date=current_date)::int AS today,
              coalesce(sum(total_minor) FILTER(WHERE status IN('CONFIRMED','CHECKED_IN','COMPLETED')),0)::bigint AS "revenueMinor",
              max(currency) AS currency
         FROM bookings
        WHERE business_id=$1
          AND deleted_at IS NULL
          AND starts_at::date BETWEEN $2::date AND $3::date`,
      [businessId, fromDate, toDate],
    ),
    pool.query(
      `SELECT
         (SELECT count(*)::int FROM business_likes WHERE business_id=$1) AS likes,
         (SELECT count(*)::int FROM business_favorites WHERE business_id=$1) AS favorites,
         (SELECT count(*)::int FROM business_reviews WHERE business_id=$1 AND moderation_state='APPROVED') AS reviews,
         (SELECT coalesce(avg(rating),0)::float FROM business_reviews WHERE business_id=$1 AND moderation_state='APPROVED') AS "avgRating"`,
      [businessId],
    ),
    pool.query(
      `SELECT count(*)::int AS messages
         FROM messages m
         JOIN conversations c ON c.id=m.conversation_id
        WHERE c.business_id=$1
          AND m.created_at::date BETWEEN $2::date AND $3::date`,
      [businessId, fromDate, toDate],
    ),
    pool.query(
      `SELECT count(*)::int AS "couponsRedeemed"
         FROM coupon_redemptions r
         JOIN coupons c ON c.id=r.coupon_id
        WHERE c.business_id=$1
          AND r.status='REDEEMED'
          AND r.redeemed_at::date BETWEEN $2::date AND $3::date`,
      [businessId, fromDate, toDate],
    ),
    pool.query(
      `SELECT coalesce(sum(impressions),0)::int AS impressions,
              coalesce(sum(clicks),0)::int AS clicks,
              coalesce(sum(converts),0)::int AS converts
         FROM business_engagement_daily
        WHERE business_id=$1
          AND day BETWEEN $2::date AND $3::date`,
      [businessId, fromDate, toDate],
    ),
    pool.query(
      `SELECT starts_at::date::text AS day,
              count(*)::int AS bookings,
              coalesce(sum(total_minor) FILTER(WHERE status IN('CONFIRMED','CHECKED_IN','COMPLETED')),0)::bigint AS "revenueMinor"
         FROM bookings
        WHERE business_id=$1
          AND deleted_at IS NULL
          AND starts_at::date BETWEEN $2::date AND $3::date
        GROUP BY starts_at::date
        ORDER BY day`,
      [businessId, fromDate, toDate],
    ),
    pool.query(
      `SELECT day::text AS day,
              impressions,
              clicks,
              converts
         FROM business_engagement_daily
        WHERE business_id=$1
          AND day BETWEEN $2::date AND $3::date
        ORDER BY day`,
      [businessId, fromDate, toDate],
    ),
    pool.query(
      `SELECT verification_state AS "verificationState",
              city,
              category,
              coalesce(b.rating,0)::float AS rating,
              coalesce(b.review_count,0)::int AS "reviewCount"
         FROM businesses b WHERE b.id=$1`,
      [businessId],
    ),
    pool.query(
      `SELECT percentile_cont(0.5) WITHIN GROUP (
         ORDER BY CASE WHEN impressions > 0 THEN clicks::float / impressions ELSE 0 END
       ) AS "medianCtr"
         FROM business_engagement_daily d
         JOIN businesses b ON b.id=d.business_id
        WHERE d.day BETWEEN $1::date AND $2::date
          AND b.city = (SELECT city FROM businesses WHERE id=$3)
          AND b.id <> $3`,
      [fromDate, toDate, businessId],
    ),
    pool.query(
      `SELECT count(*)::int AS n FROM business_catalogs WHERE business_id=$1 AND status='PUBLISHED'`,
      [businessId],
    ),
    pool.query(
      `SELECT count(*)::int AS n FROM coupons
        WHERE business_id=$1 AND active=true AND status='ACTIVE' AND expires_at>now()`,
      [businessId],
    ),
    pool.query(
      `SELECT count(*)::int AS n FROM conversations
        WHERE business_id=$1 AND status='OPEN'`,
      [businessId],
    ),
  ]);

  const bookings = bookingKpis.rows[0] ?? {};
  const social = socialKpis.rows[0] ?? {};
  const messages = Number(messageKpis.rows[0]?.messages ?? 0);
  const couponsRedeemed = Number(couponKpis.rows[0]?.couponsRedeemed ?? 0);
  const impressions = Number(engagementKpis.rows[0]?.impressions ?? 0);
  const clicks = Number(engagementKpis.rows[0]?.clicks ?? 0);
  const converts = Number(engagementKpis.rows[0]?.converts ?? 0);
  const ctr = impressions > 0 ? clicks / impressions : 0;
  const meta = businessMeta.rows[0] ?? {};
  const medianCtr = Number(peerCtr.rows[0]?.medianCtr ?? 0);
  const publishedCatalogs = Number(catalogCount.rows[0]?.n ?? 0);
  const activeCouponCount = Number(activeCoupons.rows[0]?.n ?? 0);
  const openChats = Number(openConversations.rows[0]?.n ?? 0);
  const reviewCount = Number(social.reviews ?? meta.reviewCount ?? 0);

  const insights: BusinessAnalyticsPayload["insights"] = [];
  if (publishedCatalogs <= 0) {
    insights.push({
      id: "publish_catalog",
      severity: "high",
      title: "Опубликуйте меню/каталог",
      detail: "Клиенты чаще кликают и бронируют, когда видят актуальный каталог.",
    });
  }
  if (activeCouponCount <= 0) {
    insights.push({
      id: "add_coupon",
      severity: "medium",
      title: "Добавьте купон",
      detail: "Активный купон повышает конверсию из каталога в визит.",
    });
  }
  if (String(meta.verificationState ?? "").toUpperCase() !== "APPROVED") {
    insights.push({
      id: "verify_business",
      severity: "high",
      title: "Завершите верификацию",
      detail: "Подтверждённые бизнесы выше в рекомендациях и вызывают больше доверия.",
    });
  }
  if (openChats >= 3) {
    insights.push({
      id: "reply_faster",
      severity: "medium",
      title: "Отвечайте быстрее в чатах",
      detail: `Сейчас открыто диалогов: ${openChats}. Быстрые ответы повышают бронирования.`,
    });
  }
  if (impressions >= 20 && medianCtr > 0 && ctr < medianCtr * 0.7) {
    insights.push({
      id: "improve_listing",
      severity: "medium",
      title: "Улучшите описание и фото",
      detail: "CTR ниже медианы по городу — обновите карточку, чтобы привлечь больше кликов.",
    });
  }
  if (reviewCount < 5) {
    insights.push({
      id: "ask_reviews",
      severity: "low",
      title: "Просите отзывы после визита",
      detail: "Несколько свежих отзывов заметно поднимают рейтинг в каталоге.",
    });
  }

  return {
    from: fromDate,
    to: toDate,
    bookings: Number(bookings.bookings ?? 0),
    completed: Number(bookings.completed ?? 0),
    today: Number(bookings.today ?? 0),
    revenueMinor: Number(bookings.revenueMinor ?? 0),
    currency: String(bookings.currency ?? "CNY"),
    likes: Number(social.likes ?? 0),
    favorites: Number(social.favorites ?? 0),
    reviews: reviewCount,
    avgRating: Number(Number(social.avgRating ?? meta.rating ?? 0).toFixed(2)),
    messages,
    couponsRedeemed,
    impressions,
    clicks,
    converts,
    ctr: Number(ctr.toFixed(4)),
    series: {
      bookings: bookingSeries.rows.map((row) => ({
        day: String(row.day),
        bookings: Number(row.bookings ?? 0),
        revenueMinor: Number(row.revenueMinor ?? 0),
      })),
      engagement: engagementSeries.rows.map((row) => ({
        day: String(row.day),
        impressions: Number(row.impressions ?? 0),
        clicks: Number(row.clicks ?? 0),
        converts: Number(row.converts ?? 0),
      })),
    },
    funnel: {
      impressions,
      clicks,
      favoritesOrLikes: Number(social.likes ?? 0) + Number(social.favorites ?? 0),
      bookings: Number(bookings.bookings ?? 0),
    },
    insights,
  };
}
