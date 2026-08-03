import { createHash, randomBytes } from "node:crypto";
import { CognitoIdentityProviderClient, GetUserCommand } from "@aws-sdk/client-cognito-identity-provider";
import type { FastifyInstance, FastifyRequest } from "fastify";
import { z } from "zod";
import { config } from "../../config.js";
import { inTransaction, pool } from "../../database/pool.js";
import { ApiError } from "../../lib/errors.js";
import { deliveryErrorMetadata } from "../../mail/email-service.js";
import { requireUser } from "../../plugins/auth.js";
import {
  assertOwnedPendingUploadKey,
  createDownload,
  createUpload,
  PENDING_UPLOAD_KEY_PATTERN,
  verifyUpload,
} from "../../providers/storage.js";
import {
  requireBusinessAccess, requireBusinessPermission, type BusinessRole
} from "../commerce/support.js";
import { buildBusinessAnalytics } from "../../lib/business-analytics.js";
import { resolveNearestMetro, resolveNearestMetroName } from "../../lib/business-metro.js";
import { resolveMetroLines } from "../../lib/metro-lines.js";
import {
  hasCjk,
  splitMetroFromChineseAddress,
  translateChinesePlaceText,
} from "../../lib/place-translate.js";
import { amapProvider } from "../../providers/amap.js";
import { teamInvitationMailer } from "./invitation-mailer.js";

const uuid = z.string().uuid();
const businessRole = z.enum(["owner","admin","manager","staff","viewer"]);
const invitibleRole = z.enum(["admin","manager","staff","viewer"]);
const cognito = new CognitoIdentityProviderClient({ region: config.S3_REGION });
const allowedLogoTypes = new Set(["image/jpeg", "image/png", "image/webp"]);
const maxLogoBytes = 5 * 1024 * 1024;
const maxBannersPerBusiness = 8;
const legacyRole: Record<BusinessRole, string> = {
  owner:"BUSINESS_OWNER",admin:"BUSINESS_MANAGER",manager:"BUSINESS_MANAGER",
  staff:"BUSINESS_MEMBER",viewer:"BUSINESS_MEMBER"
};

async function loadBusinessBanners(businessId: string) {
  const rows = (
    await pool.query(
      `SELECT id, storage_key AS "storageKey", sort_order AS "sortOrder"
         FROM business_banners
        WHERE business_id=$1
        ORDER BY sort_order ASC, created_at ASC`,
      [businessId],
    )
  ).rows as Array<{ id: string; storageKey: string; sortOrder: number }>;
  const banners = await Promise.all(
    rows.map(async (row) => ({
      id: row.id,
      storageKey: row.storageKey,
      sortOrder: row.sortOrder,
      url: await createDownload(row.storageKey),
    })),
  );
  return banners;
}

async function syncPrimaryBannerKey(businessId: string) {
  const first = (
    await pool.query(
      `SELECT storage_key FROM business_banners
        WHERE business_id=$1
        ORDER BY sort_order ASC, created_at ASC
        LIMIT 1`,
      [businessId],
    )
  ).rows[0] as { storage_key: string } | undefined;
  await pool.query(
    `UPDATE businesses SET banner_key=$2, updated_at=now() WHERE id=$1`,
    [businessId, first?.storage_key ?? null],
  );
  return first?.storage_key ?? null;
}
function assertGrantable(actor:BusinessRole,target:BusinessRole){
 const allowed:Record<BusinessRole,BusinessRole[]>={
  owner:["admin","manager","staff","viewer"],admin:["manager","staff","viewer"],
  manager:[],staff:[],viewer:[]
 };
 if(!allowed[actor].includes(target))throw new ApiError(403,"BUSINESS_PERMISSION_REQUIRED",
   "Your role cannot grant the requested role.");
}

function invitationDeliveryApiError(code: string, fallbackMessage: string): ApiError {
 if (code === "SES_SANDBOX_RECIPIENT_NOT_VERIFIED") {
  return new ApiError(
   422,
   "SES_SANDBOX_RECIPIENT_NOT_VERIFIED",
   "This email address cannot receive invitations right now. Check the address and try again."
  );
 }
 if (code === "INVITATION_EMAIL_NOT_CONFIGURED") {
  return new ApiError(
   503,
   "INVITATION_EMAIL_NOT_CONFIGURED",
   "Invitation emails are not configured yet. Contact support."
  );
 }
 if (code === "SES_REGION_NOT_CONFIGURED") {
  return new ApiError(
   500,
   "SES_REGION_NOT_CONFIGURED",
   "Invitation email delivery is misconfigured. Contact support."
  );
 }
 if (code === "SES_ACCESS_DENIED") {
  return new ApiError(
   503,
   "SES_ACCESS_DENIED",
   "Could not send the invitation email. Try again later or contact support."
  );
 }
 if (code === "SES_MESSAGE_REJECTED") {
  return new ApiError(
   503,
   "SES_MESSAGE_REJECTED",
   "The invitation email was rejected. Check the address and try again."
  );
 }
 if (code === "SES_DELIVERY_FAILED") {
  return new ApiError(
   503,
   "SES_DELIVERY_FAILED",
   "Invitation email delivery failed."
  );
 }
 return new ApiError(503, "INVITATION_EMAIL_UNAVAILABLE", fallbackMessage);
}

/** Prefer a real person name; never invent one from the email local-part. */
const inviterNameSql = `CASE
  WHEN coalesce(nullif(trim(u.display_name), ''), '') <> ''
   AND u.display_name !~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
   AND u.display_name NOT ILIKE '%@%'
   AND lower(u.display_name) <> lower(split_part(u.email, '@', 1))
   AND NOT (u.display_name ~ '^[a-z0-9]{8,14}$' AND u.display_name ~ '[0-9]')
  THEN u.display_name
  ELSE 'a teammate'
END`;

async function audit(
  db: Parameters<Parameters<typeof inTransaction>[0]>[0],
  input: { actor:string; action:string; requestId:string; businessId?:string;
    target?:string; reason?:string; metadata?:Record<string,unknown> }
) {
  await db.query(
    `INSERT INTO platform_audit_events(
       actor_sub,actor_type,business_id,target_user_sub,action,reason,metadata,request_id
     ) VALUES($1,'user',$2,$3,$4,$5,$6,$7)`,
    [input.actor,input.businessId??null,input.target??null,input.action,
      input.reason??null,input.metadata??{},input.requestId]
  );
}

async function authenticatedEmail(request: FastifyRequest) {
  const token = request.headers.authorization?.slice(7);
  if (!token) throw new ApiError(401,"AUTH_REQUIRED","Authentication is required.");
  const result = await cognito.send(new GetUserCommand({ AccessToken: token }));
  const email = result.UserAttributes?.find(attribute => attribute.Name==="email")?.Value;
  if (!email) throw new ApiError(422,"COGNITO_EMAIL_REQUIRED","A verified email address is required.");
  return email.trim().toLowerCase();
}

