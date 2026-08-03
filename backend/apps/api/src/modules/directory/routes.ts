import type { FastifyInstance, FastifyRequest } from "fastify";
import { z } from "zod";
import { pool } from "../../database/pool.js";
import {
  blendSearchScore,
  scoreConsumerBusiness,
  sortByScoreDesc,
} from "../../lib/business-ranking.js";
import { COMMERCE_DEMO_BUSINESS_ID_SQL } from "../../lib/commerce-demo.js";
import { expandInterestTokens } from "../../lib/discovery-interests.js";
import { loadEngagementWindows } from "../../lib/discovery-engagement.js";
import { createDownload } from "../../providers/storage.js";

async function mediaUrlsForKeys(keys: {
  logoKey?: string | null;
  bannerKey?: string | null;
}): Promise<{ logoUrl: string | null; bannerUrl: string | null }> {
  const [logoUrl, bannerUrl] = await Promise.all([
    keys.logoKey ? createDownload(keys.logoKey) : Promise.resolve(null),
    keys.bannerKey ? createDownload(keys.bannerKey) : Promise.resolve(null),
  ]);
  return { logoUrl, bannerUrl };
}

async function loadBannerUrls(businessId: string, fallbackKey?: string | null) {
  const rows = (
    await pool.query(
      `SELECT storage_key FROM business_banners
        WHERE business_id=$1
        ORDER BY sort_order ASC, created_at ASC`,
      [businessId],
    )
  ).rows as Array<{ storage_key: string }>;
  if (rows.length > 0) {
    return Promise.all(rows.map((row) => createDownload(row.storage_key)));
  }
  if (fallbackKey) return [await createDownload(fallbackKey)];
  return [] as string[];
}

/** Public directory: active businesses only, never migration/seed demo fixtures. */
const PUBLIC_BUSINESS_FILTER = `
  b.status = 'ACTIVE'
  AND b.id NOT IN (${COMMERCE_DEMO_BUSINESS_ID_SQL})
`;

/** Open-now from primary location schedules in the business timezone (Sun=0). */
const OPEN_NOW_SQL = `
  EXISTS (
    SELECT 1
      FROM business_locations bl
      JOIN business_schedules bs ON bs.location_id = bl.id
     WHERE bl.business_id = b.id
       AND bl.deleted_at IS NULL
       AND bl.active IS DISTINCT FROM false
       AND bs.weekday = EXTRACT(
         DOW FROM (now() AT TIME ZONE coalesce(nullif(b.timezone, ''), 'Asia/Shanghai'))
       )::int
       AND (now() AT TIME ZONE coalesce(nullif(b.timezone, ''), 'Asia/Shanghai'))::time
           BETWEEN bs.opens_at AND bs.closes_at
  )
`;

/**
 * Public discovery directory — commerce businesses customers can book,
 * message, claim coupons from, and view catalogs for.
 * IDs here are the same UUIDs used by business-web and Flutter platform APIs.
 */
