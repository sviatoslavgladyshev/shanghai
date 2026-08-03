import type { FastifyInstance } from "fastify";
import { z } from "zod";
import { config } from "../../config.js";
import { inTransaction, pool } from "../../database/pool.js";
import { parseAmapOpeningHours } from "../../lib/amap-opening-hours.js";
import { ApiError } from "../../lib/errors.js";
import { requireUser } from "../../plugins/auth.js";
import { resolveNearestMetroName } from "../../lib/business-metro.js";
import {
  splitMetroFromChineseAddress,
  translateChinesePlaceText,
} from "../../lib/place-translate.js";
import {
  amapProvider,
  AmapProviderError,
} from "../../providers/amap.js";
import {
  requireBusinessPermission,
} from "../commerce/support.js";

const uuid = z.string().uuid();
const IMPORT_RAW_VERSION = "place/detail@extensions=all;v1";

const DEFAULT_SERVICE_NAME = {
  ru: "Бронирование",
  en: "Reservation",
  "zh-Hans": "预约",
};

const DEFAULT_SERVICE_DESCRIPTION = {
  ru: "Запись через Ateno",
  en: "Book through Ateno",
  "zh-Hans": "通过 Ateno 预约",
};

const WELCOME_COUPON_TITLE = {
  ru: "Скидка 10% на первое бронирование",
  en: "10% off your first booking",
  "zh-Hans": "首次预约立减 10%",
};

function normalizeMessengerHandle(raw: string | undefined): string | null {
  if (!raw) return null;
  const trimmed = raw.trim().replace(/^@+/, "");
  return trimmed.length > 0 ? trimmed : null;
}

function mapAmapError(error: unknown): never {
  const maybeCode = (error as { code?: unknown } | undefined)?.code;
  const maybeMessage =
    error instanceof Error ? error.message : (error as { message?: unknown })?.message;

  // Prefer the typed provider error, but don't rely solely on `instanceof`
  // (runtime module duplication can break it). This keeps the API response
  // actionable when the upstream AMap request fails.
  const code =
    error instanceof AmapProviderError
      ? error.code
      : typeof maybeCode === "string"
        ? maybeCode
        : null;

  if (code) {
    const status =
      code === "AMAP_NOT_CONFIGURED"
        ? 503
        : code === "AMAP_RATE_LIMITED"
          ? 429
          : code === "AMAP_POI_NOT_FOUND"
            ? 404
            : 502;

    throw new ApiError(
      status,
      code,
      typeof maybeMessage === "string" && maybeMessage.trim().length > 0
        ? maybeMessage
        : "Could not reach map search. Try again in a moment.",
    );
  }

  throw new ApiError(
    502,
    "AMAP_SEARCH_FAILED",
    typeof maybeMessage === "string" && maybeMessage.trim().length > 0
      ? maybeMessage
      : "Could not reach map search. Try again in a moment.",
  );
}

async function audit(
  db: Parameters<Parameters<typeof inTransaction>[0]>[0],
  input: {
    actor: string;
    action: string;
    requestId: string;
    businessId?: string;
    target?: string;
    reason?: string;
    metadata?: Record<string, unknown>;
  },
) {
  await db.query(
    `INSERT INTO platform_audit_events(
       actor_sub,actor_type,business_id,target_user_sub,action,reason,metadata,request_id
     ) VALUES($1,'user',$2,$3,$4,$5,$6,$7)`,
    [
      input.actor,
      input.businessId ?? null,
      input.target ?? null,
      input.action,
      input.reason ?? null,
      input.metadata ?? {},
      input.requestId,
    ],
  );
}

