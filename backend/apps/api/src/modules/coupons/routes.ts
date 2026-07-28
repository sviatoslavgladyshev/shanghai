import type { FastifyInstance } from "fastify";
import { z } from "zod";
import { pool, inTransaction } from "../../database/pool.js";
import { COMMERCE_DEMO_BUSINESS_ID_SQL } from "../../lib/commerce-demo.js";
import { ApiError } from "../../lib/errors.js";
import { requireUser } from "../../plugins/auth.js";
import { createNotificationEvent, requireBusinessAccess, requireBusinessPermission } from "../commerce/support.js";

const uuid=z.string().uuid();
const couponBody=z.object({
  businessId:uuid,title:z.record(z.string(),z.string()),description:z.record(z.string(),z.string()).default({}),
  terms:z.record(z.string(),z.unknown()).default({}),
  type:z.enum(["PERCENTAGE_DISCOUNT","FIXED_AMOUNT_DISCOUNT","FREE_ITEM","FREE_SERVICE","BUY_ONE_GET_ONE","FIRST_BOOKING_DISCOUNT","NEW_CUSTOMER_DISCOUNT","MINIMUM_SPEND_DISCOUNT","SERVICE_SPECIFIC_DISCOUNT","LOCATION_SPECIFIC_DISCOUNT","TIME_LIMITED_OFFER"]),
  code:z.string().min(3).max(40).optional(),discountPercentage:z.number().min(0).max(100).optional(),
  discountMinor:z.number().int().min(0).optional(),currency:z.string().length(3).optional(),
  minimumSpendMinor:z.number().int().min(0).default(0),maximumDiscountMinor:z.number().int().min(0).optional(),
  totalRedemptionLimit:z.number().int().positive().optional(),perCustomerLimit:z.number().int().positive().default(1),
  startsAt:z.string().datetime(),expiresAt:z.string().datetime(),requiresClaim:z.boolean().default(false),
  autoApply:z.boolean().default(false),firstBookingOnly:z.boolean().default(false),
  newCustomerOnly:z.boolean().default(false),combinable:z.boolean().default(false)
});

