import type { FastifyInstance } from "fastify";
import { z } from "zod";
import { pool } from "../../database/pool.js";
import { ApiError } from "../../lib/errors.js";
import { requireUser } from "../../plugins/auth.js";
import {
  appleWalletReady,
  buildApplePkpass,
  buildGoogleWalletSaveUrl,
  formatWalletDateTime,
  googleWalletReady,
  type WalletPassInput,
  walletStatus,
} from "../../lib/wallet-passes.js";

const uuid = z.string().uuid();

function guestsLabel(count: number): string {
  const n = Math.abs(count) % 100;
  const n1 = n % 10;
  if (n > 10 && n < 20) return `${count} гостей`;
  if (n1 === 1) return `${count} гость`;
  if (n1 >= 2 && n1 <= 4) return `${count} гостя`;
  return `${count} гостей`;
}

async function bookingPass(authSub: string, bookingId: string): Promise<WalletPassInput> {
  const row = (await pool.query<any>(
    `SELECT b.*, biz.public_name AS business_name, loc.name AS location_name
       FROM bookings b
       JOIN businesses biz ON biz.id=b.business_id
       LEFT JOIN business_locations loc ON loc.id=b.location_id
      WHERE b.id=$1 AND b.customer_id=$2 AND b.deleted_at IS NULL`,
    [bookingId, authSub]
  )).rows[0];
  if (!row) throw new ApiError(404, "BOOKING_NOT_FOUND", "Booking was not found.");
  const starts = new Date(row.starts_at);
  const ends = row.ends_at
    ? new Date(row.ends_at)
    : new Date(starts.getTime() + 2 * 60 * 60 * 1000);
  const when = formatWalletDateTime(starts);
  const partySize = Number(row.party_size) || 0;
  return {
    kind: "booking",
    id: row.id,
    serialNumber: row.confirmation_code,
    title: row.business_name || "Ateno",
    subtitle: when.combined,
    dateLabel: when.date,
    timeLabel: when.time,
    guestsLabel: guestsLabel(partySize),
    locationLabel: row.location_name ? String(row.location_name) : undefined,
    detail: `${guestsLabel(partySize)}${row.location_name ? ` · ${row.location_name}` : ""}`,
    qrPayload: `ateno:booking:${row.confirmation_code}`,
    relevantDate: starts.toISOString(),
    // Keep the pass visible for a day after the visit ends.
    expirationDate: new Date(ends.getTime() + 24 * 60 * 60 * 1000).toISOString(),
  };
}

async function couponPass(authSub: string, couponId: string): Promise<WalletPassInput> {
  const row = (await pool.query<any>(
    `SELECT c.*, biz.public_name AS business_name, cc.customer_id
       FROM customer_coupons cc
       JOIN coupons c ON c.id=cc.coupon_id
       JOIN businesses biz ON biz.id=c.business_id
      WHERE cc.coupon_id=$1 AND cc.customer_id=$2`,
    [couponId, authSub]
  )).rows[0];
  if (!row) throw new ApiError(404, "COUPON_NOT_FOUND", "Claimed coupon was not found.");
  const title = row.title?.ru || row.title?.en || Object.values(row.title || {})[0] || "Купон Ateno";
    const expiresAt = new Date(row.expires_at);
    const until = formatWalletDateTime(expiresAt);
    return {
      kind: "coupon",
      id: row.id,
      serialNumber: row.id,
      title: String(title),
      subtitle: row.business_name || "Ateno",
      detail: `до ${until.date}`,
      qrPayload: `ateno:coupon-claim:${row.id}:${authSub}`,
      expirationDate: expiresAt.toISOString(),
    };
  };

export async function walletRoutes(app: FastifyInstance) {
  app.get("/wallet/status", async () => ({ data: walletStatus() }));

  app.get("/wallet/bookings/:bookingId", async (request) => {
    const auth = requireUser(request);
    const { bookingId } = z.object({ bookingId: uuid }).parse(request.params);
    const pass = await bookingPass(auth.sub, bookingId);
    return {
      data: {
        ...walletStatus(),
        pass,
        appleDownloadPath: appleWalletReady()
          ? `/api/v1/wallet/bookings/${bookingId}/apple.pkpass`
          : null,
        googleAvailable: googleWalletReady(),
      },
    };
  });

  app.get("/wallet/bookings/:bookingId/apple.pkpass", async (request, reply) => {
    const auth = requireUser(request);
    const { bookingId } = z.object({ bookingId: uuid }).parse(request.params);
    if (!appleWalletReady()) {
      throw new ApiError(503, "APPLE_WALLET_NOT_CONFIGURED", "Apple Wallet certificates are not configured.");
    }
    const pass = await bookingPass(auth.sub, bookingId);
    const bytes = await buildApplePkpass(pass);
    return reply
      .header("content-type", "application/vnd.apple.pkpass")
      .header("content-disposition", `attachment; filename="ateno-booking-${bookingId}.pkpass"`)
      .send(bytes);
  });

  app.get("/wallet/bookings/:bookingId/google", async (request) => {
    const auth = requireUser(request);
    const { bookingId } = z.object({ bookingId: uuid }).parse(request.params);
    if (!googleWalletReady()) {
      throw new ApiError(503, "GOOGLE_WALLET_NOT_CONFIGURED", "Google Wallet credentials are not configured.");
    }
    const pass = await bookingPass(auth.sub, bookingId);
    return { data: { saveUrl: await buildGoogleWalletSaveUrl(pass) } };
  });

  app.get("/wallet/coupons/:couponId", async (request) => {
    const auth = requireUser(request);
    const { couponId } = z.object({ couponId: uuid }).parse(request.params);
    const pass = await couponPass(auth.sub, couponId);
    return {
      data: {
        ...walletStatus(),
        pass,
        appleDownloadPath: appleWalletReady()
          ? `/api/v1/wallet/coupons/${couponId}/apple.pkpass`
          : null,
        googleAvailable: googleWalletReady(),
      },
    };
  });

  app.get("/wallet/coupons/:couponId/apple.pkpass", async (request, reply) => {
    const auth = requireUser(request);
    const { couponId } = z.object({ couponId: uuid }).parse(request.params);
    if (!appleWalletReady()) {
      throw new ApiError(503, "APPLE_WALLET_NOT_CONFIGURED", "Apple Wallet certificates are not configured.");
    }
    const pass = await couponPass(auth.sub, couponId);
    const bytes = await buildApplePkpass(pass);
    return reply
      .header("content-type", "application/vnd.apple.pkpass")
      .header("content-disposition", `attachment; filename="ateno-coupon-${couponId}.pkpass"`)
      .send(bytes);
  });

  app.get("/wallet/coupons/:couponId/google", async (request) => {
    const auth = requireUser(request);
    const { couponId } = z.object({ couponId: uuid }).parse(request.params);
    if (!googleWalletReady()) {
      throw new ApiError(503, "GOOGLE_WALLET_NOT_CONFIGURED", "Google Wallet credentials are not configured.");
    }
    const pass = await couponPass(auth.sub, couponId);
    return { data: { saveUrl: await buildGoogleWalletSaveUrl(pass) } };
  });
}
