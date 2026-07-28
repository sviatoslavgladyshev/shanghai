import type { Pool, PoolClient } from "pg";
import { pool } from "../database/pool.js";

type Db = Pool | PoolClient;

const CONVERT_TYPES = new Set([
  "favorite",
  "like",
  "review",
  "booking_start",
  "message_start",
]);

export type DiscoveryEventInput = {
  businessId: string;
  eventType: string;
  surface?: string;
  sessionId?: string | null;
  userId?: string | null;
};

export async function recordDiscoveryEvents(
  events: DiscoveryEventInput[],
  client?: Db,
): Promise<number> {
  if (events.length === 0) return 0;
  const db = client ?? pool;
  const businessIds = new Set<string>();

  for (const event of events) {
    await db.query(
      `INSERT INTO discovery_events(user_id, business_id, event_type, surface, session_id)
       VALUES($1,$2,$3,$4,$5)`,
      [
        event.userId ?? null,
        event.businessId,
        event.eventType,
        event.surface?.trim() || "unknown",
        event.sessionId ?? null,
      ],
    );

    const isImpression = event.eventType === "impression";
    const isClick = event.eventType === "click";
    const isConvert = CONVERT_TYPES.has(event.eventType);
    const uniqueBump =
      event.userId || event.sessionId
        ? 1
        : isImpression || isClick || isConvert
          ? 1
          : 0;

    await db.query(
      `INSERT INTO business_engagement_daily(
         business_id, day, impressions, clicks, converts, uniques
       ) VALUES($1, current_date, $2, $3, $4, $5)
       ON CONFLICT (business_id, day) DO UPDATE SET
         impressions = business_engagement_daily.impressions + EXCLUDED.impressions,
         clicks = business_engagement_daily.clicks + EXCLUDED.clicks,
         converts = business_engagement_daily.converts + EXCLUDED.converts,
         uniques = business_engagement_daily.uniques + EXCLUDED.uniques`,
      [
        event.businessId,
        isImpression ? 1 : 0,
        isClick ? 1 : 0,
        isConvert ? 1 : 0,
        uniqueBump,
      ],
    );
    businessIds.add(event.businessId);
  }

  for (const businessId of businessIds) {
    await refreshBusinessEngagementRollup(businessId, db);
  }
  return events.length;
}

export async function refreshBusinessEngagementRollup(
  businessId: string,
  client?: Db,
): Promise<void> {
  const db = client ?? pool;
  await db.query(
    `UPDATE businesses b SET
       velocity_7d = coalesce(e.velocity, 0),
       engagement_score = coalesce(e.engagement, 0)
     FROM (
       SELECT
         ln(1 + coalesce(sum(converts), 0) + 0.25 * coalesce(sum(clicks), 0)) AS velocity,
         coalesce(sum(impressions), 0) * 0.1
           + coalesce(sum(clicks), 0) * 1.0
           + coalesce(sum(converts), 0) * 3.0 AS engagement
       FROM business_engagement_daily
       WHERE business_id = $1
         AND day >= (current_date - 7)
     ) e
     WHERE b.id = $1`,
    [businessId],
  );
}

export type EngagementWindow = {
  impressions7d: number;
  clicks7d: number;
  converts7d: number;
  velocity7d: number;
};

export async function loadEngagementWindows(
  businessIds: string[],
): Promise<Map<string, EngagementWindow>> {
  const map = new Map<string, EngagementWindow>();
  if (businessIds.length === 0) return map;
  const result = await pool.query<{
    business_id: string;
    impressions: number;
    clicks: number;
    converts: number;
    velocity_7d: number;
  }>(
    `SELECT b.id AS business_id,
            coalesce(sum(d.impressions), 0)::int AS impressions,
            coalesce(sum(d.clicks), 0)::int AS clicks,
            coalesce(sum(d.converts), 0)::int AS converts,
            coalesce(b.velocity_7d, 0)::float AS velocity_7d
       FROM businesses b
       LEFT JOIN business_engagement_daily d
         ON d.business_id = b.id AND d.day >= (current_date - 7)
      WHERE b.id = ANY($1::uuid[])
      GROUP BY b.id, b.velocity_7d`,
    [businessIds],
  );
  for (const row of result.rows) {
    map.set(row.business_id, {
      impressions7d: row.impressions,
      clicks7d: row.clicks,
      converts7d: row.converts,
      velocity7d: Number(row.velocity_7d ?? 0),
    });
  }
  return map;
}
