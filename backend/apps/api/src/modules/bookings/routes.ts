import type { FastifyInstance } from "fastify";
import { z } from "zod";
import { pool, inTransaction } from "../../database/pool.js";
import { ApiError } from "../../lib/errors.js";
import { requireUser } from "../../plugins/auth.js";
import { createNotificationEvent, requireBusinessAccess } from "../commerce/support.js";
import { assertBookingTransition, calculateCouponDiscount } from "../../lib/commerce-rules.js";

const uuid = z.string().uuid();
const bookingInput = z.object({
  businessId: uuid, locationId: uuid, serviceId: uuid.optional(), staffId: uuid.optional(),
  startsAt: z.string().datetime(), partySize: z.number().int().min(1).max(100).default(1),
  customerName: z.string().min(1).max(100), customerPhone: z.string().max(40).optional(),
  customerEmail: z.string().email().optional(), languagePreference: z.enum(["ru","en","zh-Hans"]).default("ru"),
  specialRequests: z.string().max(2000).optional(), couponId: uuid.optional()
});

function confirmationCode() {
  return `AT-${crypto.randomUUID().replaceAll("-", "").slice(0, 8).toUpperCase()}`;
}

export async function bookingRoutes(app: FastifyInstance) {
  app.get("/businesses/:businessId/locations", async (request) => {
    const { businessId } = z.object({ businessId: uuid }).parse(request.params);
    const result = await pool.query(
      `SELECT id,name,timezone,address,capacity,slot_interval_minutes AS "slotIntervalMinutes"
       FROM business_locations WHERE business_id=$1 AND active AND deleted_at IS NULL ORDER BY created_at`,
      [businessId]
    );
    return { data: result.rows };
  });
  app.get("/businesses/:businessId/services", async (request) => {
    const { businessId } = z.object({ businessId: uuid }).parse(request.params);
    const result = await pool.query(
      `SELECT s.id,s.name,s.description,s.duration_minutes AS "durationMinutes",
              s.buffer_before_minutes AS "bufferBeforeMinutes",s.buffer_after_minutes AS "bufferAfterMinutes",
              s.price_minor AS "priceMinor",s.currency,s.maximum_participants AS "maximumParticipants",
              s.requires_staff AS "requiresStaff"
         FROM services s WHERE s.business_id=$1 AND s.active AND s.deleted_at IS NULL ORDER BY s.created_at`,
      [businessId]
    );
    return { data: result.rows };
  });
  app.get("/businesses/:businessId/staff",async(request)=>{
    const {businessId}=z.object({businessId:uuid}).parse(request.params);
    const q=z.object({locationId:uuid.optional(),serviceId:uuid.optional()}).parse(request.query);
    const result=await pool.query(
      `SELECT sm.id,sm.display_name AS "displayName",sm.location_id AS "locationId"
       FROM staff_members sm
       LEFT JOIN service_staff ss ON ss.staff_id=sm.id
       WHERE sm.business_id=$1 AND sm.active AND sm.deleted_at IS NULL
         AND ($2::uuid IS NULL OR sm.location_id IS NULL OR sm.location_id=$2)
         AND ($3::uuid IS NULL OR ss.service_id=$3)
       ORDER BY sm.display_name`,
      [businessId,q.locationId??null,q.serviceId??null]
    );
    return{data:result.rows};
  });

  app.get("/businesses/:businessId/availability", async (request) => {
    const params = z.object({ businessId: uuid }).parse(request.params);
    const query = z.object({
      locationId: uuid, serviceId: uuid, date: z.string().date(), staffId: uuid.optional(),
      partySize: z.coerce.number().int().min(1).default(1)
    }).parse(request.query);
    const service = (await pool.query<{
      duration_minutes:number; buffer_before_minutes:number; buffer_after_minutes:number;
      maximum_participants:number; advance_booking_minutes:number; timezone:string;
      slot_interval_minutes:number; capacity:number|null;
    }>(
      `SELECT s.duration_minutes,s.buffer_before_minutes,s.buffer_after_minutes,s.maximum_participants,
              greatest(s.advance_booking_minutes,l.advance_booking_minutes) advance_booking_minutes,
              l.timezone,l.slot_interval_minutes,l.capacity
         FROM services s JOIN service_locations sl ON sl.service_id=s.id
         JOIN business_locations l ON l.id=sl.location_id
        WHERE s.id=$1 AND s.business_id=$2 AND l.id=$3 AND s.active AND l.active`,
      [query.serviceId, params.businessId, query.locationId]
    )).rows[0];
    if (!service) throw new ApiError(404, "SERVICE_UNAVAILABLE", "Service is unavailable at this location.");
    if (query.partySize > service.maximum_participants) {
      throw new ApiError(422, "PARTY_SIZE_UNAVAILABLE", "Party size exceeds service capacity.");
    }
    const hours = (await pool.query<{ opens_at:string; closes_at:string }>(
      `SELECT coalesce(sh.opens_at,bs.opens_at)::text opens_at,
              coalesce(sh.closes_at,bs.closes_at)::text closes_at
         FROM business_locations l
         LEFT JOIN special_business_hours sh ON sh.location_id=l.id AND sh.local_date=$2
         LEFT JOIN business_schedules bs ON bs.location_id=l.id
              AND bs.weekday=extract(dow FROM $2::date) AND (sh.id IS NULL OR NOT sh.closed)
        WHERE l.id=$1 AND coalesce(sh.closed,false)=false LIMIT 1`,
      [query.locationId, query.date]
    )).rows[0];
    if (!hours?.opens_at || !hours.closes_at) return { data: { slots: [] } };
    const slots = await pool.query(
      `WITH candidates AS (
         SELECT slot AS starts_at,
                slot + make_interval(mins => $4::int) AS ends_at
           FROM generate_series(
             ($1::date + $2::time) AT TIME ZONE $6,
             (($1::date + $3::time) AT TIME ZONE $6) - make_interval(mins => $4::int),
             make_interval(mins => $5::int)
           ) slot
       )
       SELECT starts_at AS "startsAt",ends_at AS "endsAt"
         FROM candidates c
        WHERE starts_at >= now() + make_interval(mins => $7::int)
          AND NOT EXISTS (
            SELECT 1 FROM bookings b
             WHERE b.location_id=$8
               AND ($9::uuid IS NULL OR b.staff_id=$9)
               AND b.status IN ('PENDING','CONFIRMED','CHECKED_IN')
               AND tstzrange(b.starts_at,b.ends_at,'[)') && tstzrange(
                 c.starts_at - make_interval(mins => $10::int),
                 c.ends_at + make_interval(mins => $11::int),'[)')
          )
        ORDER BY starts_at`,
      [query.date, hours.opens_at, hours.closes_at, service.duration_minutes,
        service.slot_interval_minutes, service.timezone, service.advance_booking_minutes,
        query.locationId, query.staffId ?? null, service.buffer_before_minutes, service.buffer_after_minutes]
    );
    return { data: { timezone: service.timezone, slots: slots.rows } };
  });

  app.post("/bookings/price-preview", async (request) => {
    const auth = requireUser(request);
    const body = bookingInput.pick({
      businessId:true,locationId:true,serviceId:true,startsAt:true,partySize:true,couponId:true
    }).parse(request.body);
    const price = await calculatePrice(pool, auth.sub, body);
    return { data: price };
  });

  app.post("/bookings", async (request, reply) => {
    const auth = requireUser(request);
    const idempotencyKey = z.string().min(8).max(200).parse(request.headers["idempotency-key"]);
    const body = bookingInput.parse(request.body);
    const booking = await inTransaction(async (client) => {
      const existing = await client.query("SELECT * FROM bookings WHERE customer_id=$1 AND idempotency_key=$2", [auth.sub,idempotencyKey]);
      if (existing.rows[0]) return existing.rows[0];
      const location = (await client.query<{ timezone:string;capacity:number|null }>(
        "SELECT timezone,capacity FROM business_locations WHERE id=$1 AND business_id=$2 AND active FOR UPDATE",
        [body.locationId,body.businessId]
      )).rows[0];
      if (!location) throw new ApiError(404,"LOCATION_UNAVAILABLE","Location is unavailable.");
      const startsAt = new Date(body.startsAt);
      if (startsAt <= new Date()) throw new ApiError(422,"BOOKING_IN_PAST","Bookings cannot be created in the past.");
      const service = body.serviceId ? (await client.query<{
        duration_minutes:number;buffer_before_minutes:number;buffer_after_minutes:number;
      }>("SELECT duration_minutes,buffer_before_minutes,buffer_after_minutes FROM services WHERE id=$1 AND business_id=$2 AND active FOR SHARE",
        [body.serviceId,body.businessId])).rows[0] : null;
      if (body.serviceId && !service) throw new ApiError(404,"SERVICE_UNAVAILABLE","Service is unavailable.");
      const endsAt = new Date(startsAt.getTime() + (service?.duration_minutes ?? 60) * 60000);
      const capacity = await client.query<{ used:string }>(
        `SELECT coalesce(sum(party_size),0)::text used FROM bookings
          WHERE location_id=$1 AND status IN ('PENDING','CONFIRMED','CHECKED_IN')
            AND tstzrange(starts_at,ends_at,'[)') && tstzrange($2,$3,'[)')`,
        [body.locationId,startsAt,endsAt]
      );
      if (location.capacity && Number(capacity.rows[0]!.used) + body.partySize > location.capacity) {
        throw new ApiError(409,"CAPACITY_EXCEEDED","This time no longer has enough capacity.");
      }
      const price = await calculatePrice(client, auth.sub, body, true);
      let result;
      try {
        result = await client.query(
          `INSERT INTO bookings(
             customer_id,business_id,location_id,service_id,staff_id,starts_at,ends_at,timezone,
             party_size,customer_name,customer_phone,customer_email,language_preference,special_requests,
             confirmation_code,subtotal_minor,discount_minor,total_minor,currency,coupon_id,idempotency_key
           ) VALUES($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$13,$14,$15,$16,$17,$18,$19,$20,$21)
           RETURNING *`,
          [auth.sub,body.businessId,body.locationId,body.serviceId ?? null,body.staffId ?? null,
            startsAt,endsAt,location.timezone,body.partySize,body.customerName,body.customerPhone ?? null,
            body.customerEmail ?? null,body.languagePreference,body.specialRequests ?? null,confirmationCode(),
            price.subtotalMinor,price.discountMinor,price.totalMinor,price.currency,body.couponId ?? null,idempotencyKey]
        );
      } catch (error: unknown) {
        if ((error as { constraint?:string }).constraint === "no_staff_double_booking") {
          throw new ApiError(409,"STAFF_ALREADY_BOOKED","The selected staff member is no longer available.");
        }
        throw error;
      }
      const row = result.rows[0];
      await client.query(
        "INSERT INTO booking_status_history(booking_id,next_status,actor_id,actor_role,reason) VALUES($1,'PENDING',$2,$3,'Created')",
        [row.id,auth.sub,auth.role]
      );
      if (body.couponId && price.discountMinor > 0) {
        await client.query(
          `INSERT INTO coupon_redemptions(coupon_id,customer_id,booking_id,business_id,discount_minor)
           VALUES($1,$2,$3,$4,$5)`,
          [body.couponId,auth.sub,row.id,body.businessId,price.discountMinor]
        );
      }
      await createNotificationEvent(client,{
        type:"BOOKING_CREATED",aggregateType:"BOOKING",aggregateId:row.id,recipientId:auth.sub,
        actorId:auth.sub,businessId:body.businessId,locationId:body.locationId,
        deduplicationKey:`booking-created:${row.id}`,deepLink:`/bookings/${row.id}`
      });
      return row;
    });
    return reply.code(201).send({ data: booking });
  });

  app.get("/bookings/me", async (request) => {
    const auth=requireUser(request);
    const result=await pool.query("SELECT * FROM bookings WHERE customer_id=$1 AND deleted_at IS NULL ORDER BY starts_at DESC",[auth.sub]);
    return {data:result.rows};
  });
  app.get("/bookings/:bookingId", async (request) => {
    const auth=requireUser(request); const {bookingId}=z.object({bookingId:uuid}).parse(request.params);
    const result=await pool.query(
      `SELECT b.*,
              biz.public_name AS business_name,
              loc.name AS location_name,
              loc.address AS location_address,
              coalesce(json_agg(h ORDER BY h.created_at) FILTER(WHERE h.id IS NOT NULL),'[]') history
       FROM bookings b
       JOIN businesses biz ON biz.id=b.business_id
       LEFT JOIN business_locations loc ON loc.id=b.location_id
       LEFT JOIN booking_status_history h ON h.booking_id=b.id
       WHERE b.id=$1 AND b.customer_id=$2
       GROUP BY b.id, biz.public_name, loc.name, loc.address`,[bookingId,auth.sub]);
    if(!result.rows[0]) throw new ApiError(404,"BOOKING_NOT_FOUND","Booking was not found.");
    return {data:result.rows[0]};
  });
  app.post("/bookings/:bookingId/cancel", async (request) => customerTransition(request,"CANCELLED_BY_CUSTOMER"));
  app.post("/bookings/:bookingId/reschedule", async (request) => {
    const auth=requireUser(request);const {bookingId}=z.object({bookingId:uuid}).parse(request.params);
    const body=z.object({startsAt:z.string().datetime(),staffId:uuid.nullable().optional()}).parse(request.body);
    return rescheduleBooking(request,bookingId,body.startsAt,body.staffId,auth.sub,false);
  });
  app.post("/bookings/:bookingId/join-waitlist",async(request,reply)=>{
    const auth=requireUser(request);const {bookingId}=z.object({bookingId:uuid}).parse(request.params);
    const body=z.object({preferredDate:z.string().date(),partySize:z.number().int().min(1).max(100)}).parse(request.body);
    const booking=(await pool.query<any>("SELECT business_id,location_id,service_id FROM bookings WHERE id=$1 AND customer_id=$2",[bookingId,auth.sub])).rows[0];
    if(!booking)throw new ApiError(404,"BOOKING_NOT_FOUND","Booking was not found.");
    const result=await pool.query(
      `INSERT INTO waitlist_entries(customer_id,business_id,location_id,service_id,preferred_date,party_size)
       VALUES($1,$2,$3,$4,$5,$6)
       ON CONFLICT(customer_id,location_id,service_id,preferred_date)
       DO UPDATE SET party_size=excluded.party_size,status='WAITING'
       RETURNING *`,
      [auth.sub,booking.business_id,booking.location_id,booking.service_id,body.preferredDate,body.partySize]
    );
    await createNotificationEvent(pool,{type:"WAITLIST_JOINED",aggregateType:"BOOKING",aggregateId:bookingId,recipientId:auth.sub,actorId:auth.sub,businessId:booking.business_id,deduplicationKey:`waitlist:${result.rows[0].id}`,deepLink:`/bookings/${bookingId}`});
    return reply.code(201).send({data:result.rows[0]});
  });
  app.delete("/bookings/:bookingId/waitlist",async(request)=>{
    const auth=requireUser(request);const {bookingId}=z.object({bookingId:uuid}).parse(request.params);
    const booking=(await pool.query<any>("SELECT location_id,service_id FROM bookings WHERE id=$1 AND customer_id=$2",[bookingId,auth.sub])).rows[0];
    if(!booking)throw new ApiError(404,"BOOKING_NOT_FOUND","Booking was not found.");
    await pool.query("UPDATE waitlist_entries SET status='CANCELLED' WHERE customer_id=$1 AND location_id=$2 AND service_id IS NOT DISTINCT FROM $3 AND status='WAITING'",[auth.sub,booking.location_id,booking.service_id]);
    return{data:{status:"CANCELLED"}};
  });

  app.get("/business/bookings", async (request) => {
    const auth=requireUser(request);
    const query=z.object({businessId:uuid,locationId:uuid.optional(),status:z.string().optional(),from:z.string().datetime().optional(),to:z.string().datetime().optional(),limit:z.coerce.number().int().max(100).default(50)}).parse(request.query);
    await requireBusinessAccess(pool,request,query.businessId,query.locationId);
    const result=await pool.query(
      `SELECT * FROM bookings WHERE business_id=$1 AND ($2::uuid IS NULL OR location_id=$2)
       AND ($3::booking_status IS NULL OR status=$3) AND ($4::timestamptz IS NULL OR starts_at >= $4)
       AND ($5::timestamptz IS NULL OR starts_at < $5) ORDER BY starts_at LIMIT $6`,
      [query.businessId,query.locationId??null,query.status??null,query.from??null,query.to??null,query.limit]);
    return {data:result.rows,meta:{limit:query.limit}};
  });
  app.get("/business/bookings/by-code/:code", async (request) => {
    const { code } = z.object({ code: z.string().min(3).max(40) }).parse(request.params);
    const query = z.object({ businessId: uuid }).parse(request.query);
    await requireBusinessAccess(pool, request, query.businessId);
    const normalized = normalizeConfirmationCode(code);
    const result = await pool.query<any>(
      `SELECT b.*,coalesce(json_agg(h ORDER BY h.created_at) FILTER(WHERE h.id IS NOT NULL),'[]') history
         FROM bookings b LEFT JOIN booking_status_history h ON h.booking_id=b.id
        WHERE b.business_id=$1 AND upper(b.confirmation_code)=$2 AND b.deleted_at IS NULL
        GROUP BY b.id`,
      [query.businessId, normalized]
    );
    if (!result.rows[0]) throw new ApiError(404, "BOOKING_NOT_FOUND", "Booking was not found.");
    return { data: result.rows[0] };
  });
  app.post("/business/bookings/check-in", async (request) => {
    const auth = requireUser(request);
    const body = z.object({
      businessId: uuid,
      confirmationCode: z.string().min(3).max(40),
      reason: z.string().max(1000).optional(),
    }).parse(request.body);
    await requireBusinessAccess(pool, request, body.businessId);
    const normalized = normalizeConfirmationCode(body.confirmationCode);
    return inTransaction(async (client) => {
      const current = (await client.query<{
        id: string; business_id: string; location_id: string; customer_id: string; status: string;
      }>(
        `SELECT id,business_id,location_id,customer_id,status FROM bookings
          WHERE business_id=$1 AND upper(confirmation_code)=$2 AND deleted_at IS NULL FOR UPDATE`,
        [body.businessId, normalized]
      )).rows[0];
      if (!current) throw new ApiError(404, "BOOKING_NOT_FOUND", "Booking was not found.");
      await requireBusinessAccess(client, request, current.business_id, current.location_id);
      if (current.status === "CHECKED_IN") {
        return { data: { id: current.id, status: "CHECKED_IN", alreadyCheckedIn: true } };
      }
      try { assertBookingTransition(current.status, "CHECKED_IN", "BUSINESS"); }
      catch { throw new ApiError(409, "INVALID_BOOKING_TRANSITION", "This booking cannot be checked in."); }
      await client.query(
        "UPDATE bookings SET status='CHECKED_IN',updated_at=now() WHERE id=$1",
        [current.id]
      );
      await client.query(
        "INSERT INTO booking_status_history(booking_id,previous_status,next_status,actor_id,actor_role,reason) VALUES($1,$2,'CHECKED_IN',$3,$4,$5)",
        [current.id, current.status, auth.sub, auth.role, body.reason ?? "Checked in via scan"]
      );
      await createNotificationEvent(client, {
        type: "BOOKING_CHECKED_IN",
        aggregateType: "BOOKING",
        aggregateId: current.id,
        recipientId: current.customer_id,
        actorId: auth.sub,
        businessId: current.business_id,
        locationId: current.location_id,
        deduplicationKey: `booking-status:${current.id}:CHECKED_IN`,
        deepLink: `/bookings/${current.id}`,
      });
      return { data: { id: current.id, status: "CHECKED_IN", alreadyCheckedIn: false } };
    });
  });
  app.get("/business/bookings/:bookingId",async(request)=>{
    const {bookingId}=z.object({bookingId:uuid}).parse(request.params);
    const result=await pool.query<any>(
      `SELECT b.*,coalesce(json_agg(h ORDER BY h.created_at) FILTER(WHERE h.id IS NOT NULL),'[]') history
       FROM bookings b LEFT JOIN booking_status_history h ON h.booking_id=b.id
       WHERE b.id=$1 GROUP BY b.id`,[bookingId]);
    const booking=result.rows[0];if(!booking)throw new ApiError(404,"BOOKING_NOT_FOUND","Booking was not found.");
    await requireBusinessAccess(pool,request,booking.business_id,booking.location_id);
    return{data:booking};
  });
  app.patch("/business/bookings/:bookingId/status", async (request) => {
    const auth=requireUser(request); const {bookingId}=z.object({bookingId:uuid}).parse(request.params);
    const body=z.object({status:z.enum(["CONFIRMED","CHECKED_IN","COMPLETED","CANCELLED_BY_BUSINESS","REJECTED","NO_SHOW"]),reason:z.string().max(1000).optional()}).parse(request.body);
    return inTransaction(async client=>{
      const current=(await client.query<{business_id:string;location_id:string;customer_id:string;status:string}>("SELECT business_id,location_id,customer_id,status FROM bookings WHERE id=$1 FOR UPDATE",[bookingId])).rows[0];
      if(!current) throw new ApiError(404,"BOOKING_NOT_FOUND","Booking was not found.");
      await requireBusinessAccess(client,request,current.business_id,current.location_id);
      try{assertBookingTransition(current.status,body.status,"BUSINESS");}
      catch{throw new ApiError(409,"INVALID_BOOKING_TRANSITION","This booking status transition is not allowed.");}
      await client.query("UPDATE bookings SET status=$2,updated_at=now(),cancellation_reason=CASE WHEN $2='CANCELLED_BY_BUSINESS' THEN $3 ELSE cancellation_reason END WHERE id=$1",[bookingId,body.status,body.reason??null]);
      await client.query("INSERT INTO booking_status_history(booking_id,previous_status,next_status,actor_id,actor_role,reason) VALUES($1,$2,$3,$4,$5,$6)",[bookingId,current.status,body.status,auth.sub,auth.role,body.reason??null]);
      await createNotificationEvent(client,{type:`BOOKING_${body.status}`,aggregateType:"BOOKING",aggregateId:bookingId,recipientId:current.customer_id,actorId:auth.sub,businessId:current.business_id,deduplicationKey:`booking-status:${bookingId}:${body.status}`,deepLink:`/bookings/${bookingId}`});
      return {data:{id:bookingId,status:body.status}};
    });
  });
  app.post("/business/bookings/:bookingId/reschedule",async(request)=>{
    const auth=requireUser(request);const {bookingId}=z.object({bookingId:uuid}).parse(request.params);
    const body=z.object({startsAt:z.string().datetime(),staffId:uuid.nullable().optional()}).parse(request.body);
    return rescheduleBooking(request,bookingId,body.startsAt,body.staffId,auth.sub,true);
  });
}

