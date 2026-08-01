import { randomBytes } from "node:crypto";
import type { FastifyInstance, FastifyReply } from "fastify";
import { z } from "zod";
import { pool } from "../../database/pool.js";
import { ApiError } from "../../lib/errors.js";
import { requireUser } from "../../plugins/auth.js";
import { config } from "../../config.js";
import { actorHasBusinessPermission } from "../commerce/support.js";

const uuid = z.string().uuid();
const shareTokenParam = z
  .string()
  .min(16)
  .max(128)
  .regex(/^[A-Za-z0-9_-]+$/);

function mintShareToken(): string {
  return randomBytes(24).toString("base64url");
}

function publicWebOrigin(): string {
  return config.PUBLIC_WEB_BASE_URL.replace(/\/$/, "");
}

function bookingShareUrl(token: string): string {
  return `${publicWebOrigin()}/b/${token}`;
}

function couponShareUrl(token: string): string {
  return `${publicWebOrigin()}/c/${token}`;
}

function localizedText(value: unknown, fallback = ""): string {
  if (typeof value === "string") return value;
  if (!value || typeof value !== "object") return fallback;
  const map = value as Record<string, unknown>;
  for (const key of ["ru", "en", "zh", "zh-Hans", "zh_hans"]) {
    const entry = map[key];
    if (typeof entry === "string" && entry.trim()) return entry;
  }
  for (const entry of Object.values(map)) {
    if (typeof entry === "string" && entry.trim()) return entry;
  }
  return fallback;
}

function formatWhen(startsAt: Date, timezone: string): string {
  try {
    return new Intl.DateTimeFormat("ru-RU", {
      timeZone: timezone || "Asia/Shanghai",
      dateStyle: "medium",
      timeStyle: "short",
    }).format(startsAt);
  } catch {
    return startsAt.toISOString();
  }
}

function pad2(n: number): string {
  return String(n).padStart(2, "0");
}

function icsStamp(dt: Date): string {
  const u = new Date(dt);
  return `${u.getUTCFullYear()}${pad2(u.getUTCMonth() + 1)}${pad2(u.getUTCDate())}T${pad2(u.getUTCHours())}${pad2(u.getUTCMinutes())}${pad2(u.getUTCSeconds())}Z`;
}

function icsEscape(value: string): string {
  return value
    .replaceAll("\\", "\\\\")
    .replaceAll("\n", "\\n")
    .replaceAll(",", "\\,")
    .replaceAll(";", "\\;");
}

type BookingShareRow = {
  id: string;
  status: string;
  confirmation_code: string;
  timezone: string;
  starts_at: Date | string;
  ends_at: Date | string | null;
  party_size: number;
  share_token: string | null;
  business_name: string;
  location_name: string | null;
  location_address: string | null;
};

function toDate(value: Date | string): Date {
  return value instanceof Date ? value : new Date(value);
}

function buildBookingIcs(row: BookingShareRow): string {
  const starts = toDate(row.starts_at);
  const ends = row.ends_at
    ? toDate(row.ends_at)
    : new Date(starts.getTime() + 60 * 60 * 1000);
  const location =
    row.location_address || row.location_name || row.business_name || "";
  const description = [
    "Бронирование Ateno",
    `Код: ${row.confirmation_code}`,
    `Гостей: ${row.party_size}`,
    `Статус: ${row.status}`,
  ].join("\\n");
  const stamp = icsStamp(new Date());
  return [
    "BEGIN:VCALENDAR",
    "VERSION:2.0",
    "PRODID:-//Ateno China//Booking//RU",
    "CALSCALE:GREGORIAN",
    "METHOD:PUBLISH",
    "BEGIN:VEVENT",
    `UID:ateno-booking-${row.id}@ateno.china`,
    `DTSTAMP:${stamp}`,
    `DTSTART:${icsStamp(starts)}`,
    `DTEND:${icsStamp(ends)}`,
    `SUMMARY:${icsEscape(`Ateno · ${row.business_name}`)}`,
    `DESCRIPTION:${description}`,
    `LOCATION:${icsEscape(location)}`,
    "STATUS:CONFIRMED",
    "END:VEVENT",
    "END:VCALENDAR",
    "",
  ].join("\r\n");
}