export async function couponRoutes(app:FastifyInstance){
  app.get("/coupons/me",async(request)=>{
    const auth=requireUser(request);
    const result=await pool.query(
      `SELECT c.*,
              cc.claimed_at,
              cc.status AS claim_status,
              true AS claimed,
              b.public_name AS business_name,
              (
                SELECT cr.redeemed_at
                  FROM coupon_redemptions cr
                 WHERE cr.coupon_id = c.id
                   AND cr.customer_id = cc.customer_id
                   AND cr.status = 'REDEEMED'
                 ORDER BY cr.redeemed_at DESC
                 LIMIT 1
              ) AS redeemed_at
         FROM customer_coupons cc
         JOIN coupons c ON c.id = cc.coupon_id
         JOIN businesses b ON b.id = c.business_id
        WHERE cc.customer_id = $1
        ORDER BY
          CASE
            WHEN cc.status = 'REDEEMED' THEN 2
            WHEN c.expires_at <= now() OR c.status = 'EXPIRED' THEN 3
            ELSE 1
          END,
          c.expires_at ASC,
          cc.claimed_at DESC`,
      [auth.sub],
    );
    return {data:result.rows};
  });
  app.get("/coupons/:couponId",async(request)=>{
    const {couponId}=z.object({couponId:uuid}).parse(request.params);
    const customerId = request.auth?.sub ?? null;
    const result=await pool.query(
      `SELECT c.*,
              b.public_name AS business_name,
              exists(
                SELECT 1 FROM customer_coupons cc
                 WHERE cc.coupon_id = c.id AND cc.customer_id = $2
              ) AS claimed,
              (
                SELECT cc.status FROM customer_coupons cc
                 WHERE cc.coupon_id = c.id AND cc.customer_id = $2
                 LIMIT 1
              ) AS claim_status,
              (
                SELECT cc.claimed_at FROM customer_coupons cc
                 WHERE cc.coupon_id = c.id AND cc.customer_id = $2
                 LIMIT 1
              ) AS claimed_at,
              (
                SELECT cr.redeemed_at
                  FROM coupon_redemptions cr
                 WHERE cr.coupon_id = c.id
                   AND cr.customer_id = $2
                   AND cr.status = 'REDEEMED'
                 ORDER BY cr.redeemed_at DESC
                 LIMIT 1
              ) AS redeemed_at
         FROM coupons c
         JOIN businesses b ON b.id = c.business_id
        WHERE c.id = $1 AND c.deleted_at IS NULL`,
      [couponId, customerId],
    );
    if(!result.rows[0]) throw new ApiError(404,"COUPON_NOT_FOUND","Coupon was not found.");
    return {data:result.rows[0]};
  });
  app.get("/coupons",async(request)=>{
    const query=z.object({businessId:uuid.optional(),limit:z.coerce.number().int().max(100).default(30)}).parse(request.query);
    const result=await pool.query(
      `SELECT c.*,
              exists(SELECT 1 FROM customer_coupons cc WHERE cc.coupon_id=c.id AND cc.customer_id=$1) claimed,
              b.public_name AS business_name
         FROM coupons c
         JOIN businesses b ON b.id = c.business_id
        WHERE c.active AND c.status='ACTIVE' AND now() BETWEEN c.starts_at AND c.expires_at
          AND b.status = 'ACTIVE'
          AND b.id NOT IN (${COMMERCE_DEMO_BUSINESS_ID_SQL})
          AND ($2::uuid IS NULL OR c.business_id=$2) AND c.deleted_at IS NULL
        ORDER BY c.expires_at LIMIT $3`,
      [request.auth?.sub??null,query.businessId??null,query.limit]);
    return {data:result.rows};
  });
  app.post("/coupons/:couponId/claim",async(request)=>{
    const auth=requireUser(request);const {couponId}=z.object({couponId:uuid}).parse(request.params);
    return inTransaction(async client=>{
      const coupon=(await client.query<any>("SELECT * FROM coupons WHERE id=$1 FOR UPDATE",[couponId])).rows[0];
      if(!coupon||!coupon.active||coupon.status!=="ACTIVE"||new Date()>=coupon.expires_at) throw new ApiError(422,"COUPON_INACTIVE","Coupon cannot be claimed.");
      await client.query("INSERT INTO customer_coupons(coupon_id,customer_id) VALUES($1,$2) ON CONFLICT DO NOTHING",[couponId,auth.sub]);
      await createNotificationEvent(client,{type:"COUPON_CLAIMED",aggregateType:"COUPON",aggregateId:couponId,recipientId:auth.sub,actorId:auth.sub,businessId:coupon.business_id,deduplicationKey:`coupon-claimed:${couponId}:${auth.sub}`,deepLink:`/coupons/${couponId}`});
      return {data:{couponId,status:"CLAIMED"}};
    });
  });
  app.delete("/coupons/:couponId/claim",async(request)=>{
    const auth=requireUser(request);const {couponId}=z.object({couponId:uuid}).parse(request.params);
    await pool.query("DELETE FROM customer_coupons WHERE coupon_id=$1 AND customer_id=$2 AND status='CLAIMED'",[couponId,auth.sub]);
    return {data:{couponId,status:"REMOVED"}};
  });
  app.post("/coupons/validate",async(request)=>{
    const auth=requireUser(request);
    const body=z.object({couponId:uuid,businessId:uuid,locationId:uuid.optional(),serviceId:uuid.optional(),subtotalMinor:z.number().int().min(0),startsAt:z.string().datetime()}).parse(request.body);
    const c=(await pool.query<any>("SELECT * FROM coupons WHERE id=$1 AND business_id=$2",[body.couponId,body.businessId])).rows[0];
    if(!c||!c.active||c.status!=="ACTIVE") throw new ApiError(422,"COUPON_INACTIVE","Coupon is inactive.");
    if(new Date(body.startsAt)<c.starts_at||new Date(body.startsAt)>=c.expires_at) throw new ApiError(422,"COUPON_INVALID_DATE","Coupon is not valid at this date.");
    if(body.subtotalMinor<Number(c.minimum_spend_minor)) throw new ApiError(422,"COUPON_MINIMUM_SPEND","Minimum spend was not reached.");
    const used=await pool.query<any>("SELECT count(*)::int n FROM coupon_redemptions WHERE coupon_id=$1 AND customer_id=$2 AND status='REDEEMED'",[body.couponId,auth.sub]);
    if(used.rows[0].n>=c.per_customer_limit) throw new ApiError(409,"COUPON_ALREADY_USED","Coupon customer limit was reached.");
    let discount=c.discount_percentage?Math.floor(body.subtotalMinor*Number(c.discount_percentage)/100):Number(c.discount_minor??0);
    if(c.maximum_discount_minor) discount=Math.min(discount,Number(c.maximum_discount_minor));
    return {data:{valid:true,discountMinor:Math.min(discount,body.subtotalMinor),totalMinor:Math.max(0,body.subtotalMinor-discount)}};
  });

  app.get("/business/coupons",async(request)=>{
    const query=z.object({businessId:uuid,status:z.string().optional()}).parse(request.query);
    await requireBusinessAccess(pool,request,query.businessId);
    const result=await pool.query("SELECT * FROM coupons WHERE business_id=$1 AND ($2::coupon_status IS NULL OR status=$2) AND deleted_at IS NULL ORDER BY created_at DESC",[query.businessId,query.status??null]);
    return {data:result.rows};
  });
  app.get("/business/coupons/by-code/:code", async (request) => {
    const { code } = z.object({ code: z.string().min(1).max(80) }).parse(request.params);
    const query = z.object({ businessId: uuid, customerId: uuid.optional() }).parse(request.query);
    await requireBusinessAccess(pool, request, query.businessId);
    const parsed = parseCouponScanPayload(code);
    const coupon = await findBusinessCoupon(query.businessId, parsed);
    const claim = query.customerId || parsed.customerId
      ? (await pool.query<any>(
          "SELECT * FROM customer_coupons WHERE coupon_id=$1 AND customer_id=$2",
          [coupon.id, query.customerId ?? parsed.customerId]
        )).rows[0] ?? null
      : null;
    const used = await pool.query<{ total: number; customer: number }>(
      `SELECT count(*)::int total,
              count(*) FILTER(WHERE customer_id=$2)::int customer
         FROM coupon_redemptions WHERE coupon_id=$1 AND status='REDEEMED'`,
      [coupon.id, query.customerId ?? parsed.customerId ?? null]
    );
    const counts = used.rows[0] ?? { total: 0, customer: 0 };
    return {
      data: {
        ...coupon,
        claim,
        redemptionCounts: counts,
        canRedeem: canRedeemCoupon(coupon, claim, counts, query.customerId ?? parsed.customerId),
      },
    };
  });
  app.post("/business/coupons/redeem", async (request) => {
    const auth = requireUser(request);
    const body = z.object({
      businessId: uuid,
      code: z.string().min(1).max(80).optional(),
      couponId: uuid.optional(),
      customerId: uuid.optional(),
    }).refine((x) => Boolean(x.code || x.couponId), {
      message: "code or couponId is required",
    }).parse(request.body);
    await requireBusinessAccess(pool, request, body.businessId);
    const parsed = body.code ? parseCouponScanPayload(body.code) : {
      couponId: body.couponId,
      couponCode: undefined as string | undefined,
      customerId: body.customerId,
    };
    const customerId = body.customerId ?? parsed.customerId;
    if (!customerId) {
      throw new ApiError(422, "COUPON_CUSTOMER_REQUIRED", "Scan the customer's coupon wallet QR to redeem.");
    }
    return inTransaction(async (client) => {
      const coupon = await findBusinessCoupon(body.businessId, parsed, client);
      await client.query("SELECT id FROM coupons WHERE id=$1 FOR UPDATE", [coupon.id]);
      const claim = (await client.query<any>(
        "SELECT * FROM customer_coupons WHERE coupon_id=$1 AND customer_id=$2 FOR UPDATE",
        [coupon.id, customerId]
      )).rows[0] ?? null;
      const used = (await client.query<{ total: number; customer: number }>(
        `SELECT count(*)::int total,
                count(*) FILTER(WHERE customer_id=$2)::int customer
           FROM coupon_redemptions WHERE coupon_id=$1 AND status='REDEEMED'`,
        [coupon.id, customerId]
      )).rows[0]!;
      if (!canRedeemCoupon(coupon, claim, used, customerId)) {
        if (!coupon.active || coupon.status !== "ACTIVE") {
          throw new ApiError(422, "COUPON_INACTIVE", "Coupon is inactive.");
        }
        if (new Date() >= new Date(coupon.expires_at)) {
          throw new ApiError(422, "COUPON_EXPIRED", "Coupon is expired.");
        }
        if (coupon.requires_claim && !claim) {
          throw new ApiError(422, "COUPON_CLAIM_REQUIRED", "Customer must claim this coupon first.");
        }
        if (coupon.total_redemption_limit && used.total >= coupon.total_redemption_limit) {
          throw new ApiError(409, "COUPON_EXHAUSTED", "Coupon redemption limit was reached.");
        }
        if (used.customer >= coupon.per_customer_limit) {
          throw new ApiError(409, "COUPON_ALREADY_USED", "Per-customer redemption limit was reached.");
        }
        throw new ApiError(422, "COUPON_NOT_REDEEMABLE", "Coupon cannot be redeemed.");
      }
      // Non-claim coupons can still be door-redeemed for a known customer without a prior claim row.
      if (!claim && !coupon.requires_claim) {
        await client.query(
          "INSERT INTO customer_coupons(coupon_id,customer_id,status) VALUES($1,$2,'CLAIMED') ON CONFLICT DO NOTHING",
          [coupon.id, customerId]
        );
      }
      const discountMinor = Number(coupon.discount_minor ?? 0);
      const redemption = (await client.query(
        `INSERT INTO coupon_redemptions(coupon_id,customer_id,booking_id,business_id,discount_minor,status)
         VALUES($1,$2,NULL,$3,$4,'REDEEMED') RETURNING *`,
        [coupon.id, customerId, body.businessId, discountMinor]
      )).rows[0];
      await client.query(
        "UPDATE customer_coupons SET status='REDEEMED' WHERE coupon_id=$1 AND customer_id=$2",
        [coupon.id, customerId]
      );
      await createNotificationEvent(client, {
        type: "COUPON_REDEEMED",
        aggregateType: "COUPON",
        aggregateId: coupon.id,
        recipientId: customerId,
        actorId: auth.sub,
        businessId: body.businessId,
        deduplicationKey: `coupon-redeemed:${redemption.id}`,
        deepLink: `/coupons/${coupon.id}`,
      });
      return { data: redemption };
    });
  });
  app.post("/business/coupons",async(request,reply)=>{
    const body=couponBody.parse(request.body);
    await requireBusinessPermission(pool,request,body.businessId,"coupons.manage");
    const result=await pool.query(
      `INSERT INTO coupons(business_id,title,description,terms,type,code,discount_percentage,discount_minor,currency,
       minimum_spend_minor,maximum_discount_minor,total_redemption_limit,per_customer_limit,starts_at,expires_at,
       requires_claim,auto_apply,first_booking_only,new_customer_only,combinable)
       VALUES($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$13,$14,$15,$16,$17,$18,$19,$20) RETURNING *`,
      [body.businessId,body.title,body.description,body.terms,body.type,body.code??null,body.discountPercentage??null,
       body.discountMinor??null,body.currency??null,body.minimumSpendMinor,body.maximumDiscountMinor??null,
       body.totalRedemptionLimit??null,body.perCustomerLimit,body.startsAt,body.expiresAt,body.requiresClaim,
       body.autoApply,body.firstBookingOnly,body.newCustomerOnly,body.combinable]);
    return reply.code(201).send({data:result.rows[0]});
  });
  app.patch("/business/coupons/:couponId", async (request) => {
    const { couponId } = z.object({ couponId: uuid }).parse(request.params);
    const body = couponBody.partial().extend({
      businessId: uuid,
      status: z.enum(["DRAFT","SCHEDULED","ACTIVE","PAUSED","EXPIRED","DISABLED"]).optional(),
    }).parse(request.body);
    await requireBusinessPermission(pool, request, body.businessId, "coupons.manage");
    const row = (await pool.query(
      `UPDATE coupons SET
         title=COALESCE($3,title),
         description=COALESCE($4,description),
         terms=COALESCE($5,terms),
         type=COALESCE($6,type),
         code=COALESCE($7,code),
         discount_percentage=COALESCE($8,discount_percentage),
         discount_minor=COALESCE($9,discount_minor),
         currency=COALESCE($10,currency),
         minimum_spend_minor=COALESCE($11,minimum_spend_minor),
         maximum_discount_minor=COALESCE($12,maximum_discount_minor),
         total_redemption_limit=COALESCE($13,total_redemption_limit),
         per_customer_limit=COALESCE($14,per_customer_limit),
         starts_at=COALESCE($15,starts_at),
         expires_at=COALESCE($16,expires_at),
         requires_claim=COALESCE($17,requires_claim),
         auto_apply=COALESCE($18,auto_apply),
         first_booking_only=COALESCE($19,first_booking_only),
         new_customer_only=COALESCE($20,new_customer_only),
         combinable=COALESCE($21,combinable),
         status=COALESCE($22,status),
         updated_at=now()
       WHERE id=$1 AND business_id=$2 AND deleted_at IS NULL
       RETURNING *`,
      [
        couponId, body.businessId,
        body.title ?? null, body.description ?? null, body.terms ?? null, body.type ?? null,
        body.code ?? null, body.discountPercentage ?? null, body.discountMinor ?? null,
        body.currency ?? null, body.minimumSpendMinor ?? null, body.maximumDiscountMinor ?? null,
        body.totalRedemptionLimit ?? null, body.perCustomerLimit ?? null,
        body.startsAt ?? null, body.expiresAt ?? null,
        body.requiresClaim ?? null, body.autoApply ?? null, body.firstBookingOnly ?? null,
        body.newCustomerOnly ?? null, body.combinable ?? null, body.status ?? null,
      ],
    )).rows[0];
    if (!row) throw new ApiError(404, "COUPON_NOT_FOUND", "Coupon was not found.");
    return { data: row };
  });
  app.post("/business/coupons/:couponId/archive", async (request) => {
    const { couponId } = z.object({ couponId: uuid }).parse(request.params);
    const body = z.object({ businessId: uuid }).parse(request.body ?? {});
    await requireBusinessPermission(pool, request, body.businessId, "coupons.manage");
    const result = await pool.query(
      `UPDATE coupons
          SET status='DISABLED', active=false, deleted_at=now(), updated_at=now()
        WHERE id=$1 AND business_id=$2 AND deleted_at IS NULL
        RETURNING *`,
      [couponId, body.businessId],
    );
    if (!result.rowCount) throw new ApiError(404, "COUPON_NOT_FOUND", "Coupon was not found.");
    return { data: result.rows[0] };
  });
  app.post("/business/coupons/:couponId/activate",async(request)=>couponStatus(request,"ACTIVE",true));
  app.post("/business/coupons/:couponId/pause",async(request)=>couponStatus(request,"PAUSED",false));
}
async function couponStatus(request:any,status:string,active:boolean){
  const {couponId}=z.object({couponId:uuid}).parse(request.params);
  const c=(await pool.query<any>("SELECT business_id FROM coupons WHERE id=$1 AND deleted_at IS NULL",[couponId])).rows[0];
  if(!c) throw new ApiError(404,"COUPON_NOT_FOUND","Coupon was not found.");
  await requireBusinessPermission(pool,request,c.business_id,"coupons.manage");
  const result=await pool.query("UPDATE coupons SET status=$2,active=$3,updated_at=now() WHERE id=$1 RETURNING *",[couponId,status,active]);
  return {data:result.rows[0]};
}