export async function directoryRoutes(app: FastifyInstance) {
  app.get("/directory/businesses", async (request) => {
    const query = z
      .object({
        q: z.string().max(150).optional(),
        city: z.string().max(80).optional(),
        category: z.string().max(80).optional(),
        sort: z.enum(["ranked", "newest"]).default("ranked"),
        limit: z.coerce.number().int().min(1).max(100).default(50),
      })
      .parse(request.query);

    const values: unknown[] = [];
    let filter = PUBLIC_BUSINESS_FILTER;
    const rawQ = query.q?.trim() ?? "";
    const hasQuery = rawQ.length > 0;
    let textScoreExpr = "0::float8";

    if (hasQuery) {
      const needle = rawQ.toLowerCase();
      values.push(needle);
      const qIdx = values.length;
      values.push(`%${needle}%`);
      const likeIdx = values.length;
      // Short queries: ILIKE only (trigram `%` is weak under 3 chars).
      // Longer: trigram match OR substring so exact tokens still hit.
      if (needle.length < 3) {
        filter += ` AND coalesce(b.search_text, '') ILIKE $${likeIdx}`;
        textScoreExpr = `similarity(coalesce(b.search_text, ''), $${qIdx})`;
      } else {
        filter += ` AND (
          coalesce(b.search_text, '') % $${qIdx}
          OR coalesce(b.search_text, '') ILIKE $${likeIdx}
        )`;
        textScoreExpr = `similarity(coalesce(b.search_text, ''), $${qIdx})`;
      }
    }
    if (query.city) {
      values.push(`%${query.city.trim()}%`);
      filter += ` AND (
        coalesce(b.city,'') ILIKE $${values.length}
        OR coalesce(b.address,'') ILIKE $${values.length}
        OR coalesce(loc.address,'') ILIKE $${values.length}
        OR coalesce(loc.name,'') ILIKE $${values.length}
      )`;
    }
    if (query.category) {
      values.push(`%${query.category.trim()}%`);
      filter += ` AND coalesce(b.category,'') ILIKE $${values.length}`;
    }
    // Fetch a wider window when ranking so affinity can re-order before limit.
    const fetchLimit =
      query.sort === "ranked"
        ? Math.min(100, Math.max(query.limit * 2, query.limit))
        : query.limit;
    values.push(fetchLimit);

    const orderSql = hasQuery
      ? `${textScoreExpr} DESC, b.created_at DESC`
      : `b.created_at DESC`;

    const result = await pool.query(
      `WITH primary_loc AS (
         SELECT DISTINCT ON (business_id)
           business_id, id, name, address, capacity
         FROM business_locations
         WHERE deleted_at IS NULL
         ORDER BY business_id, created_at ASC
       )
       SELECT
         b.id,
         b.public_name AS name,
         b.name_zh,
         b.name_en,
         b.category,
         b.city,
         b.district,
         b.address,
         b.address_zh,
         b.metro,
         b.price_range,
         b.description,
         b.phone,
         b.telegram_handle,
         b.whatsapp_number,
         b.wechat_id,
         b.russian_speaking,
         b.english_speaking,
         b.passport_required,
         b.chinese_phone_required,
         b.chinese_id_required,
         b.reservation_required,
         b.payment_methods,
         b.verification_state,
         b.status,
         b.like_count,
         b.rating,
         b.review_count,
         b.peer_like_count,
         b.peer_rating,
         b.peer_review_count,
         b.velocity_7d,
         b.engagement_score,
         b.created_at,
         b.latitude,
         b.longitude,
         b.logo_key,
         b.banner_key,
         loc.id AS location_id,
         loc.name AS location_name,
         loc.address AS location_address,
         (${textScoreExpr}) AS text_score,
         (SELECT count(*)::int FROM services s
           WHERE s.business_id=b.id AND s.deleted_at IS NULL AND s.active IS DISTINCT FROM false) AS services_count,
         (SELECT count(*)::int FROM business_catalogs c
           WHERE c.business_id=b.id AND c.status='PUBLISHED') AS catalogs_count,
         (SELECT count(*)::int FROM coupons cp
           WHERE cp.business_id=b.id AND cp.active=true AND cp.status='ACTIVE'
             AND cp.expires_at > now()) AS coupons_count,
         (${OPEN_NOW_SQL}) AS open_now
       FROM businesses b
       LEFT JOIN primary_loc loc ON loc.business_id=b.id
       WHERE ${filter}
       ORDER BY ${orderSql}
       LIMIT $${values.length}`,
      values,
    );

    const profile = await loadConsumerProfilePreferences(request);
    const preferredCategories = profile.categories;
    const preferredCity = query.city ?? profile.destinationCity ?? null;
    const engagement = await loadEngagementWindows(
      result.rows.map((row) => row.id as string),
    );

    const mapped = await Promise.all(
      result.rows.map(async (row) => {
      const city = row.city || inferCity(row.address || row.location_address);
      const window = engagement.get(row.id) ?? {
        impressions7d: 0,
        clicks7d: 0,
        converts7d: 0,
        velocity7d: Number(row.velocity_7d ?? 0),
      };
      const consumerScore = scoreConsumerBusiness({
        city,
        category: row.category,
        rating: Number(row.rating ?? 0),
        reviewCount: row.review_count ?? 0,
        likeCount: row.like_count ?? 0,
        couponsCount: row.coupons_count ?? 0,
        servicesCount: row.services_count ?? 0,
        catalogsCount: row.catalogs_count ?? 0,
        verificationState: row.verification_state,
        createdAt: row.created_at,
        preferredCity,
        preferredCategories,
        impressions7d: window.impressions7d,
        clicks7d: window.clicks7d,
        converts7d: window.converts7d,
        velocity7d: window.velocity7d,
      });
      const textScore = Number(row.text_score ?? 0);
      const score = hasQuery
        ? blendSearchScore(textScore, consumerScore)
        : consumerScore;
      const { logoUrl, bannerUrl } = await mediaUrlsForKeys({
        logoKey: row.logo_key,
        bannerKey: row.banner_key,
      });
      return {
        id: row.id,
        name: row.name,
        nameZh: row.name_zh || null,
        nameEn: row.name_en || null,
        category: row.category || "Бизнес",
        city,
        district: row.district || null,
        address: row.address || row.location_address || "",
        addressZh: row.address_zh || null,
        locationName: row.location_name || null,
        metro: row.metro || null,
        priceRange: row.price_range || "¥¥",
        description: row.description || "",
        phone: row.phone || null,
        telegramHandle: row.telegram_handle || null,
        whatsappNumber: row.whatsapp_number || null,
        wechatId: row.wechat_id || null,
        russianSpeaking: Boolean(row.russian_speaking),
        englishSpeaking: Boolean(row.english_speaking),
        passportRequired: Boolean(row.passport_required),
        chinesePhoneRequired: Boolean(row.chinese_phone_required),
        chineseIdRequired: Boolean(row.chinese_id_required),
        reservationRequired: Boolean(row.reservation_required),
        paymentMethods: Array.isArray(row.payment_methods)
          ? row.payment_methods
          : ["Alipay", "WeChat Pay"],
        verificationState: row.verification_state,
        status: row.status,
        servicesCount: row.services_count ?? 0,
        catalogsCount: row.catalogs_count ?? 0,
        couponsCount: row.coupons_count ?? 0,
        likeCount: row.like_count ?? 0,
        rating: Number(row.rating ?? 0),
        reviewCount: row.review_count ?? 0,
        peerLikeCount: row.peer_like_count ?? 0,
        peerRating: Number(row.peer_rating ?? 0),
        peerReviewCount: row.peer_review_count ?? 0,
        impressions7d: window.impressions7d,
        clicks7d: window.clicks7d,
        converts7d: window.converts7d,
        velocity7d: window.velocity7d,
        textScore: Number(textScore.toFixed(4)),
        score: Number(score.toFixed(4)),
        createdAt: row.created_at,
        latitude:
          row.latitude != null
            ? Number(row.latitude)
            : approxLat(row.city || row.address || row.location_address),
        longitude:
          row.longitude != null
            ? Number(row.longitude)
            : approxLng(row.city || row.address || row.location_address),
        openNow: Boolean(row.open_now),
        logoUrl,
        bannerUrl,
      };
    }),
    );

    const ordered =
      query.sort === "newest" ? mapped : sortByScoreDesc(mapped);

    return { data: ordered.slice(0, query.limit) };
  });

  app.get("/directory/businesses/:businessId", async (request) => {
    const { businessId } = z.object({ businessId: z.string().uuid() }).parse(request.params);
    const list = await pool.query(
      `SELECT b.id, b.public_name AS name, b.name_zh, b.name_en, b.category, b.city,
              b.district, b.address, b.address_zh, b.metro, b.price_range, b.description,
              b.phone, b.telegram_handle, b.whatsapp_number, b.wechat_id,
              b.russian_speaking, b.english_speaking,
              b.passport_required, b.chinese_phone_required, b.chinese_id_required,
              b.reservation_required, b.payment_methods,
              b.verification_state, b.status,
              b.like_count, b.rating, b.review_count,
              b.peer_like_count, b.peer_rating, b.peer_review_count,
              b.velocity_7d, b.engagement_score,
              b.created_at, b.latitude, b.longitude,
              b.logo_key, b.banner_key,
              coalesce(b.metro_lines, '{}'::integer[]) AS metro_lines,
              (SELECT count(*)::int FROM services s WHERE s.business_id=b.id AND s.deleted_at IS NULL) AS services_count,
              (SELECT count(*)::int FROM business_catalogs c WHERE c.business_id=b.id AND c.status='PUBLISHED') AS catalogs_count,
              (SELECT count(*)::int FROM coupons cp WHERE cp.business_id=b.id AND cp.active=true AND cp.status='ACTIVE' AND cp.expires_at>now()) AS coupons_count,
              (${OPEN_NOW_SQL}) AS open_now
         FROM businesses b
        WHERE b.id=$1
          AND ${PUBLIC_BUSINESS_FILTER}`,
      [businessId],
    );
    const row = list.rows[0];
    if (!row) {
      return { data: null };
    }
    const locations = await pool.query(
      `SELECT id, name, address FROM business_locations
        WHERE business_id=$1 AND deleted_at IS NULL ORDER BY created_at`,
      [businessId],
    );
    const city = row.city || inferCity(row.address);
    const engagement = await loadEngagementWindows([businessId]);
    const window = engagement.get(businessId) ?? {
      impressions7d: 0,
      clicks7d: 0,
      converts7d: 0,
      velocity7d: Number(row.velocity_7d ?? 0),
    };
    const score = scoreConsumerBusiness({
      city,
      category: row.category,
      rating: Number(row.rating ?? 0),
      reviewCount: row.review_count ?? 0,
      likeCount: row.like_count ?? 0,
      couponsCount: row.coupons_count ?? 0,
      servicesCount: row.services_count ?? 0,
      catalogsCount: row.catalogs_count ?? 0,
      verificationState: row.verification_state,
      createdAt: row.created_at,
      impressions7d: window.impressions7d,
      clicks7d: window.clicks7d,
      converts7d: window.converts7d,
      velocity7d: window.velocity7d,
    });
    const { logoUrl, bannerUrl } = await mediaUrlsForKeys({
      logoKey: row.logo_key,
      bannerKey: row.banner_key,
    });
    const bannerUrls = await loadBannerUrls(businessId, row.banner_key);
    const metroLines = Array.isArray(row.metro_lines)
      ? row.metro_lines.map(Number).filter((n: number) => Number.isFinite(n) && n > 0)
      : [];
    return {
      data: {
        id: row.id,
        name: row.name,
        nameZh: row.name_zh || null,
        nameEn: row.name_en || null,
        category: row.category || "Бизнес",
        city,
        district: row.district || null,
        address: row.address || "",
        addressZh: row.address_zh || null,
        description: row.description || "",
        metro: row.metro || null,
        metroLines,
        priceRange: row.price_range || "¥¥",
        phone: row.phone || null,
        telegramHandle: row.telegram_handle || null,
        whatsappNumber: row.whatsapp_number || null,
        wechatId: row.wechat_id || null,
        russianSpeaking: Boolean(row.russian_speaking),
        englishSpeaking: Boolean(row.english_speaking),
        passportRequired: Boolean(row.passport_required),
        chinesePhoneRequired: Boolean(row.chinese_phone_required),
        chineseIdRequired: Boolean(row.chinese_id_required),
        reservationRequired: Boolean(row.reservation_required),
        paymentMethods: Array.isArray(row.payment_methods)
          ? row.payment_methods
          : ["Alipay", "WeChat Pay"],
        verificationState: row.verification_state,
        status: row.status,
        servicesCount: row.services_count ?? 0,
        catalogsCount: row.catalogs_count ?? 0,
        couponsCount: row.coupons_count ?? 0,
        likeCount: row.like_count ?? 0,
        rating: Number(row.rating ?? 0),
        reviewCount: row.review_count ?? 0,
        peerLikeCount: row.peer_like_count ?? 0,
        peerRating: Number(row.peer_rating ?? 0),
        peerReviewCount: row.peer_review_count ?? 0,
        impressions7d: window.impressions7d,
        clicks7d: window.clicks7d,
        converts7d: window.converts7d,
        velocity7d: window.velocity7d,
        score: Number(score.toFixed(4)),
        locations: locations.rows,
        latitude:
          row.latitude != null
            ? Number(row.latitude)
            : approxLat(row.city || row.address),
        longitude:
          row.longitude != null
            ? Number(row.longitude)
            : approxLng(row.city || row.address),
        openNow: Boolean(row.open_now),
        logoUrl,
        bannerUrl,
        bannerUrls: bannerUrls.length ? bannerUrls : bannerUrl ? [bannerUrl] : [],
      },
    };
  });

  app.get("/directory/facets", async () => {
    const cities = await pool.query(
      `SELECT coalesce(nullif(trim(b.city), ''), 'Другой город') AS value,
              count(*)::int AS count
         FROM businesses b
        WHERE ${PUBLIC_BUSINESS_FILTER}
        GROUP BY 1
        ORDER BY count DESC, value ASC
        LIMIT 40`,
    );
    const categories = await pool.query(
      `SELECT coalesce(nullif(trim(b.category), ''), 'Бизнес') AS value,
              count(*)::int AS count
         FROM businesses b
        WHERE ${PUBLIC_BUSINESS_FILTER}
        GROUP BY 1
        ORDER BY count DESC, value ASC
        LIMIT 40`,
    );
    return {
      data: {
        cities: cities.rows.map((r) => ({ name: r.value, count: r.count })),
        categories: categories.rows.map((r) => ({ name: r.value, count: r.count })),
      },
    };
  });
}

