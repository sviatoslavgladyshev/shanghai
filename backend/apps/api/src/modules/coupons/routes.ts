import type { FastifyInstance } from "fastify";
import { z } from "zod";
import { pool, inTransaction } from "../../database/pool.js";
import { ApiError } from "../../lib/errors.js";
import { requireUser } from "../../plugins/auth.js";
import { createNotificationEvent, requireBusinessAccess } from "../commerce/support.js";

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
  app.get("/coupons",async(request)=>{
    const query=z.object({businessId:uuid.optional(),limit:z.coerce.number().int().max(100).default(30)}).parse(request.query);
    const result=await pool.query(
      `SELECT c.*,exists(SELECT 1 FROM customer_coupons cc WHERE cc.coupon_id=c.id AND cc.customer_id=$1) claimed
       FROM coupons c WHERE c.active AND c.status='ACTIVE' AND now() BETWEEN c.starts_at AND c.expires_at
       AND ($2::uuid IS NULL OR c.business_id=$2) AND c.deleted_at IS NULL ORDER BY c.expires_at LIMIT $3`,
      [request.auth?.sub??null,query.businessId??null,query.limit]);
    return {data:result.rows};
  });
  app.get("/coupons/me",async(request)=>{
    const auth=requireUser(request);
    const result=await pool.query(`SELECT c.*,cc.claimed_at,cc.status claim_status FROM customer_coupons cc JOIN coupons c ON c.id=cc.coupon_id WHERE cc.customer_id=$1 ORDER BY cc.claimed_at DESC`,[auth.sub]);
    return {data:result.rows};
  });
  app.get("/coupons/:couponId",async(request)=>{
    const {couponId}=z.object({couponId:uuid}).parse(request.params);
    const result=await pool.query("SELECT * FROM coupons WHERE id=$1 AND deleted_at IS NULL",[couponId]);
    if(!result.rows[0]) throw new ApiError(404,"COUPON_NOT_FOUND","Coupon was not found.");
    return {data:result.rows[0]};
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
  app.post("/business/coupons",async(request,reply)=>{
    const body=couponBody.parse(request.body);await requireBusinessAccess(pool,request,body.businessId);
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
  app.post("/business/coupons/:couponId/activate",async(request)=>couponStatus(request,"ACTIVE",true));
  app.post("/business/coupons/:couponId/pause",async(request)=>couponStatus(request,"PAUSED",false));
}
async function couponStatus(request:any,status:string,active:boolean){
  const {couponId}=z.object({couponId:uuid}).parse(request.params);
  const c=(await pool.query<any>("SELECT business_id FROM coupons WHERE id=$1",[couponId])).rows[0];
  if(!c) throw new ApiError(404,"COUPON_NOT_FOUND","Coupon was not found.");
  await requireBusinessAccess(pool,request,c.business_id);
  const result=await pool.query("UPDATE coupons SET status=$2,active=$3,updated_at=now() WHERE id=$1 RETURNING *",[couponId,status,active]);
  return {data:result.rows[0]};
}