function mapImportedBusiness(row: Record<string, unknown>) {
  return {
    id: row.id,
    businessName: row.public_name ?? row.businessName,
    name: row.public_name ?? row.name,
    nameZh: row.name_zh ?? null,
    nameEn: row.name_en ?? null,
    address: row.address ?? null,
    addressZh: row.address_zh ?? null,
    city: row.city ?? null,
    province: row.province ?? null,
    district: row.district ?? null,
    telephone: row.phone ?? null,
    category: row.category ?? null,
    amapPoiId: row.amap_poi_id ?? null,
    importSource: row.import_source ?? "manual",
    importStatus: row.import_status ?? null,
    claimStatus: row.claim_status ?? "unclaimed",
    latitude: row.latitude == null ? null : Number(row.latitude),
    longitude: row.longitude == null ? null : Number(row.longitude),
    amapLatitude: row.amap_latitude == null ? null : Number(row.amap_latitude),
    amapLongitude:
      row.amap_longitude == null ? null : Number(row.amap_longitude),
    locationAdjustedByOwner: Boolean(row.location_adjusted_by_owner),
    metro: row.metro ?? null,
    amapCategoryName: row.amap_category_name ?? null,
    amapTypeCode: row.amap_type_code ?? null,
    importedAt: row.imported_at ?? null,
    ownerConfirmedAt: row.owner_confirmed_at ?? null,
    verificationState: row.verification_state ?? "PENDING",
    status: row.status ?? "ACTIVE",
    createdAt: row.created_at ?? null,
  };
}