async function loadConsumerProfilePreferences(
  request: FastifyRequest,
): Promise<{ categories: Set<string>; destinationCity: string | null }> {
  const userId = request.auth?.sub;
  if (!userId) {
    return { categories: new Set(), destinationCity: null };
  }

  const categories = new Set<string>();
  let destinationCity: string | null = null;

  const profile = await pool.query<{
    interested_categories: string[] | null;
    destination_city: string | null;
  }>(
    `SELECT interested_categories, destination_city
       FROM users
      WHERE id = $1 AND deleted_at IS NULL`,
    [userId],
  );
  const row = profile.rows[0];
  if (row) {
    destinationCity = row.destination_city?.trim() || null;
    for (const token of expandInterestTokens(row.interested_categories ?? [])) {
      categories.add(token);
    }
  }

  const social = await pool.query<{ category: string | null }>(
    `SELECT DISTINCT coalesce(nullif(trim(b.category), ''), '') AS category
       FROM businesses b
      WHERE b.id IN (
        SELECT business_id FROM business_likes WHERE user_id = $1
        UNION
        SELECT business_id FROM business_favorites WHERE user_id = $1
      )
        AND coalesce(nullif(trim(b.category), ''), '') <> ''`,
    [userId],
  );
  for (const socialRow of social.rows) {
    for (const token of expandInterestTokens([socialRow.category ?? ""])) {
      categories.add(token);
    }
  }

  const booked = await pool.query<{ category: string | null }>(
    `SELECT coalesce(nullif(trim(b.category), ''), '') AS category
       FROM bookings bk
       JOIN businesses b ON b.id = bk.business_id
      WHERE bk.customer_id = $1 AND bk.deleted_at IS NULL
      ORDER BY bk.created_at DESC
      LIMIT 20`,
    [userId],
  );
  for (const bookedRow of booked.rows) {
    for (const token of expandInterestTokens([bookedRow.category ?? ""])) {
      categories.add(token);
    }
  }

  return { categories, destinationCity };
}