async function loadBookingByShareToken(token: string): Promise<BookingShareRow> {
  const result = await pool.query<BookingShareRow>(
    `SELECT b.id, b.status, b.confirmation_code, b.timezone, b.starts_at, b.ends_at,
            b.party_size, b.share_token,
            biz.public_name AS business_name,
            loc.name AS location_name,
            loc.address AS location_address
       FROM bookings b
       JOIN businesses biz ON biz.id = b.business_id
       LEFT JOIN business_locations loc ON loc.id = b.location_id
      WHERE b.share_token = $1 AND b.deleted_at IS NULL`,
    [token],
  );
  const row = result.rows[0];
  if (!row) {
    throw new ApiError(404, "SHARE_NOT_FOUND", "Shared booking was not found.");
  }
  return row;
}

async function loadBookingForOwner(
  bookingId: string,
  customerId: string,
): Promise<BookingShareRow> {
  const result = await pool.query<BookingShareRow>(
    `SELECT b.id, b.status, b.confirmation_code, b.timezone, b.starts_at, b.ends_at,
            b.party_size, b.share_token,
            biz.public_name AS business_name,
            loc.name AS location_name,
            loc.address AS location_address
       FROM bookings b
       JOIN businesses biz ON biz.id = b.business_id
       LEFT JOIN business_locations loc ON loc.id = b.location_id
      WHERE b.id = $1 AND b.customer_id = $2 AND b.deleted_at IS NULL`,
    [bookingId, customerId],
  );
  const row = result.rows[0];
  if (!row) {
    throw new ApiError(404, "BOOKING_NOT_FOUND", "Booking was not found.");
  }
  return row;
}

function sendIcs(reply: FastifyReply, ics: string, filename: string) {
  return reply
    .header("content-type", "text/calendar; charset=utf-8")
    .header("content-disposition", `attachment; filename="${filename}"`)
    .send(ics);
}

function bookingShareText(row: BookingShareRow, shareUrl: string): string {
  const when = formatWhen(toDate(row.starts_at), row.timezone);
  return [
    row.business_name,
    when,
    `Гостей: ${row.party_size}`,
    `Код: ${row.confirmation_code}`,
    "",
    shareUrl,
  ].join("\n");
}

function couponShareText(input: {
  title: string;
  businessName: string;
  discountLabel: string | null;
  code: string | null;
  expiresLabel: string | null;
  shareUrl: string;
}): string {
  const lines = [
    input.businessName,
    [input.discountLabel, input.title].filter(Boolean).join(" · "),
    input.code ? `Код: ${input.code}` : null,
    input.expiresLabel ? `До: ${input.expiresLabel}` : null,
  ].filter((line): line is string => Boolean(line && line.trim()));
  return [...lines, "", input.shareUrl].join("\n");
}

function couponDiscountLabel(
  percentage: number | null | undefined,
  minor: number | null | undefined,
  currency: string | null | undefined,
): string | null {
  if (percentage != null && Number(percentage) > 0) {
    const value = Number(percentage);
    const text = Number.isInteger(value) ? String(value) : String(value);
    return `−${text}%`;
  }
  if (minor != null && Number(minor) > 0) {
    const amount = Number(minor) / 100;
    const formatted = Number.isInteger(amount)
      ? String(amount)
      : amount.toFixed(2).replace(/\.?0+$/, "");
    return currency === "CNY" || !currency
      ? `−¥${formatted}`
      : `−${formatted} ${currency}`;
  }
  return null;
}

function formatCouponExpiry(expiresAt: Date): string {
  try {
    return new Intl.DateTimeFormat("ru-RU", {
      timeZone: "Asia/Shanghai",
      dateStyle: "long",
    }).format(expiresAt);
  } catch {
    return expiresAt.toISOString().slice(0, 10);
  }
}

type CouponShareRow = {
  id: string;
  business_id: string;
  share_token: string | null;
  title: unknown;
  code: string | null;
  status: string;
  active: boolean;
  discount_percentage: number | null;
  discount_minor: number | null;
  currency: string | null;
  starts_at: Date | string;
  expires_at: Date | string;
  business_name: string;
  business_status: string;
};

function couponNotFound(): never {
  throw new ApiError(404, "COUPON_NOT_FOUND", "Coupon was not found.");
}