function parseCouponScanPayload(raw: string) {
  const trimmed = raw.trim();
  const claim = trimmed.match(/^ateno:coupon-claim:([^:]+):([^:]+)$/i);
  if (claim) {
    return { couponId: claim[1], couponCode: undefined as string | undefined, customerId: claim[2] };
  }
  const coded = trimmed.match(/^ateno:coupon:(.+)$/i);
  if (coded) {
    return { couponId: undefined as string | undefined, couponCode: coded[1], customerId: undefined as string | undefined };
  }
  if (z.string().uuid().safeParse(trimmed).success) {
    return { couponId: trimmed, couponCode: undefined as string | undefined, customerId: undefined as string | undefined };
  }
  return { couponId: undefined as string | undefined, couponCode: trimmed, customerId: undefined as string | undefined };
}

async function findBusinessCoupon(
  businessId: string,
  parsed: { couponId?: string; couponCode?: string },
  db: typeof pool | Parameters<Parameters<typeof inTransaction>[0]>[0] = pool
) {
  let coupon;
  if (parsed.couponId) {
    coupon = (await db.query<any>(
      "SELECT * FROM coupons WHERE id=$1 AND business_id=$2 AND deleted_at IS NULL",
      [parsed.couponId, businessId]
    )).rows[0];
  } else if (parsed.couponCode) {
    coupon = (await db.query<any>(
      "SELECT * FROM coupons WHERE business_id=$1 AND lower(code)=lower($2) AND deleted_at IS NULL",
      [businessId, parsed.couponCode]
    )).rows[0];
  }
  if (!coupon) throw new ApiError(404, "COUPON_NOT_FOUND", "Coupon was not found.");
  return coupon;
}

function canRedeemCoupon(
  coupon: any,
  claim: any | null,
  used: { total: number; customer: number },
  customerId?: string
) {
  if (!coupon.active || coupon.status !== "ACTIVE") return false;
  if (new Date() < new Date(coupon.starts_at) || new Date() >= new Date(coupon.expires_at)) return false;
  if (coupon.requires_claim && !claim) return false;
  if (coupon.total_redemption_limit && used.total >= coupon.total_redemption_limit) return false;
  if (customerId && used.customer >= coupon.per_customer_limit) return false;
  if (!customerId && coupon.requires_claim) return false;
  return true;
}