function inferCity(address?: string | null) {
  const text = (address || "").toLowerCase();
  if (text.includes("上海") || text.includes("shanghai") || text.includes("шанхай")) return "Шанхай";
  if (text.includes("北京") || text.includes("beijing") || text.includes("пекин")) return "Пекин";
  if (text.includes("深圳") || text.includes("shenzhen") || text.includes("шэньчжэнь")) return "Шэньчжэнь";
  if (text.includes("广州") || text.includes("guangzhou") || text.includes("гуанчжоу")) return "Гуанчжоу";
  if (text.includes("成都") || text.includes("chengdu") || text.includes("чэнду")) return "Чэнду";
  return "Шанхай";
}

function approxLat(cityOrAddress?: string | null) {
  const city = inferCity(cityOrAddress);
  switch (city) {
    case "Пекин":
      return 39.9042;
    case "Шэньчжэнь":
      return 22.5431;
    case "Гуанчжоу":
      return 23.1291;
    case "Чэнду":
      return 30.5728;
    default:
      return 31.2304;
  }
}

function approxLng(cityOrAddress?: string | null) {
  const city = inferCity(cityOrAddress);
  switch (city) {
    case "Пекин":
      return 116.4074;
    case "Шэньчжэнь":
      return 114.0579;
    case "Гуанчжоу":
      return 113.2644;
    case "Чэнду":
      return 104.0668;
    default:
      return 121.4737;
  }
}