function isCouponPubliclyShareable(
  coupon: {
    active: boolean;
    status: string;
    business_status: string;
    starts_at: Date | string;
    expires_at: Date | string;
  },
  now = new Date(),
): boolean {
  const starts = toDate(coupon.starts_at);
  const expires = toDate(coupon.expires_at);
  return (
    coupon.active === true &&
    coupon.status === "ACTIVE" &&
    coupon.business_status === "ACTIVE" &&
    now >= starts &&
    now < expires
  );
}

async function loadCouponForShare(couponId: string): Promise<CouponShareRow | null> {
  const existing = await pool.query<CouponShareRow>(
    `SELECT c.id, c.business_id, c.share_token, c.title, c.code, c.status, c.active,
            c.discount_percentage, c.discount_minor, c.currency, c.starts_at, c.expires_at,
            biz.public_name AS business_name,
            biz.status::text AS business_status
       FROM coupons c
       JOIN businesses biz ON biz.id = c.business_id
      WHERE c.id = $1 AND c.deleted_at IS NULL`,
    [couponId],
  );
  return existing.rows[0] ?? null;
}

/**
 * Minting a share link requires authentication.
 * Allowed when the actor manages the coupon's business, or the coupon is
 * currently publicly active (same eligibility as the public coupon catalog).
 * Codes are returned only to managers or for publicly active coupons.
 */
async function authorizeCouponShare(
  request: Parameters<typeof requireUser>[0],
  coupon: CouponShareRow,
): Promise<{ canSeeCode: boolean }> {
  const auth = requireUser(request);
  const manages = await actorHasBusinessPermission(
    pool,
    auth.sub,
    coupon.business_id,
    "coupons.manage",
  );
  const publiclyShareable = isCouponPubliclyShareable(coupon);
  if (!manages && !publiclyShareable) {
    couponNotFound();
  }
  if (manages) {
    return { canSeeCode: true };
  }
  return { canSeeCode: publiclyShareable };
}