function normalizeConfirmationCode(raw: string) {
  const trimmed = raw.trim();
  const prefixed = trimmed.match(/^ateno:booking:(.+)$/i);
  return (prefixed?.[1] ?? trimmed).toUpperCase();
}

async function rescheduleBooking(request:any,bookingId:string,newStartsAt:string,staffId:string|null|undefined,actorId:string,businessOverride:boolean){
  return inTransaction(async client=>{
    const booking=(await client.query<any>("SELECT * FROM bookings WHERE id=$1 FOR UPDATE",[bookingId])).rows[0];
    if(!booking)throw new ApiError(404,"BOOKING_NOT_FOUND","Booking was not found.");
    if(businessOverride)await requireBusinessAccess(client,request,booking.business_id,booking.location_id);
    else if(booking.customer_id!==actorId)throw new ApiError(404,"BOOKING_NOT_FOUND","Booking was not found.");
    if(!["PENDING","CONFIRMED"].includes(booking.status))throw new ApiError(409,"INVALID_BOOKING_TRANSITION","Booking can no longer be rescheduled.");
    const startsAt=new Date(newStartsAt);if(startsAt<=new Date())throw new ApiError(422,"BOOKING_IN_PAST","Bookings cannot be moved into the past.");
    const duration=new Date(booking.ends_at).getTime()-new Date(booking.starts_at).getTime();
    const endsAt=new Date(startsAt.getTime()+duration);
    const assignedStaff=staffId===undefined?booking.staff_id:staffId;
    const conflict=await client.query(
      `SELECT 1 FROM bookings WHERE id<>$1 AND location_id=$2
       AND ($3::uuid IS NULL OR staff_id=$3)
       AND status IN ('PENDING','CONFIRMED','CHECKED_IN')
       AND tstzrange(starts_at,ends_at,'[)')&&tstzrange($4,$5,'[)') LIMIT 1`,
      [bookingId,booking.location_id,assignedStaff,startsAt,endsAt]
    );
    if(conflict.rowCount)throw new ApiError(409,"SLOT_UNAVAILABLE","The selected time is no longer available.");
    await client.query("UPDATE bookings SET starts_at=$2,ends_at=$3,staff_id=$4,updated_at=now() WHERE id=$1",[bookingId,startsAt,endsAt,assignedStaff]);
    await client.query("INSERT INTO booking_status_history(booking_id,previous_status,next_status,actor_id,actor_role,reason) VALUES($1,$2,$2,$3,$4,'Rescheduled')",[bookingId,booking.status,actorId,requireUser(request).role]);
    await createNotificationEvent(client,{type:"BOOKING_RESCHEDULED",aggregateType:"BOOKING",aggregateId:bookingId,recipientId:booking.customer_id,actorId,businessId:booking.business_id,locationId:booking.location_id,deduplicationKey:`booking-rescheduled:${bookingId}:${startsAt.toISOString()}`,deepLink:`/bookings/${bookingId}`});
    return{data:{...booking,starts_at:startsAt,ends_at:endsAt,staff_id:assignedStaff}};
  });
}