export async function businessAmapImportRoutes(app: FastifyInstance) {
  app.get("/business/amap/search", async (request) => {
    requireUser(request);
    const query = z
      .object({
        q: z.string().trim().min(1).max(120).optional(),
        keywords: z.string().trim().min(1).max(120).optional(),
        city: z.string().trim().min(1).max(80).optional(),
        page: z.coerce.number().int().min(1).max(100).default(1),
        pageSize: z.coerce.number().int().min(1).max(25).default(12),
        latitude: z.coerce.number().min(-90).max(90).optional(),
        longitude: z.coerce.number().min(-180).max(180).optional(),
        businessId: uuid.optional(),
      })
      .parse(request.query);
    const keywords = (query.keywords ?? query.q ?? "").trim();
    if (!keywords) {
      throw new ApiError(400, "VALIDATION_ERROR", "keywords or q is required.");
    }
    if (query.businessId) {
      await requireBusinessPermission(
        pool,
        request,
        query.businessId,
        "business.read",
      );
    }
    if (!config.AMAP_SERVER_KEY) {
      throw new ApiError(
        503,
        "AMAP_NOT_CONFIGURED",
        "Address search is not available right now.",
      );
    }
    try {
      const places = await amapProvider.searchPlaces(keywords, {
        city: query.city,
        page: query.page,
        pageSize: query.pageSize,
        latitude: query.latitude,
        longitude: query.longitude,
      });
      return { data: places };
    } catch (error) {
      mapAmapError(error);
    }
  });

  app.get("/business/amap/poi/:poiId", async (request) => {
    requireUser(request);
    const { poiId } = z
      .object({ poiId: z.string().trim().min(1).max(64) })
      .parse(request.params);
    if (!config.AMAP_SERVER_KEY) {
      throw new ApiError(
        503,
        "AMAP_NOT_CONFIGURED",
        "Map place lookup is not available right now.",
      );
    }
    try {
      const detail = await amapProvider.placeDetails(poiId);
      return { data: detail };
    } catch (error) {
      mapAmapError(error);
    }
  });

  app.post("/business/amap/import", async (request, reply) => {
    const auth = requireUser(request);
    const body = z
      .object({
        poiId: z.string().trim().min(1).max(64),
        nameRu: z.string().trim().max(160).optional(),
        nameZh: z.string().trim().max(160).optional(),
        category: z.string().trim().min(2).max(80),
        contactEmail: z.string().email(),
        countryRegion: z.string().trim().min(2).max(80).default("China"),
        timezone: z.string().trim().min(1).max(80).default("Asia/Shanghai"),
        descriptionRu: z.string().trim().max(2000).optional(),
        nameEn: z.string().trim().max(160).optional(),
        latitude: z.number().min(-90).max(90).optional(),
        longitude: z.number().min(-180).max(180).optional(),
        locationAdjustedByOwner: z.boolean().default(false),
        submitClaim: z.boolean().default(true),
        claimEvidence: z.record(z.string(), z.unknown()).optional(),
        telegramHandle: z.string().trim().max(80).optional(),
        whatsappNumber: z.string().trim().max(40).optional(),
        wechatId: z.string().trim().max(80).optional(),
        englishSpeaking: z.boolean().optional(),
        russianSpeaking: z.boolean().optional(),
        createWelcomeCoupon: z.boolean().default(true),
        createDefaultService: z.boolean().default(true),
      })
      .strict()
      .parse(request.body);

    if (!config.AMAP_SERVER_KEY) {
      throw new ApiError(
        503,
        "AMAP_NOT_CONFIGURED",
        "Map import is not available right now.",
      );
    }

    let detail;
    try {
      detail = await amapProvider.placeDetails(body.poiId);
    } catch (error) {
      mapAmapError(error);
    }

    const latitude = body.latitude ?? detail.latitude;
    const longitude = body.longitude ?? detail.longitude;
    const adjusted =
      body.locationAdjustedByOwner ||
      Math.abs(latitude - detail.latitude) > 1e-7 ||
      Math.abs(longitude - detail.longitude) > 1e-7;
    const city = detail.city ?? "上海市";
    const rawAddressZh =
      detail.addressZh ??
      [detail.province, detail.city, detail.district].filter(Boolean).join(" ");
    const splitAddress = splitMetroFromChineseAddress(rawAddressZh || "");
    const addressZh = splitAddress.addressZh;
    // Never store Chinese in the traveler-facing `address` (translation) column.
    const addressEn =
      (addressZh
        ? await translateChinesePlaceText(addressZh, "address")
        : null) ?? null;

    const duplicate = await pool.query(
      `SELECT id FROM businesses
        WHERE amap_poi_id=$1 AND import_source='amap'
        LIMIT 1`,
      [detail.amapPoiId],
    );
    if (duplicate.rows[0]) {
      throw new ApiError(
        409,
        "DUPLICATE_AMAP_POI",
        "This map listing is already linked to another active business.",
      );
    }

    const displayName =
      (body.nameRu?.trim() && body.nameRu.trim().length >= 2
        ? body.nameRu.trim()
        : null) ??
      body.nameZh?.trim() ??
      detail.nameZh ??
      "Business";
    if (displayName.trim().length < 2) {
      throw new ApiError(
        400,
        "VALIDATION_ERROR",
        "Business name is required.",
      );
    }

    const nameZh =
      (body.nameZh?.trim() && body.nameZh.trim().length >= 1
        ? body.nameZh.trim()
        : null) ??
      detail.nameZh;

    const claimStatus = body.submitClaim ? "claim_pending" : "unclaimed";
    const claimEvidence = body.claimEvidence ?? {};
    const metroZh =
      splitAddress.metroZh ??
      (await resolveNearestMetroName(latitude, longitude));
    const metro =
      (metroZh
        ? (await translateChinesePlaceText(metroZh, "metro")) ?? metroZh
        : null) ?? null;
    const schedules = parseAmapOpeningHours(detail.openingHours);
    const telegramHandle = normalizeMessengerHandle(body.telegramHandle);
    const whatsappNumber = normalizeMessengerHandle(body.whatsappNumber);
    const wechatId = normalizeMessengerHandle(body.wechatId);

    try {
      const created = await inTransaction(async (client) => {
        const business = (
          await client.query(
            `INSERT INTO businesses(
              legal_name, public_name, category, country_region, city, address,
              contact_email, phone, timezone, description,
              amap_poi_id, import_source, import_status, claim_status,
              name_zh, name_en, address_zh, province, district, township,
              street, street_number, latitude, longitude, metro,
              amap_latitude, amap_longitude, location_adjusted_by_owner,
              amap_category_name, amap_type_code, business_area, postcode,
              telegram_handle, whatsapp_number, wechat_id,
              english_speaking, russian_speaking,
              imported_at, owner_confirmed_at, import_raw_version, claim_evidence
            ) VALUES (
              $1,$1,$2,$3,$4,$5,
              $6,$7,$8,$9,
              $10,'amap','owner_confirmed',$11,
              $12,$13,$14,$15,$16,$17,
              $18,$19,$20,$21,$22,
              $23,$24,$25,
              $26,$27,$28,$29,
              $30,$31,$32,
              $33,$34,
              now(), now(), $35, $36::jsonb
            )
            RETURNING *`,
            [
              displayName,
              body.category,
              body.countryRegion,
              city,
              addressEn,
              body.contactEmail.toLowerCase(),
              detail.telephone,
              body.timezone,
              body.descriptionRu ?? null,
              detail.amapPoiId,
              claimStatus,
              nameZh,
              body.nameEn ?? detail.nameEn,
              addressZh || null,
              detail.province,
              detail.district,
              detail.township,
              detail.street,
              detail.streetNumber,
              latitude,
              longitude,
              metro,
              detail.latitude,
              detail.longitude,
              adjusted,
              detail.categoryName,
              detail.amapTypeCode,
              detail.businessArea,
              detail.postcode,
              telegramHandle,
              whatsappNumber,
              wechatId,
              body.englishSpeaking ?? true,
              body.russianSpeaking ?? false,
              detail.importRawVersion || IMPORT_RAW_VERSION,
              JSON.stringify(claimEvidence),
            ],
          )
        ).rows[0];

        await client.query(
          `INSERT INTO business_memberships(
            business_id,user_id,role,invitation_state,business_role,status
          ) VALUES($1,$2,'BUSINESS_OWNER','ACCEPTED','owner','active')`,
          [business.id, auth.sub],
        );

        const location = (
          await client.query(
            `INSERT INTO business_locations(
              business_id, name, address, timezone, active,
              latitude, longitude, amap_place_id
            ) VALUES ($1,$2,$3,$4,true,$5,$6,$7)
            RETURNING id`,
            [
              business.id,
              nameZh || displayName,
              addressZh || addressEn || displayName,
              body.timezone,
              latitude,
              longitude,
              detail.amapPoiId,
            ],
          )
        ).rows[0];

        for (const slot of schedules) {
          await client.query(
            `INSERT INTO business_schedules(location_id,weekday,opens_at,closes_at)
             VALUES ($1,$2,$3::time,$4::time)
             ON CONFLICT (location_id,weekday,opens_at) DO NOTHING`,
            [location.id, slot.weekday, slot.opensAt, slot.closesAt],
          );
        }

        if (body.createDefaultService) {
          const service = (
            await client.query(
              `INSERT INTO services(
                 business_id,name,description,duration_minutes,
                 price_minor,currency,maximum_participants,requires_staff,active
               ) VALUES ($1,$2::jsonb,$3::jsonb,60,0,'CNY',8,false,true)
               RETURNING id`,
              [
                business.id,
                JSON.stringify(DEFAULT_SERVICE_NAME),
                JSON.stringify(DEFAULT_SERVICE_DESCRIPTION),
              ],
            )
          ).rows[0];
          await client.query(
            `INSERT INTO service_locations(service_id,location_id) VALUES ($1,$2)`,
            [service.id, location.id],
          );
        }

        if (body.createWelcomeCoupon) {
          await client.query(
            `INSERT INTO coupons(
               business_id,title,description,terms,type,status,
               discount_percentage,currency,minimum_spend_minor,per_customer_limit,
               starts_at,expires_at,requires_claim,first_booking_only,active
             ) VALUES (
               $1,$2::jsonb,'{}'::jsonb,'{}'::jsonb,'PERCENTAGE_DISCOUNT','ACTIVE',
               10,'CNY',0,1,
               now() - interval '1 hour', now() + interval '60 days',
               true, true, true
             )`,
            [business.id, JSON.stringify(WELCOME_COUPON_TITLE)],
          );
        }

        await audit(client, {
          actor: auth.sub,
          action: "business.amap_imported",
          businessId: business.id,
          requestId: request.id,
          metadata: {
            amapPoiId: detail.amapPoiId,
            locationAdjustedByOwner: adjusted,
            claimStatus,
            metro,
            openingHours: detail.openingHours,
            scheduleDays: schedules.length,
            createDefaultService: body.createDefaultService,
            createWelcomeCoupon: body.createWelcomeCoupon,
          },
        });

        return business;
      });

      return reply.code(201).send({
        data: {
          business: mapImportedBusiness(created),
          membership: {
            businessId: created.id,
            businessName: created.public_name,
            role: "owner",
            status: "active",
          },
          bootstrapped: {
            schedules: schedules.length,
            service: body.createDefaultService,
            welcomeCoupon: body.createWelcomeCoupon,
            openingHours: detail.openingHours,
          },
        },
      });
    } catch (error) {
      const code = (error as { code?: string })?.code;
      if (code === "23505") {
        throw new ApiError(
          409,
          "DUPLICATE_AMAP_POI",
          "This map listing is already linked to another active business.",
        );
      }
      throw error;
    }
  });

  app.post("/businesses/:businessId/confirm-import", async (request) => {
    const auth = requireUser(request);
    const { businessId } = z.object({ businessId: uuid }).parse(request.params);
    await requireBusinessPermission(
      pool,
      request,
      businessId,
      "business.update",
    );
    const updated = await inTransaction(async (client) => {
      const result = await client.query(
        `UPDATE businesses SET
           import_status = 'owner_confirmed',
           owner_confirmed_at = coalesce(owner_confirmed_at, now()),
           updated_at = now()
         WHERE id=$1
         RETURNING *`,
        [businessId],
      );
      const row = result.rows[0];
      if (!row) {
        throw new ApiError(404, "BUSINESS_NOT_FOUND", "Business was not found.");
      }
      await audit(client, {
        actor: auth.sub,
        action: "business.import_confirmed",
        businessId,
        requestId: request.id,
      });
      return row;
    });
    return { data: mapImportedBusiness(updated) };
  });

  app.post("/businesses/:businessId/claim", async (request) => {
    const auth = requireUser(request);
    const { businessId } = z.object({ businessId: uuid }).parse(request.params);
    const body = z
      .object({
        method: z.enum(["licence", "manual_review", "sms"]).default("manual_review"),
        evidence: z.record(z.string(), z.unknown()).default({}),
        notes: z.string().trim().max(2000).optional(),
      })
      .strict()
      .parse(request.body ?? {});

    await requireBusinessPermission(
      pool,
      request,
      businessId,
      "business.update",
    );

    if (body.method === "sms") {
      throw new ApiError(
        501,
        "BUSINESS_CLAIM_REQUIRED",
        "SMS ownership verification is not available yet. Upload a licence or submit for manual review.",
      );
    }

    const updated = await inTransaction(async (client) => {
      const existing = (
        await client.query(`SELECT * FROM businesses WHERE id=$1 FOR UPDATE`, [
          businessId,
        ])
      ).rows[0];
      if (!existing) {
        throw new ApiError(404, "BUSINESS_NOT_FOUND", "Business was not found.");
      }
      if (existing.claim_status === "verified") {
        return existing;
      }
      const evidence = {
        ...(typeof existing.claim_evidence === "object" &&
        existing.claim_evidence
          ? existing.claim_evidence
          : {}),
        ...body.evidence,
        method: body.method,
        notes: body.notes ?? null,
        submittedAt: new Date().toISOString(),
        submittedBy: auth.sub,
      };
      const result = await client.query(
        `UPDATE businesses SET
           claim_status = 'claim_pending',
           claim_evidence = $2::jsonb,
           updated_at = now()
         WHERE id=$1
         RETURNING *`,
        [businessId, JSON.stringify(evidence)],
      );
      await audit(client, {
        actor: auth.sub,
        action: "business.claim_submitted",
        businessId,
        requestId: request.id,
        metadata: { method: body.method },
      });
      return result.rows[0];
    });

    return { data: mapImportedBusiness(updated) };
  });
}