export async function publicShareRoutes(app: FastifyInstance) {
  app.post("/bookings/:bookingId/share", async (request) => {
    const auth = requireUser(request);
    const { bookingId } = z.object({ bookingId: uuid }).parse(request.params);
    const existing = await loadBookingForOwner(bookingId, auth.sub);
    let token = existing.share_token;
    if (!token) {
      token = mintShareToken();
      const updated = await pool.query<{ share_token: string }>(
        `UPDATE bookings
            SET share_token = $2,
                share_token_created_at = now(),
                updated_at = now()
          WHERE id = $1 AND customer_id = $3 AND share_token IS NULL
      RETURNING share_token`,
        [bookingId, token, auth.sub],
      );
      token = updated.rows[0]?.share_token ?? token;
      if (!updated.rows[0]) {
        const again = await loadBookingForOwner(bookingId, auth.sub);
        token = again.share_token ?? token;
      }
    }
    const shareUrl = bookingShareUrl(token);
    const row = { ...existing, share_token: token };
    return {
      data: {
        token,
        shareUrl,
        shareText: bookingShareText(row, shareUrl),
        icsPath: `/bookings/${bookingId}/calendar.ics`,
      },
    };
  });

  app.get("/bookings/:bookingId/calendar.ics", async (request, reply) => {
    const auth = requireUser(request);
    const { bookingId } = z.object({ bookingId: uuid }).parse(request.params);
    const row = await loadBookingForOwner(bookingId, auth.sub);
    return sendIcs(
      reply,
      buildBookingIcs(row),
      `ateno-booking-${row.confirmation_code || bookingId}.ics`,
    );
  });

  app.get("/public/bookings/:token", async (request) => {
    const { token } = z.object({ token: shareTokenParam }).parse(request.params);
    const row = await loadBookingByShareToken(token);
    return {
      data: {
        businessName: row.business_name,
        status: row.status,
        confirmationCode: row.confirmation_code,
        timezone: row.timezone,
        startsAt: toDate(row.starts_at).toISOString(),
        endsAt: row.ends_at ? toDate(row.ends_at).toISOString() : null,
        partySize: row.party_size,
        locationName: row.location_name,
        locationAddress: row.location_address,
        whenLabel: formatWhen(toDate(row.starts_at), row.timezone),
        icsPath: `/public/bookings/${token}/calendar.ics`,
      },
    };
  });

  app.get("/public/bookings/:token/calendar.ics", async (request, reply) => {
    const { token } = z.object({ token: shareTokenParam }).parse(request.params);
    const row = await loadBookingByShareToken(token);
    return sendIcs(
      reply,
      buildBookingIcs(row),
      `ateno-booking-${row.confirmation_code || token}.ics`,
    );
  });

  app.post(
    "/coupons/:couponId/share",
    {
      // Abuse hook for share-token minting (tighter than the global budget).
      config: { rateLimit: { max: 30, timeWindow: "1 minute" } },
    },
    async (request) => {
      requireUser(request);
      const { couponId } = z.object({ couponId: uuid }).parse(request.params);
      const coupon = await loadCouponForShare(couponId);
      if (!coupon) {
        couponNotFound();
      }
      const { canSeeCode } = await authorizeCouponShare(request, coupon);
      let token = coupon.share_token;
      if (!token) {
        token = mintShareToken();
        const updated = await pool.query<{ share_token: string }>(
          `UPDATE coupons
              SET share_token = $2,
                  share_token_created_at = now(),
                  updated_at = now()
            WHERE id = $1 AND share_token IS NULL
        RETURNING share_token`,
          [couponId, token],
        );
        token = updated.rows[0]?.share_token ?? token;
        if (!updated.rows[0]) {
          const again = await pool.query<{ share_token: string | null }>(
            `SELECT share_token FROM coupons WHERE id = $1 AND deleted_at IS NULL`,
            [couponId],
          );
          token = again.rows[0]?.share_token ?? token;
        }
      }
      const title = localizedText(coupon.title, "Купон Ateno");
      const shareUrl = couponShareUrl(token);
      const discountLabel = couponDiscountLabel(
        coupon.discount_percentage,
        coupon.discount_minor,
        coupon.currency,
      );
      const codeForShare = canSeeCode ? coupon.code : null;
      return {
        data: {
          token,
          shareUrl,
          shareText: couponShareText({
            title,
            businessName: coupon.business_name,
            discountLabel,
            code: codeForShare,
            expiresLabel: formatCouponExpiry(toDate(coupon.expires_at)),
            shareUrl,
          }),
        },
      };
    },
  );

  app.get("/public/coupons/:token", async (request) => {
    const { token } = z.object({ token: shareTokenParam }).parse(request.params);
    const result = await pool.query<{
      title: unknown;
      description: unknown;
      terms: unknown;
      type: string;
      status: string;
      active: boolean;
      code: string | null;
      discount_percentage: number | null;
      discount_minor: number | null;
      currency: string | null;
      starts_at: Date | string;
      expires_at: Date | string;
      business_name: string;
      business_status: string;
    }>(
      `SELECT c.title, c.description, c.terms, c.type, c.status, c.active, c.code,
              c.discount_percentage, c.discount_minor, c.currency,
              c.starts_at, c.expires_at,
              biz.public_name AS business_name,
              biz.status::text AS business_status
         FROM coupons c
         JOIN businesses biz ON biz.id = c.business_id
        WHERE c.share_token = $1 AND c.deleted_at IS NULL`,
      [token],
    );
    const row = result.rows[0];
    if (!row || !isCouponPubliclyShareable(row)) {
      throw new ApiError(404, "SHARE_NOT_FOUND", "Shared coupon was not found.");
    }
    const title = localizedText(row.title, "Купон Ateno");
    const description = localizedText(row.description);
    const discountLabel = couponDiscountLabel(
      row.discount_percentage,
      row.discount_minor,
      row.currency,
    );
    return {
      data: {
        title,
        description,
        businessName: row.business_name,
        type: row.type,
        status: row.status,
        code: row.code,
        discountLabel,
        startsAt: toDate(row.starts_at).toISOString(),
        expiresAt: toDate(row.expires_at).toISOString(),
        expiresLabel: formatCouponExpiry(toDate(row.expires_at)),
        termsExcerpt: localizedText(row.terms).slice(0, 280) || null,
      },
    };
  });
}

export const __testables = {
  buildBookingIcs,
  bookingShareUrl,
  couponShareUrl,
  couponShareText,
  couponDiscountLabel,
  mintShareToken,
  icsStamp,
  isCouponPubliclyShareable,
  authorizeCouponShare,
};