async function customerTransition(request:any,nextStatus:string) {
  const auth=requireUser(request); const {bookingId}=z.object({bookingId:uuid}).parse(request.params);
  const body=z.object({reason:z.string().max(1000).optional()}).parse(request.body??{});
  return inTransaction(async client=>{
    const b=(await client.query<any>("SELECT * FROM bookings WHERE id=$1 AND customer_id=$2 FOR UPDATE",[bookingId,auth.sub])).rows[0];
    if(!b) throw new ApiError(404,"BOOKING_NOT_FOUND","Booking was not found.");
    try{assertBookingTransition(b.status,nextStatus,"CUSTOMER");}
    catch{throw new ApiError(409,"INVALID_BOOKING_TRANSITION","Booking can no longer be cancelled.");}
    const deadline=b.service_id?(await client.query<{cancellation_deadline_minutes:number}>("SELECT cancellation_deadline_minutes FROM services WHERE id=$1",[b.service_id])).rows[0]?.cancellation_deadline_minutes??0:0;
    if(new Date(b.starts_at).getTime()-Date.now()<deadline*60000) throw new ApiError(422,"CANCELLATION_DEADLINE_PASSED","The cancellation deadline has passed.");
    await client.query("UPDATE bookings SET status=$2,cancellation_reason=$3,updated_at=now() WHERE id=$1",[bookingId,nextStatus,body.reason??null]);
    await client.query("UPDATE coupon_redemptions SET status='REVERSED',reversed_at=now(),reversal_reason='BOOKING_CANCELLED' WHERE booking_id=$1 AND status='REDEEMED'",[bookingId]);
    await client.query("INSERT INTO booking_status_history(booking_id,previous_status,next_status,actor_id,actor_role,reason) VALUES($1,$2,$3,$4,$5,$6)",[bookingId,b.status,nextStatus,auth.sub,auth.role,body.reason??null]);
    return {data:{id:bookingId,status:nextStatus}};
  });
}