export async function businessManagementRoutes(app: FastifyInstance) {
  const defaultInvitationDays = Math.max(1, Math.floor(config.BUSINESS_INVITATION_TTL_HOURS / 24));

  app.get("/businesses/:businessId", async request => {
    const {businessId}=z.object({businessId:uuid}).parse(request.params);
    const membership=await requireBusinessAccess(pool,request,businessId);
    const business=(await pool.query(
      `SELECT id,public_name AS name,legal_name AS "legalName",status,
       verification_state AS "verificationState",category,country_region AS "countryRegion",
       city,district,address,address_zh AS "addressZh",
       name_zh AS "nameZh",name_en AS "nameEn",metro,price_range AS "priceRange",
       contact_email AS "contactEmail",phone,timezone,description,
       telegram_handle AS "telegramHandle",whatsapp_number AS "whatsappNumber",
       wechat_id AS "wechatId",
       russian_speaking AS "russianSpeaking",
       english_speaking AS "englishSpeaking",
       passport_required AS "passportRequired",
       chinese_phone_required AS "chinesePhoneRequired",
       chinese_id_required AS "chineseIdRequired",
       reservation_required AS "reservationRequired",
       payment_methods AS "paymentMethods",
       logo_key AS "logoKey",
       banner_key AS "bannerKey",
       latitude, longitude,
       amap_poi_id AS "amapPoiId",
       coalesce(metro_lines, '{}'::integer[]) AS "metroLines",
       trial_started_at AS "trialStartedAt",trial_ends_at AS "trialEndsAt",
       onboarding_required_completed_at AS "onboardingRequiredCompletedAt",
       created_at AS "createdAt" FROM businesses WHERE id=$1`,[businessId]
    )).rows[0];
    if(!business)throw new ApiError(404,"BUSINESS_NOT_FOUND","Business was not found.");

    // Restore Chinese original name from AMap when the field was cleared / never saved.
    if (
      !(String(business.nameZh ?? "").trim()) &&
      business.amapPoiId &&
      config.AMAP_SERVER_KEY
    ) {
      try {
        const detail = await amapProvider.placeDetails(String(business.amapPoiId));
        const restored = String(detail.nameZh ?? "").trim();
        if (restored) {
          await pool.query(
            `UPDATE businesses
                SET name_zh=$2, updated_at=now()
              WHERE id=$1
                AND (name_zh IS NULL OR btrim(name_zh)='')`,
            [businessId, restored],
          );
          business.nameZh = restored;
        }
      } catch {
        // Best-effort — settings still loads without AMap.
      }
    }

    const banners = await loadBusinessBanners(businessId);
    const [logoUrl, bannerUrl] = await Promise.all([
      business.logoKey ? createDownload(business.logoKey) : Promise.resolve(null),
      banners[0]?.url ??
        (business.bannerKey ? createDownload(business.bannerKey) : Promise.resolve(null)),
    ]);
    const storedLines = Array.isArray(business.metroLines)
      ? business.metroLines.map(Number).filter((n) => Number.isFinite(n) && n > 0)
      : [];
    const metroLines =
      storedLines.length > 0
        ? storedLines
        : resolveMetroLines(String(business.metro ?? ""));
    return {
      data:{
        ...business,
        latitude: business.latitude == null ? null : Number(business.latitude),
        longitude: business.longitude == null ? null : Number(business.longitude),
        logoUrl,
        bannerUrl,
        banners,
        bannerUrls: banners.map((b) => b.url),
        metroLines,
        role:membership.businessRole,
      },
    };
  });

  app.post("/businesses/:businessId/logo/presign", async (request, reply) => {
    const auth = requireUser(request);
    const {businessId}=z.object({businessId:uuid}).parse(request.params);
    await requireBusinessPermission(pool,request,businessId,"business.update");
    const body = z
      .object({
        contentType: z.string(),
        sizeBytes: z.number().int().positive().max(maxLogoBytes),
      })
      .parse(request.body);
    if (!allowedLogoTypes.has(body.contentType)) {
      throw new ApiError(415, "UNSUPPORTED_MEDIA_TYPE", "Unsupported image type.");
    }
    const upload = await createUpload(body.contentType, body.sizeBytes, auth.sub);
    return reply.code(201).send({
      data: {
        key: upload.key,
        uploadUrl: upload.url,
        expiresIn: upload.expiresIn,
      },
    });
  });

  app.put("/businesses/:businessId/logo", async (request) => {
    const auth = requireUser(request);
    const {businessId}=z.object({businessId:uuid}).parse(request.params);
    await requireBusinessPermission(pool,request,businessId,"business.update");
    const body = z
      .object({
        key: z.string().regex(PENDING_UPLOAD_KEY_PATTERN),
        contentType: z.string(),
      })
      .parse(request.body);
    assertOwnedPendingUploadKey(body.key, auth.sub);
    if (!allowedLogoTypes.has(body.contentType)) {
      throw new ApiError(415, "UNSUPPORTED_MEDIA_TYPE", "Unsupported image type.");
    }
    const head = await verifyUpload(body.key);
    if (!head.ContentLength || head.ContentLength > maxLogoBytes) {
      throw new ApiError(400, "INVALID_UPLOAD", "Uploaded object failed validation.");
    }
    await pool.query(
      `INSERT INTO media(owner_id,entity_type,entity_id,storage_key,mime_type,size_bytes,upload_completed_at)
       VALUES($1,'BUSINESS_LOGO',$2,$3,$4,$5,now())`,
      [
        auth.sub,
        businessId,
        body.key,
        head.ContentType ?? body.contentType,
        head.ContentLength,
      ],
    );
    const result = await pool.query(
      `UPDATE businesses SET logo_key=$2,updated_at=now()
       WHERE id=$1
       RETURNING id,public_name AS name,logo_key AS "logoKey"`,
      [businessId, body.key],
    );
    if (!result.rows[0]) {
      throw new ApiError(404, "BUSINESS_NOT_FOUND", "Business was not found.");
    }
    const logoUrl = await createDownload(body.key);
    await pool.query(
      `INSERT INTO platform_audit_events(actor_sub,actor_type,business_id,action,metadata,request_id)
       VALUES($1,'user',$2,'business.logo_updated',$3,$4)`,
      [auth.sub, businessId, { logoKey: body.key }, request.id],
    );
    return { data: { logoKey: body.key, logoUrl } };
  });

  app.delete("/businesses/:businessId/logo", async (request, reply) => {
    const auth = requireUser(request);
    const {businessId}=z.object({businessId:uuid}).parse(request.params);
    await requireBusinessPermission(pool,request,businessId,"business.update");
    await pool.query(
      `UPDATE businesses SET logo_key=NULL,updated_at=now() WHERE id=$1`,
      [businessId],
    );
    await pool.query(
      `INSERT INTO platform_audit_events(actor_sub,actor_type,business_id,action,metadata,request_id)
       VALUES($1,'user',$2,'business.logo_removed',$3,$4)`,
      [auth.sub, businessId, {}, request.id],
    );
    return reply.code(204).send();
  });

  app.post("/businesses/:businessId/banner/presign", async (request, reply) => {
    const auth = requireUser(request);
    const { businessId } = z.object({ businessId: uuid }).parse(request.params);
    await requireBusinessPermission(pool, request, businessId, "business.update");
    const body = z
      .object({
        contentType: z.string(),
        sizeBytes: z.number().int().positive().max(maxLogoBytes),
      })
      .parse(request.body);
    if (!allowedLogoTypes.has(body.contentType)) {
      throw new ApiError(415, "UNSUPPORTED_MEDIA_TYPE", "Unsupported image type.");
    }
    const upload = await createUpload(body.contentType, body.sizeBytes, auth.sub);
    return reply.code(201).send({
      data: {
        key: upload.key,
        uploadUrl: upload.url,
        expiresIn: upload.expiresIn,
      },
    });
  });

  app.put("/businesses/:businessId/banner", async (request) => {
    const auth = requireUser(request);
    const { businessId } = z.object({ businessId: uuid }).parse(request.params);
    await requireBusinessPermission(pool, request, businessId, "business.update");
    const body = z
      .object({
        key: z.string().regex(PENDING_UPLOAD_KEY_PATTERN),
        contentType: z.string(),
      })
      .parse(request.body);
    assertOwnedPendingUploadKey(body.key, auth.sub);
    if (!allowedLogoTypes.has(body.contentType)) {
      throw new ApiError(415, "UNSUPPORTED_MEDIA_TYPE", "Unsupported image type.");
    }
    const head = await verifyUpload(body.key);
    if (!head.ContentLength || head.ContentLength > maxLogoBytes) {
      throw new ApiError(400, "INVALID_UPLOAD", "Uploaded object failed validation.");
    }
    await pool.query(
      `INSERT INTO media(owner_id,entity_type,entity_id,storage_key,mime_type,size_bytes,upload_completed_at)
       VALUES($1,'BUSINESS_BANNER',$2,$3,$4,$5,now())`,
      [
        auth.sub,
        businessId,
        body.key,
        head.ContentType ?? body.contentType,
        head.ContentLength,
      ],
    );
    const count = (
      await pool.query(
        `SELECT count(*)::int AS n FROM business_banners WHERE business_id=$1`,
        [businessId],
      )
    ).rows[0]?.n as number;
    if (count >= maxBannersPerBusiness) {
      throw new ApiError(
        422,
        "BANNER_LIMIT",
        `At most ${maxBannersPerBusiness} banner images are allowed.`,
      );
    }
    const sortOrder = count;
    const inserted = (
      await pool.query(
        `INSERT INTO business_banners(business_id, storage_key, sort_order)
         VALUES($1,$2,$3)
         RETURNING id, storage_key AS "storageKey", sort_order AS "sortOrder"`,
        [businessId, body.key, sortOrder],
      )
    ).rows[0];
    await syncPrimaryBannerKey(businessId);
    const bannerUrl = await createDownload(body.key);
    const banners = await loadBusinessBanners(businessId);
    await pool.query(
      `INSERT INTO platform_audit_events(actor_sub,actor_type,business_id,action,metadata,request_id)
       VALUES($1,'user',$2,'business.banner_updated',$3,$4)`,
      [auth.sub, businessId, { bannerKey: body.key, bannerId: inserted.id }, request.id],
    );
    return {
      data: {
        bannerKey: body.key,
        bannerUrl,
        banner: { ...inserted, url: bannerUrl },
        banners,
        bannerUrls: banners.map((b) => b.url),
      },
    };
  });

  app.post("/businesses/:businessId/banners/presign", async (request, reply) => {
    const auth = requireUser(request);
    const { businessId } = z.object({ businessId: uuid }).parse(request.params);
    await requireBusinessPermission(pool, request, businessId, "business.update");
    const body = z
      .object({
        contentType: z.string(),
        sizeBytes: z.number().int().positive().max(maxLogoBytes),
      })
      .parse(request.body);
    if (!allowedLogoTypes.has(body.contentType)) {
      throw new ApiError(415, "UNSUPPORTED_MEDIA_TYPE", "Unsupported image type.");
    }
    const count = (
      await pool.query(
        `SELECT count(*)::int AS n FROM business_banners WHERE business_id=$1`,
        [businessId],
      )
    ).rows[0]?.n as number;
    if (count >= maxBannersPerBusiness) {
      throw new ApiError(
        422,
        "BANNER_LIMIT",
        `At most ${maxBannersPerBusiness} banner images are allowed.`,
      );
    }
    const upload = await createUpload(body.contentType, body.sizeBytes, auth.sub);
    return reply.code(201).send({
      data: {
        key: upload.key,
        uploadUrl: upload.url,
        expiresIn: upload.expiresIn,
      },
    });
  });

  app.post("/businesses/:businessId/banners", async (request, reply) => {
    const auth = requireUser(request);
    const { businessId } = z.object({ businessId: uuid }).parse(request.params);
    await requireBusinessPermission(pool, request, businessId, "business.update");
    const body = z
      .object({
        key: z.string().regex(PENDING_UPLOAD_KEY_PATTERN),
        contentType: z.string(),
      })
      .parse(request.body);
    assertOwnedPendingUploadKey(body.key, auth.sub);
    if (!allowedLogoTypes.has(body.contentType)) {
      throw new ApiError(415, "UNSUPPORTED_MEDIA_TYPE", "Unsupported image type.");
    }
    const head = await verifyUpload(body.key);
    if (!head.ContentLength || head.ContentLength > maxLogoBytes) {
      throw new ApiError(400, "INVALID_UPLOAD", "Uploaded object failed validation.");
    }
    const count = (
      await pool.query(
        `SELECT count(*)::int AS n FROM business_banners WHERE business_id=$1`,
        [businessId],
      )
    ).rows[0]?.n as number;
    if (count >= maxBannersPerBusiness) {
      throw new ApiError(
        422,
        "BANNER_LIMIT",
        `At most ${maxBannersPerBusiness} banner images are allowed.`,
      );
    }
    await pool.query(
      `INSERT INTO media(owner_id,entity_type,entity_id,storage_key,mime_type,size_bytes,upload_completed_at)
       VALUES($1,'BUSINESS_BANNER',$2,$3,$4,$5,now())`,
      [
        auth.sub,
        businessId,
        body.key,
        head.ContentType ?? body.contentType,
        head.ContentLength,
      ],
    );
    const inserted = (
      await pool.query(
        `INSERT INTO business_banners(business_id, storage_key, sort_order)
         VALUES($1,$2,$3)
         RETURNING id, storage_key AS "storageKey", sort_order AS "sortOrder"`,
        [businessId, body.key, count],
      )
    ).rows[0];
    await syncPrimaryBannerKey(businessId);
    const url = await createDownload(body.key);
    const banners = await loadBusinessBanners(businessId);
    return reply.code(201).send({
      data: {
        banner: { ...inserted, url },
        banners,
        bannerUrls: banners.map((b) => b.url),
        bannerUrl: banners[0]?.url ?? null,
      },
    });
  });

  app.delete("/businesses/:businessId/banners/:bannerId", async (request, reply) => {
    const auth = requireUser(request);
    const { businessId, bannerId } = z
      .object({ businessId: uuid, bannerId: uuid })
      .parse(request.params);
    await requireBusinessPermission(pool, request, businessId, "business.update");
    const deleted = await pool.query(
      `DELETE FROM business_banners
        WHERE id=$1 AND business_id=$2
        RETURNING id`,
      [bannerId, businessId],
    );
    if (!deleted.rowCount) {
      throw new ApiError(404, "BANNER_NOT_FOUND", "Banner image was not found.");
    }
    await syncPrimaryBannerKey(businessId);
    await pool.query(
      `INSERT INTO platform_audit_events(actor_sub,actor_type,business_id,action,metadata,request_id)
       VALUES($1,'user',$2,'business.banner_removed',$3,$4)`,
      [auth.sub, businessId, { bannerId }, request.id],
    );
    return reply.code(204).send();
  });

  app.delete("/businesses/:businessId/banner", async (request, reply) => {
    const auth = requireUser(request);
    const { businessId } = z.object({ businessId: uuid }).parse(request.params);
    await requireBusinessPermission(pool, request, businessId, "business.update");
    await pool.query(`DELETE FROM business_banners WHERE business_id=$1`, [businessId]);
    await pool.query(
      `UPDATE businesses SET banner_key=NULL,updated_at=now() WHERE id=$1`,
      [businessId],
    );
    await pool.query(
      `INSERT INTO platform_audit_events(actor_sub,actor_type,business_id,action,metadata,request_id)
       VALUES($1,'user',$2,'business.banner_removed',$3,$4)`,
      [auth.sub, businessId, {}, request.id],
    );
    return reply.code(204).send();
  });

  app.patch("/businesses/:businessId", async request => {
    const auth=requireUser(request);
    const {businessId}=z.object({businessId:uuid}).parse(request.params);
    await requireBusinessPermission(pool,request,businessId,"business.update");
    const body=z.object({
      name:z.string().trim().min(2).max(160).optional(),
      nameZh:z.string().trim().max(160).nullable().optional(),
      nameEn:z.string().trim().max(160).nullable().optional(),
      category:z.string().trim().max(80).nullable().optional(),
      countryRegion:z.string().trim().max(80).nullable().optional(),
      city:z.string().trim().max(100).nullable().optional(),
      district:z.string().trim().max(120).nullable().optional(),
      address:z.string().trim().max(300).nullable().optional(),
      addressZh:z.string().trim().max(300).nullable().optional(),
      metro:z.string().trim().max(120).nullable().optional(),
      contactEmail:z.string().email().nullable().optional(),
      phone:z.string().trim().max(40).nullable().optional(),
      telegramHandle:z.string().trim().max(120).nullable().optional(),
      whatsappNumber:z.string().trim().max(40).nullable().optional(),
      wechatId:z.string().trim().max(80).nullable().optional(),
      timezone:z.string().trim().max(80).optional(),
      description:z.string().trim().max(2000).nullable().optional(),
      priceRange:z.string().trim().max(12).nullable().optional(),
      russianSpeaking:z.boolean().optional(),
      englishSpeaking:z.boolean().optional(),
      passportRequired:z.boolean().optional(),
      chinesePhoneRequired:z.boolean().optional(),
      chineseIdRequired:z.boolean().optional(),
      reservationRequired:z.boolean().optional(),
      paymentMethods:z.array(z.string().trim().min(1).max(40)).max(12).optional(),
    }).refine(value=>Object.keys(value).length>0).parse(request.body);
    const changed=(await pool.query(
      `UPDATE businesses SET
       public_name=coalesce($2,public_name),
       legal_name=coalesce($2,legal_name),
       name_zh=coalesce($3,name_zh),
       name_en=coalesce($4,name_en),
       category=coalesce($5,category),
       country_region=coalesce($6,country_region),
       city=coalesce($7,city),
       district=coalesce($8,district),
       address=coalesce($9,address),
       address_zh=coalesce($10,address_zh),
       metro=coalesce($11,metro),
       contact_email=coalesce($12,contact_email),
       phone=coalesce($13,phone),
       timezone=coalesce($14,timezone),
       description=coalesce($15,description),
       telegram_handle=coalesce($16,telegram_handle),
       whatsapp_number=coalesce($17,whatsapp_number),
       wechat_id=coalesce($18,wechat_id),
       price_range=coalesce($19,price_range),
       russian_speaking=coalesce($20,russian_speaking),
       english_speaking=coalesce($21,english_speaking),
       passport_required=coalesce($22,passport_required),
       chinese_phone_required=coalesce($23,chinese_phone_required),
       chinese_id_required=coalesce($24,chinese_id_required),
       reservation_required=coalesce($25,reservation_required),
       payment_methods=coalesce($26,payment_methods),
       updated_at=now()
       WHERE id=$1 RETURNING id,public_name AS name,
       name_zh AS "nameZh",name_en AS "nameEn",
       category,country_region AS "countryRegion",
       city,district,address,address_zh AS "addressZh",metro,
       contact_email AS "contactEmail",phone,timezone,description,
       telegram_handle AS "telegramHandle",whatsapp_number AS "whatsappNumber",
       wechat_id AS "wechatId",price_range AS "priceRange",
       russian_speaking AS "russianSpeaking",
       english_speaking AS "englishSpeaking",
       passport_required AS "passportRequired",
       chinese_phone_required AS "chinesePhoneRequired",
       chinese_id_required AS "chineseIdRequired",
       reservation_required AS "reservationRequired",
       payment_methods AS "paymentMethods"`,
      [
        businessId,
        body.name??null,
        body.nameZh??null,
        body.nameEn??null,
        body.category??null,
        body.countryRegion??null,
        body.city??null,
        body.district??null,
        body.address??null,
        body.addressZh??null,
        body.metro??null,
        body.contactEmail??null,
        body.phone??null,
        body.timezone??null,
        body.description??null,
        body.telegramHandle??null,
        body.whatsappNumber??null,
        body.wechatId??null,
        body.priceRange??null,
        body.russianSpeaking??null,
        body.englishSpeaking??null,
        body.passportRequired??null,
        body.chinesePhoneRequired??null,
        body.chineseIdRequired??null,
        body.reservationRequired??null,
        body.paymentMethods??null,
      ]
    )).rows[0];
    await pool.query(`INSERT INTO platform_audit_events(actor_sub,actor_type,business_id,
      action,metadata,request_id) VALUES($1,'user',$2,'business.profile_updated',$3,$4)`,
      [auth.sub,businessId,{fields:Object.keys(body)},request.id]);
    return {data:changed};
  });

  app.post("/businesses/:businessId/resolve-metro", async (request) => {
    const auth = requireUser(request);
    const { businessId } = z.object({ businessId: uuid }).parse(request.params);
    await requireBusinessPermission(pool, request, businessId, "business.update");
    const row = (
      await pool.query(
        `SELECT latitude, longitude, metro FROM businesses WHERE id=$1`,
        [businessId],
      )
    ).rows[0] as
      | { latitude: unknown; longitude: unknown; metro: string | null }
      | undefined;
    if (!row) {
      throw new ApiError(404, "BUSINESS_NOT_FOUND", "Business was not found.");
    }
    const latitude =
      row.latitude == null ? null : Number(row.latitude);
    const longitude =
      row.longitude == null ? null : Number(row.longitude);
    if (
      latitude == null ||
      longitude == null ||
      !Number.isFinite(latitude) ||
      !Number.isFinite(longitude)
    ) {
      throw new ApiError(
        422,
        "LOCATION_REQUIRED",
        "Add map coordinates before resolving the nearest metro station.",
      );
    }
    const metroZhHit = await resolveNearestMetro(latitude, longitude);
    if (!metroZhHit) {
      throw new ApiError(
        404,
        "METRO_NOT_FOUND",
        "No subway station was found near this location.",
      );
    }
    const metro =
      (await translateChinesePlaceText(metroZhHit.nameZh, "metro")) ??
      metroZhHit.nameZh;
    const metroLines = metroZhHit.lines.length
      ? metroZhHit.lines
      : resolveMetroLines(metro, metroZhHit.address ?? metroZhHit.nameZh);
    const updated = (
      await pool.query(
        `UPDATE businesses SET metro=$2, metro_lines=$3::integer[], updated_at=now()
          WHERE id=$1
          RETURNING metro, metro_lines AS "metroLines"`,
        [businessId, metro, metroLines],
      )
    ).rows[0];
    await pool.query(
      `INSERT INTO platform_audit_events(
         actor_sub,actor_type,business_id,action,metadata,request_id
       ) VALUES($1,'user',$2,'business.metro_resolved',$3,$4)`,
      [
        auth.sub,
        businessId,
        {
          metro,
          metroZh: metroZhHit.nameZh,
          metroLines,
          previous: row.metro ?? null,
        },
        request.id,
      ],
    );
    return {
      data: {
        metro: updated.metro as string,
        metroLines: Array.isArray(updated.metroLines)
          ? updated.metroLines.map(Number)
          : metroLines,
      },
    };
  });

  app.post("/businesses/:businessId/translate-place-fields", async (request) => {
    const auth = requireUser(request);
    const { businessId } = z.object({ businessId: uuid }).parse(request.params);
    await requireBusinessPermission(pool, request, businessId, "business.update");
    const body = z
      .object({
        addressZh: z.string().trim().max(500).optional(),
        metro: z.string().trim().max(120).optional(),
        persist: z.boolean().optional(),
      })
      .parse(request.body ?? {});

    const row = (
      await pool.query(
        `SELECT address, address_zh AS "addressZh", metro
           FROM businesses WHERE id=$1`,
        [businessId],
      )
    ).rows[0] as
      | { address: string | null; addressZh: string | null; metro: string | null }
      | undefined;
    if (!row) {
      throw new ApiError(404, "BUSINESS_NOT_FOUND", "Business was not found.");
    }

    let addressZh = (body.addressZh ?? row.addressZh ?? "").trim();
    let address = (row.address ?? "").trim();
    let metro = (body.metro ?? row.metro ?? "").trim();

    // Heal: Chinese accidentally stored in the translation column.
    if (hasCjk(address)) {
      if (!addressZh) addressZh = address;
      address = "";
    }

    // Move AMap "…(…地铁站…)" walking note out of the address into metro.
    if (addressZh) {
      const split = splitMetroFromChineseAddress(addressZh);
      addressZh = split.addressZh;
      if (split.metroZh && (!metro || hasCjk(metro))) {
        metro = split.metroZh;
      }
    }
    if (address && hasCjk(address) === false) {
      // Also strip any leftover English metro walking clause from prior bad translates.
      address = address
        .replace(/\([^)]*metro[^)]*\)/gi, "")
        .replace(/\s{2,}/g, " ")
        .replace(/,\s*,/g, ",")
        .trim();
    }

    if (addressZh && (!address || hasCjk(address))) {
      address = (await translateChinesePlaceText(addressZh, "address")) ?? "";
    }
    if (metro && hasCjk(metro)) {
      metro = (await translateChinesePlaceText(metro, "metro")) ?? metro;
    }

    if (body.persist !== false) {
      await pool.query(
        `UPDATE businesses
            SET address=$2,
                address_zh=coalesce(nullif($3,''), address_zh),
                metro=coalesce(nullif($4,''), metro),
                updated_at=now()
          WHERE id=$1`,
        [businessId, address || null, addressZh || null, metro || null],
      );
      await pool.query(
        `INSERT INTO platform_audit_events(
           actor_sub,actor_type,business_id,action,metadata,request_id
         ) VALUES($1,'user',$2,'business.place_fields_translated',$3,$4)`,
        [
          auth.sub,
          businessId,
          { address, addressZh, metro },
          request.id,
        ],
      );
    }

    return {
      data: {
        address: address || null,
        addressZh: addressZh || null,
        metro: metro || null,
      },
    };
  });

  app.post("/businesses/:businessId/ensure-primary-location", async (request) => {
    const auth = requireUser(request);
    const { businessId } = z.object({ businessId: uuid }).parse(request.params);
    await requireBusinessPermission(pool, request, businessId, "business.update");

    const existing = await pool.query(
      `SELECT id FROM business_locations
        WHERE business_id=$1 AND deleted_at IS NULL
        LIMIT 1`,
      [businessId],
    );
    if (existing.rows[0]) {
      const locations = await pool.query(
        `SELECT * FROM business_locations
          WHERE business_id=$1 AND deleted_at IS NULL
          ORDER BY created_at DESC`,
        [businessId],
      );
      return {
        data: {
          created: false,
          locations: locations.rows.map((row) => ({
            id: row.id,
            businessId: row.business_id,
            name: row.name,
            address: row.address,
            timezone: row.timezone,
            active: row.active,
            latitude: row.latitude == null ? null : Number(row.latitude),
            longitude: row.longitude == null ? null : Number(row.longitude),
            amapPlaceId: row.amap_place_id ?? null,
          })),
        },
      };
    }

    const business = (
      await pool.query(
        `SELECT public_name, name_zh, address, address_zh, timezone,
                latitude, longitude, amap_poi_id
           FROM businesses WHERE id=$1`,
        [businessId],
      )
    ).rows[0] as
      | {
          public_name: string;
          name_zh: string | null;
          address: string | null;
          address_zh: string | null;
          timezone: string | null;
          latitude: unknown;
          longitude: unknown;
          amap_poi_id: string | null;
        }
      | undefined;
    if (!business) {
      throw new ApiError(404, "BUSINESS_NOT_FOUND", "Business was not found.");
    }

    const address =
      (business.address_zh || business.address || "").trim() ||
      business.public_name;
    const name =
      (business.name_zh || business.public_name || "Primary location").trim();
    const latitude =
      business.latitude == null ? null : Number(business.latitude);
    const longitude =
      business.longitude == null ? null : Number(business.longitude);

    const created = (
      await pool.query(
        `INSERT INTO business_locations(
           business_id, name, address, timezone, active,
           latitude, longitude, amap_place_id
         ) VALUES ($1,$2,$3,$4,true,$5,$6,$7)
         RETURNING *`,
        [
          businessId,
          name,
          address,
          business.timezone || "Asia/Shanghai",
          latitude != null && Number.isFinite(latitude) ? latitude : null,
          longitude != null && Number.isFinite(longitude) ? longitude : null,
          business.amap_poi_id,
        ],
      )
    ).rows[0];

    await pool.query(
      `INSERT INTO platform_audit_events(
         actor_sub,actor_type,business_id,action,metadata,request_id
       ) VALUES($1,'user',$2,'business.primary_location_ensured',$3,$4)`,
      [auth.sub, businessId, { locationId: created.id }, request.id],
    );

    return {
      data: {
        created: true,
        locations: [
          {
            id: created.id,
            businessId: created.business_id,
            name: created.name,
            address: created.address,
            timezone: created.timezone,
            active: created.active,
            latitude:
              created.latitude == null ? null : Number(created.latitude),
            longitude:
              created.longitude == null ? null : Number(created.longitude),
            amapPlaceId: created.amap_place_id ?? null,
          },
        ],
      },
    };
  });

  app.get("/businesses/:businessId/customers", async request => {
    const {businessId}=z.object({businessId:uuid}).parse(request.params);
    await requireBusinessAccess(pool,request,businessId);
    const result=await pool.query(
      `SELECT customer_id AS "customerSub",max(customer_name) AS name,
       max(customer_email) AS email,max(customer_phone) AS phone,
       count(*)::int AS bookings,max(starts_at) AS "lastBookingAt",
       sum(total_minor)::bigint AS "lifetimeValueMinor",max(currency) AS currency
       FROM bookings WHERE business_id=$1 AND deleted_at IS NULL GROUP BY customer_id
       ORDER BY max(starts_at) DESC LIMIT 250`,[businessId]);
    return {data:result.rows};
  });

  app.get("/businesses/:businessId/analytics", async request => {
    const {businessId}=z.object({businessId:uuid}).parse(request.params);
    await requireBusinessAccess(pool,request,businessId);
    const range = z.object({
      from: z.string().date().optional(),
      to: z.string().date().optional(),
    }).parse(request.query);
    const data = await buildBusinessAnalytics(businessId, range.from, range.to);
    return {data};
  });

  app.get("/businesses/:businessId/analytics/export", async request => {
    const {businessId}=z.object({businessId:uuid}).parse(request.params);
    await requireBusinessAccess(pool,request,businessId);
    const range = z.object({
      from: z.string().date().optional(),
      to: z.string().date().optional(),
      format: z.enum(["json"]).default("json"),
    }).parse(request.query);
    const data = await buildBusinessAnalytics(businessId, range.from, range.to);
    return {data: {...data, format: range.format}};
  });

  app.post("/businesses", async (request, reply) => {
    const auth = requireUser(request);
    const body = z.object({
      name:z.string().trim().min(2).max(160),
      category:z.string().trim().min(2).max(80),
      countryRegion:z.string().trim().min(2).max(80),
      city:z.string().trim().min(1).max(100),
      address:z.string().trim().max(300).optional(),
      contactEmail: z.preprocess(
        (value) =>
          typeof value === "string" && value.trim() === "" ? undefined : value,
        z.string().trim().email().optional(),
      ),
      phone:z.string().trim().max(40).optional(),
      telegramHandle:z.string().trim().max(120).optional(),
      whatsappNumber:z.string().trim().max(40).optional(),
      wechatId:z.string().trim().max(80).optional(),
      timezone:z.string().trim().min(1).max(80),
      description:z.string().trim().max(2000).optional()
    }).strict().parse(request.body);
    const contactEmail = body.contactEmail?.trim()
      ? body.contactEmail.trim().toLowerCase()
      : null;
    const phone = body.phone?.trim() || null;
    const telegramHandle = body.telegramHandle?.trim() || null;
    const whatsappNumber = body.whatsappNumber?.trim() || null;
    const wechatId = body.wechatId?.trim() || null;
    if (!contactEmail && !phone && !telegramHandle && !whatsappNumber && !wechatId) {
      throw new ApiError(
        400,
        "VALIDATION_ERROR",
        "Provide at least one contact method (phone, WeChat, Telegram, WhatsApp, or email).",
      );
    }
    const created = await inTransaction(async client => {
      const business = (await client.query(
        `INSERT INTO businesses(
          legal_name,public_name,category,country_region,city,address,contact_email,
          phone,timezone,description,telegram_handle,whatsapp_number,wechat_id
        ) VALUES($1,$1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12)
        RETURNING id,public_name AS "businessName",status,created_at AS "createdAt"`,
        [body.name,body.category,body.countryRegion,body.city,body.address??null,
          contactEmail,phone,body.timezone,body.description??null,
          telegramHandle,whatsappNumber,wechatId]
      )).rows[0];
      await client.query(
        `INSERT INTO business_memberships(
          business_id,user_id,role,invitation_state,business_role,status
        ) VALUES($1,$2,'BUSINESS_OWNER','ACCEPTED','owner','active')`,
        [business.id,auth.sub]
      );
      await audit(client,{actor:auth.sub,action:"business.created",
        businessId:business.id,requestId:request.id});
      await audit(client,{actor:auth.sub,action:"business.owner_created",
        businessId:business.id,target:auth.sub,requestId:request.id});
      return { business, membership:{
        businessId:business.id,businessName:business.businessName,
        role:"owner",status:"active"
      }};
    });
    return reply.code(201).send({data:created});
  });

  app.post("/businesses/:businessId/trial/start", async request => {
    const auth = requireUser(request);
    const { businessId } = z.object({ businessId: uuid }).parse(request.params);
    await requireBusinessPermission(pool, request, businessId, "billing.manage");
    const trialDays = 14;
    const result = await inTransaction(async (client) => {
      const existing = (
        await client.query(
          `SELECT id,
                  trial_started_at AS "trialStartedAt",
                  trial_ends_at AS "trialEndsAt",
                  onboarding_required_completed_at AS "onboardingRequiredCompletedAt"
             FROM businesses WHERE id=$1 FOR UPDATE`,
          [businessId],
        )
      ).rows[0];
      if (!existing) {
        throw new ApiError(404, "BUSINESS_NOT_FOUND", "Business was not found.");
      }
      if (existing.trialStartedAt) {
        return {
          started: false,
          trialStartedAt: existing.trialStartedAt,
          trialEndsAt: existing.trialEndsAt,
          onboardingRequiredCompletedAt: existing.onboardingRequiredCompletedAt,
        };
      }
      const updated = (
        await client.query(
          `UPDATE businesses SET
             trial_started_at = now(),
             trial_ends_at = now() + make_interval(days => $2::int),
             onboarding_required_completed_at = coalesce(onboarding_required_completed_at, now()),
             updated_at = now()
           WHERE id=$1
           RETURNING trial_started_at AS "trialStartedAt",
                     trial_ends_at AS "trialEndsAt",
                     onboarding_required_completed_at AS "onboardingRequiredCompletedAt"`,
          [businessId, trialDays],
        )
      ).rows[0];
      await audit(client, {
        actor: auth.sub,
        action: "business.trial_started",
        businessId,
        requestId: request.id,
        metadata: { trialDays },
      });
      return {
        started: true,
        trialStartedAt: updated.trialStartedAt,
        trialEndsAt: updated.trialEndsAt,
        onboardingRequiredCompletedAt: updated.onboardingRequiredCompletedAt,
      };
    });
    return { data: result };
  });

  app.get("/businesses/:businessId/members", async request => {
    const {businessId}=z.object({businessId:uuid}).parse(request.params);
    await requireBusinessAccess(pool,request,businessId);
    const result=await pool.query(
      `SELECT u.id AS "userSub",u.email,u.display_name AS "displayName",
              bm.business_role AS role,bm.status,bm.created_at AS "createdAt"
         FROM business_memberships bm JOIN users u ON u.id=bm.user_id
        WHERE bm.business_id=$1 ORDER BY bm.created_at`,
      [businessId]
    );
    return {data:result.rows};
  });

  app.get("/businesses/:businessId/invitations", async request => {
    const {businessId}=z.object({businessId:uuid}).parse(request.params);
    await requireBusinessPermission(pool,request,businessId,"members.manage");
    const result=await pool.query(
      `SELECT bi.id,bi.email_normalized AS email,bi.role,bi.status,
              bi.delivery_status AS "deliveryStatus",
              bi.delivery_error_code AS "deliveryErrorCode",
              bi.delivery_error_category AS "deliveryErrorCategory",
              bi.provider_message_id AS "providerMessageId",
              bi.personal_message AS "personalMessage",bi.expires_at AS "expiresAt",
              bi.accepted_at AS "acceptedAt",bi.revoked_at AS "revokedAt",
              bi.last_sent_at AS "lastSentAt",bi.created_at AS "createdAt",
              u.display_name AS "invitedBy"
         FROM business_invitations bi JOIN users u ON u.id=bi.invited_by_sub
        WHERE bi.business_id=$1 ORDER BY bi.created_at DESC`,[businessId]
    );
    return {data:result.rows};
  });

  app.post("/businesses/:businessId/invitations", async (request,reply) => {
    const auth=requireUser(request);
    const {businessId}=z.object({businessId:uuid}).parse(request.params);
    const actor=await requireBusinessPermission(pool,request,businessId,"members.manage");
    const body=z.object({
      email:z.string().email(),
      role:invitibleRole,
      firstName:z.string().trim().min(1).max(80).optional(),
      personalMessage:z.string().trim().max(1000).optional(),
      expiresInDays:z.number().int().min(1).max(30).default(defaultInvitationDays),
    }).parse(request.body);
    assertGrantable(actor.businessRole,body.role);
    const rawToken=randomBytes(32).toString("base64url");
    const tokenHash=createHash("sha256").update(rawToken).digest("hex");
    const invitation=(await pool.query(
      `INSERT INTO business_invitations(
         business_id,email_normalized,role,token_hash,invited_by_sub,personal_message,
         recipient_first_name,expires_at,last_sent_at
       ) VALUES($1,$2,$3,$4,$5,$6,$7,now()+make_interval(days=>$8),now())
       RETURNING id,email_normalized AS email,role,status,expires_at AS "expiresAt",
                 recipient_first_name AS "firstName"`,
      [businessId,body.email.trim().toLowerCase(),body.role,tokenHash,auth.sub,
        body.personalMessage??null,body.firstName??null,body.expiresInDays]
    )).rows[0];
    await pool.query(
      `INSERT INTO platform_audit_events(
         actor_sub,actor_type,business_id,action,metadata,request_id
       ) VALUES($1,'user',$2,'business.invitation_created',$3,$4)`,
      [auth.sub,businessId,{invitationId:invitation.id,role:body.role},request.id]
    );
    const context=(await pool.query(`SELECT b.public_name AS "businessName",
      ${inviterNameSql} AS "inviterName" FROM businesses b JOIN users u ON u.id=$2 WHERE b.id=$1`,
      [businessId,auth.sub])).rows[0];
    let deliveryStatus: "sent" | "logged" | "disabled" = "logged";
    let providerMessageId: string | null = null;
    try{
      const delivery = await teamInvitationMailer.send({to:invitation.email,role:invitation.role,
        expiresAt:invitation.expiresAt,businessName:context.businessName,
        inviterName:context.inviterName,firstName:body.firstName,
        personalMessage:body.personalMessage,
        acceptanceUrl:`${config.BUSINESS_PORTAL_URL}/invite/business?token=${encodeURIComponent(rawToken)}`});
      deliveryStatus = delivery.status;
      providerMessageId = delivery.providerMessageId;
      await pool.query(`UPDATE business_invitations
        SET delivery_status=$2,delivery_error_code=NULL,delivery_error_category=NULL,
            provider_message_id=$3,send_attempt_count=send_attempt_count+1,updated_at=now()
        WHERE id=$1`, [invitation.id, delivery.status, delivery.providerMessageId]);
    }catch(error){
      const metadata = deliveryErrorMetadata(error);
      await pool.query(`UPDATE business_invitations
        SET delivery_status='failed',delivery_error_code=$2,delivery_error_category=$3,
            provider_message_id=NULL,send_attempt_count=send_attempt_count+1,updated_at=now()
        WHERE id=$1`, [invitation.id, metadata.code, metadata.category]);
      throw invitationDeliveryApiError(
        metadata.code,
        "Invitation was saved but email delivery failed."
      );
    }
    return reply.code(201).send({data:{
      invitation,
      deliveryStatus,
      providerMessageId
    }});
  });

  app.get("/business-invitations/preview",async request=>{
    const {token}=z.object({token:z.string().min(32).max(200)}).parse(request.query);
    const tokenHash=createHash("sha256").update(token).digest("hex");
    const invitation=(await pool.query(`SELECT bi.status,bi.role,bi.expires_at AS "expiresAt",
      bi.recipient_first_name AS "firstName",
      b.public_name AS "businessName",${inviterNameSql} AS "inviterName"
      FROM business_invitations bi JOIN businesses b ON b.id=bi.business_id
      JOIN users u ON u.id=bi.invited_by_sub WHERE bi.token_hash=$1`,[tokenHash])).rows[0];
    if(!invitation)throw new ApiError(404,"INVITATION_NOT_FOUND","Invitation was not found.");
    return {data:{...invitation,status:new Date(invitation.expiresAt)<=new Date()&&invitation.status==="pending"?"expired":invitation.status}};
  });

  app.post("/businesses/:businessId/invitations/:invitationId/resend",async request=>{
    const auth=requireUser(request);const params=z.object({businessId:uuid,invitationId:uuid}).parse(request.params);
    const actor=await requireBusinessPermission(pool,request,params.businessId,"members.manage");
    const {reason,expiresInDays=defaultInvitationDays}=z.object({reason:z.string().trim().min(3).max(500),
      expiresInDays:z.number().int().min(1).max(30).optional()}).parse(request.body);
    const current=(await pool.query(`SELECT * FROM business_invitations
      WHERE id=$1 AND business_id=$2`,[params.invitationId,params.businessId])).rows[0];
    if(!current)throw new ApiError(404,"INVITATION_NOT_FOUND","Invitation was not found.");
    assertGrantable(actor.businessRole,current.role);
    if(current.status!=="pending"||new Date(current.expires_at)<=new Date())
      throw new ApiError(409,"INVITATION_NOT_PENDING","Only a pending, unexpired invitation can be resent.");
    if(current.last_sent_at&&Date.now()-new Date(current.last_sent_at).getTime()<60_000)
      throw new ApiError(429,"INVITATION_RESEND_COOLDOWN","Wait one minute before resending.");
    const rawToken=randomBytes(32).toString("base64url");
    const tokenHash=createHash("sha256").update(rawToken).digest("hex");
    await pool.query(`UPDATE business_invitations SET token_hash=$2,expires_at=now()+make_interval(days=>$3),
      last_sent_at=now(),delivery_status='pending',updated_at=now() WHERE id=$1`,
      [params.invitationId,tokenHash,expiresInDays]);
    const context=(await pool.query(`SELECT b.public_name AS "businessName",
      ${inviterNameSql} AS "inviterName"
      FROM businesses b JOIN users u ON u.id=$2 WHERE b.id=$1`,[params.businessId,auth.sub])).rows[0];
    let deliveryStatus: "sent" | "logged" | "disabled" = "logged";
    let providerMessageId: string | null = null;
    try{
      const delivery = await teamInvitationMailer.send({to:current.email_normalized,role:current.role,
      expiresAt:new Date(Date.now()+expiresInDays*86400000),businessName:context.businessName,
      inviterName:context.inviterName,firstName:current.recipient_first_name ?? undefined,
      personalMessage:current.personal_message,
      acceptanceUrl:`${config.BUSINESS_PORTAL_URL}/invite/business?token=${encodeURIComponent(rawToken)}`});
      deliveryStatus = delivery.status;
      providerMessageId = delivery.providerMessageId;
      await pool.query(`UPDATE business_invitations
        SET delivery_status=$2,delivery_error_code=NULL,delivery_error_category=NULL,
            provider_message_id=$3,send_attempt_count=send_attempt_count+1,updated_at=now()
        WHERE id=$1`, [params.invitationId, delivery.status, delivery.providerMessageId]);
    }catch(error){
      const metadata = deliveryErrorMetadata(error);
      await pool.query(`UPDATE business_invitations
        SET delivery_status='failed',delivery_error_code=$2,delivery_error_category=$3,
            provider_message_id=NULL,send_attempt_count=send_attempt_count+1,updated_at=now()
        WHERE id=$1`, [params.invitationId, metadata.code, metadata.category]);
      throw invitationDeliveryApiError(
        metadata.code,
        "Invitation token rotated but email delivery failed."
      );}
    await pool.query(`INSERT INTO platform_audit_events(actor_sub,actor_type,business_id,action,
      reason,metadata,request_id) VALUES($1,'user',$2,'business.invitation_resent',$3,$4,$5)`,
      [auth.sub,params.businessId,reason,{invitationId:params.invitationId},request.id]);
    return {data:{id:params.invitationId,status:"pending",deliveryStatus,providerMessageId}};
  });

  app.post("/businesses/:businessId/invitations/:invitationId/revoke",async request=>{
    const auth=requireUser(request);const params=z.object({businessId:uuid,invitationId:uuid}).parse(request.params);
    await requireBusinessPermission(pool,request,params.businessId,"members.manage");
    const {reason}=z.object({reason:z.string().trim().min(3).max(500)}).parse(request.body);
    const changed=(await pool.query(`UPDATE business_invitations SET status='revoked',
      revoked_at=now(),token_hash=encode(gen_random_bytes(32),'hex'),updated_at=now()
      WHERE id=$1 AND business_id=$2 AND status='pending' RETURNING id`,
      [params.invitationId,params.businessId])).rows[0];
    if(!changed)throw new ApiError(404,"INVITATION_NOT_FOUND","Pending invitation was not found.");
    await pool.query(`INSERT INTO platform_audit_events(actor_sub,actor_type,business_id,action,
      reason,metadata,request_id) VALUES($1,'user',$2,'business.invitation_revoked',$3,$4,$5)`,
      [auth.sub,params.businessId,reason,{invitationId:params.invitationId},request.id]);
    return {data:{id:params.invitationId,status:"revoked"}};
  });

  app.post("/business-invitations/accept", async request => {
    const auth=requireUser(request);
    const body=z.object({token:z.string().min(32).max(200)}).parse(request.body);
    const email=await authenticatedEmail(request);
    const tokenHash=createHash("sha256").update(body.token).digest("hex");
    return {data:await inTransaction(async client => {
      const invitation=(await client.query<{
        id:string;business_id:string;email_normalized:string;role:BusinessRole;
        status:string;expires_at:Date
      }>(`SELECT * FROM business_invitations WHERE token_hash=$1 FOR UPDATE`,
        [tokenHash])).rows[0];
      if(!invitation)throw new ApiError(404,"INVITATION_NOT_FOUND","Invitation was not found.");
      if(invitation.status==="accepted"){
        const existing=(await client.query(`SELECT business_role AS role,status FROM business_memberships
          WHERE business_id=$1 AND user_id=$2`,[invitation.business_id,auth.sub])).rows[0];
        if(existing?.status==="active")return {businessId:invitation.business_id,
          role:existing.role,status:existing.status,idempotent:true};
      }
      if(invitation.status!=="pending")throw new ApiError(409,"INVITATION_ALREADY_USED","Invitation is no longer pending.");
      if(new Date(invitation.expires_at)<=new Date())throw new ApiError(410,"INVITATION_EXPIRED","Invitation has expired.");
      if(invitation.email_normalized.toLowerCase()!==email)throw new ApiError(403,"INVITATION_EMAIL_MISMATCH","Sign in with the invited email.");
      await client.query(
        `INSERT INTO business_memberships(
           business_id,user_id,role,invitation_state,business_role,status
         ) VALUES($1,$2,$3,'ACCEPTED',$4,'active')
         ON CONFLICT(business_id,user_id) DO UPDATE SET
           business_role=excluded.business_role,status='active',
           invitation_state='ACCEPTED',updated_at=now()`,
        [invitation.business_id,auth.sub,legacyRole[invitation.role],invitation.role]
      );
      await client.query(
        `UPDATE business_invitations SET status='accepted',accepted_at=now(),
          updated_at=now() WHERE id=$1`,[invitation.id]
      );
      await audit(client,{actor:auth.sub,action:"business.invitation_accepted",
        businessId:invitation.business_id,target:auth.sub,requestId:request.id,
        metadata:{invitationId:invitation.id}});
      return {businessId:invitation.business_id,role:invitation.role,status:"active"};
    })};
  });

  app.patch("/businesses/:businessId/members/:userSub", async request => {
    const auth=requireUser(request);
    const params=z.object({businessId:uuid,userSub:uuid}).parse(request.params);
    const actor=await requireBusinessPermission(pool,request,params.businessId,"members.manage");
    const body=z.object({role:businessRole.optional(),status:z.enum(["active","inactive"]).optional(),
      reason:z.string().trim().min(3).max(500)}).refine(value=>value.role||value.status).parse(request.body);
    const target=(await pool.query<{business_role:BusinessRole,status:string}>(
      `SELECT business_role,status FROM business_memberships WHERE business_id=$1 AND user_id=$2`,
      [params.businessId,params.userSub])).rows[0];
    if(!target)throw new ApiError(404,"MEMBERSHIP_NOT_FOUND","Membership was not found.");
    if(target.business_role==="owner"&&actor.businessRole!=="owner")
      throw new ApiError(403,"BUSINESS_PERMISSION_REQUIRED","Only an owner can change an owner.");
    if(body.role&&body.role!=="owner")assertGrantable(actor.businessRole,body.role);
    if(body.role==="owner"&&actor.businessRole!=="owner")
      throw new ApiError(403,"BUSINESS_PERMISSION_REQUIRED","Only an owner can transfer ownership.");
    const updated=await inTransaction(async client=>{
      const membership=(await client.query(
        `UPDATE business_memberships SET
          business_role=coalesce($3,business_role),
          role=coalesce($4::user_role,role),status=coalesce($5,status),updated_at=now()
         WHERE business_id=$1 AND user_id=$2
         RETURNING user_id AS "userSub",business_role AS role,status`,
        [params.businessId,params.userSub,body.role,
          body.role?legacyRole[body.role]:null,body.status]
      )).rows[0];
      if(!membership)throw new ApiError(404,"MEMBERSHIP_NOT_FOUND","Membership was not found.");
      await audit(client,{actor:auth.sub,action:"business.membership_changed",
        businessId:params.businessId,target:params.userSub,reason:body.reason,
        requestId:request.id,metadata:{role:body.role,status:body.status}});
      return membership;
    });
    return {data:updated};
  });

  app.delete("/businesses/:businessId/members/:userSub",async(request,reply)=>{
    const auth=requireUser(request);const params=z.object({businessId:uuid,userSub:uuid}).parse(request.params);
    const actor=await requireBusinessPermission(pool,request,params.businessId,"members.manage");
    const {reason}=z.object({reason:z.string().trim().min(3).max(500)}).parse(request.body);
    const target=(await pool.query<{business_role:BusinessRole}>(
      "SELECT business_role FROM business_memberships WHERE business_id=$1 AND user_id=$2",
      [params.businessId,params.userSub])).rows[0];
    if(!target)throw new ApiError(404,"MEMBERSHIP_NOT_FOUND","Membership was not found.");
    if(target.business_role==="owner"&&actor.businessRole!=="owner")
      throw new ApiError(403,"BUSINESS_PERMISSION_REQUIRED","Only an owner can remove an owner.");
    await inTransaction(async client=>{
      await client.query("DELETE FROM business_memberships WHERE business_id=$1 AND user_id=$2",
        [params.businessId,params.userSub]);
      await audit(client,{actor:auth.sub,action:"business.membership_removed",
        businessId:params.businessId,target:params.userSub,reason,requestId:request.id,
        metadata:{previousRole:target.business_role}});
    });
    return reply.code(204).send();
  });
}