async function calculatePrice(db:any,customerId:string,body:any,lock=false) {
  const service=body.serviceId?(await db.query(`SELECT price_minor,currency FROM services WHERE id=$1 AND business_id=$2 AND active ${lock?"FOR SHARE":""}`,[body.serviceId,body.businessId])).rows[0]:{price_minor:0,currency:"CNY"};
  if(!service) throw new ApiError(404,"SERVICE_UNAVAILABLE","Service is unavailable.");
  const subtotalMinor=Number(service.price_minor)*Number(body.partySize??1);
  let discountMinor=0;
  if(body.couponId){
    const coupon=(await db.query(`SELECT * FROM coupons WHERE id=$1 AND business_id=$2 ${lock?"FOR UPDATE":""}`,[body.couponId,body.businessId])).rows[0];
    if(!coupon||!coupon.active||coupon.status!=="ACTIVE") throw new ApiError(422,"COUPON_INACTIVE","Coupon is inactive.");
    const now=new Date(),starts=new Date(body.startsAt);
    if(now<coupon.starts_at||now>=coupon.expires_at) throw new ApiError(422,"COUPON_EXPIRED","Coupon is expired.");
    if(subtotalMinor<Number(coupon.minimum_spend_minor)) throw new ApiError(422,"COUPON_MINIMUM_SPEND","Minimum spend was not reached.");
    const used=await db.query("SELECT count(*)::int total,count(*) FILTER(WHERE customer_id=$2)::int customer FROM coupon_redemptions WHERE coupon_id=$1 AND status='REDEEMED'",[body.couponId,customerId]);
    if(coupon.total_redemption_limit&&used.rows[0].total>=coupon.total_redemption_limit) throw new ApiError(409,"COUPON_EXHAUSTED","Coupon redemption limit was reached.");
    if(used.rows[0].customer>=coupon.per_customer_limit) throw new ApiError(409,"COUPON_ALREADY_USED","Per-customer redemption limit was reached.");
    discountMinor=calculateCouponDiscount({
      subtotalMinor,
      percentage:coupon.discount_percentage==null?null:Number(coupon.discount_percentage),
      fixedMinor:coupon.discount_minor==null?null:Number(coupon.discount_minor),
      maximumMinor:coupon.maximum_discount_minor==null?null:Number(coupon.maximum_discount_minor)
    });
    void starts;
  }
  return {subtotalMinor,discountMinor,totalMinor:subtotalMinor-discountMinor,currency:service.currency};
}
