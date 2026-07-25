import type { FastifyInstance } from "fastify";
import { z } from "zod";
import { pool, inTransaction } from "../../database/pool.js";
import { ApiError } from "../../lib/errors.js";
import { requireUser } from "../../plugins/auth.js";
import { createNotificationEvent, notifyBusinessMembers, requireBusinessAccess } from "../commerce/support.js";
import { createDownload, createUpload, verifyUpload } from "../../providers/storage.js";

const uuid=z.string().uuid();
const attachmentInput=z.object({
  fileName:z.string().min(1).max(240),
  mimeType:z.enum(["image/jpeg","image/png","image/webp","application/pdf"]),
  sizeBytes:z.number().int().positive().max(15*1024*1024)
});
async function customerConversation(id:string,userId:string){
  const c=(await pool.query<any>("SELECT * FROM conversations WHERE id=$1 AND customer_id=$2",[id,userId])).rows[0];
  if(!c) throw new ApiError(404,"CONVERSATION_NOT_FOUND","Conversation was not found.");
  return c;
}
export async function messagingRoutes(app:FastifyInstance){
  app.get("/conversations",async(request)=>{
    const auth=requireUser(request);
    const result=await pool.query(
      `SELECT c.*,
              b.public_name AS business_name,
              coalesce((SELECT count(*) FROM messages m WHERE m.conversation_id=c.id AND m.sender_id<>$1 AND m.sent_at>coalesce(c.customer_last_read_at,'epoch')),0)::int unread_count,
              (SELECT body FROM messages m WHERE m.conversation_id=c.id ORDER BY sequence_number DESC LIMIT 1) last_message
         FROM conversations c
         JOIN businesses b ON b.id=c.business_id
        WHERE c.customer_id=$1 AND c.kind='CUSTOMER'
        ORDER BY c.last_message_at DESC NULLS LAST`,[auth.sub]);
    return {data:result.rows};
  });
  app.post("/conversations",async(request,reply)=>{
    const auth=requireUser(request);const body=z.object({businessId:uuid,locationId:uuid.optional(),bookingId:uuid.optional(),couponId:uuid.optional(),subject:z.string().max(200).optional(),category:z.string().max(60).default("GENERAL_INQUIRY"),message:z.string().min(1).max(4000),clientMessageId:z.string().min(8).max(100)}).parse(request.body);
    const row=await inTransaction(async client=>{
      const c=(await client.query<any>("INSERT INTO conversations(business_id,location_id,customer_id,booking_id,coupon_id,subject,category,kind,status,last_message_at) VALUES($1,$2,$3,$4,$5,$6,$7,'CUSTOMER','AWAITING_BUSINESS',now()) RETURNING *",[body.businessId,body.locationId??null,auth.sub,body.bookingId??null,body.couponId??null,body.subject??null,body.category])).rows[0];
      const message=(await client.query<any>("INSERT INTO messages(conversation_id,sender_id,sender_role,body,client_message_id) VALUES($1,$2,'CUSTOMER',$3,$4) RETURNING *",[c.id,auth.sub,body.message,body.clientMessageId])).rows[0];
      await notifyBusinessMembers(client,{
        type:"UNREAD_CUSTOMER_MESSAGE",aggregateType:"CONVERSATION",aggregateId:c.id,
        actorId:auth.sub,businessId:body.businessId,locationId:body.locationId,
        deduplicationKeyPrefix:`customer-message:${message.id}`,deepLink:`/messages`,
        payload:{conversationId:c.id,preview:body.message.slice(0,120)},
      });
      return c;
    });return reply.code(201).send({data:row});
  });
  app.get("/conversations/:conversationId/messages",async(request)=>{
    const auth=requireUser(request);const {conversationId}=z.object({conversationId:uuid}).parse(request.params);
    const query=z.object({afterSequence:z.coerce.number().int().optional(),beforeSequence:z.coerce.number().int().optional(),limit:z.coerce.number().int().max(100).default(50)}).parse(request.query);
    await customerConversation(conversationId,auth.sub);
    const result=await messageRows(conversationId,query.afterSequence,query.beforeSequence,query.limit);
    return {data:result.rows,meta:{nextCursor:result.rows.at(-1)?.sequence_number??null}};
  });
  app.post("/conversations/:conversationId/messages",async(request,reply)=>{
    const auth=requireUser(request);const {conversationId}=z.object({conversationId:uuid}).parse(request.params);
    const body=z.object({body:z.string().max(4000).default(""),clientMessageId:z.string().min(8).max(100),replyToMessageId:uuid.optional(),attachmentIds:z.array(uuid).max(5).default([])}).refine(x=>x.body.trim().length>0||x.attachmentIds.length>0).parse(request.body);
    const c=await customerConversation(conversationId,auth.sub);
    if(["CLOSED","BLOCKED"].includes(c.status)) throw new ApiError(409,"CONVERSATION_NOT_WRITABLE","Conversation cannot receive messages.");
    const result=await inTransaction(async client=>{
      const message=await client.query("INSERT INTO messages(conversation_id,sender_id,sender_role,body,client_message_id,reply_to_message_id,attachment_count) VALUES($1,$2,'CUSTOMER',$3,$4,$5,$6) ON CONFLICT(conversation_id,client_message_id) DO UPDATE SET client_message_id=excluded.client_message_id RETURNING *",[conversationId,auth.sub,body.body,body.clientMessageId,body.replyToMessageId??null,body.attachmentIds.length]);
      await attachUploads(client,body.attachmentIds,conversationId,auth.sub,message.rows[0].id);
      await notifyBusinessMembers(client,{
        type:"UNREAD_CUSTOMER_MESSAGE",aggregateType:"CONVERSATION",aggregateId:conversationId,
        actorId:auth.sub,businessId:c.business_id,locationId:c.location_id,
        deduplicationKeyPrefix:`customer-message:${message.rows[0].id}`,deepLink:`/messages`,
        payload:{conversationId,preview:body.body.slice(0,120)},
      });
      return message;
    });
    await pool.query("UPDATE conversations SET status='AWAITING_BUSINESS',last_message_at=now(),updated_at=now() WHERE id=$1",[conversationId]);
    return reply.code(201).send({data:result.rows[0]});
  });
  app.post("/conversations/:conversationId/read",async(request)=>{
    const auth=requireUser(request);const {conversationId}=z.object({conversationId:uuid}).parse(request.params);await customerConversation(conversationId,auth.sub);
    await pool.query("UPDATE conversations SET customer_last_read_at=now() WHERE id=$1",[conversationId]);
    return {data:{read:true}};
  });
  app.post("/conversations/:conversationId/close",async(request)=>customerState(request,"CLOSED"));
  app.post("/conversations/:conversationId/reopen",async(request)=>customerState(request,"OPEN"));
  app.get("/conversations/:conversationId",async(request)=>{
    const auth=requireUser(request);const {conversationId}=z.object({conversationId:uuid}).parse(request.params);
    return{data:await customerConversation(conversationId,auth.sub)};
  });
  app.post("/conversations/:conversationId/attachments/presign",async(request,reply)=>{
    const auth=requireUser(request);const {conversationId}=z.object({conversationId:uuid}).parse(request.params);
    await customerConversation(conversationId,auth.sub);
    return reply.code(201).send({data:await presignAttachment(conversationId,auth.sub,attachmentInput.parse(request.body))});
  });
  app.post("/conversations/:conversationId/report",async(request,reply)=>{
    const auth=requireUser(request);const {conversationId}=z.object({conversationId:uuid}).parse(request.params);
    await customerConversation(conversationId,auth.sub);
    const body=z.object({reason:z.string().min(3).max(100),details:z.string().max(2000).optional()}).parse(request.body);
    const r=await pool.query("INSERT INTO abuse_reports(reporter_id,conversation_id,reason,details) VALUES($1,$2,$3,$4) RETURNING id,status",[auth.sub,conversationId,body.reason,body.details??null]);
    return reply.code(201).send({data:r.rows[0]});
  });

  app.get("/business/directory", async (request) => {
    const q = z.object({
      businessId: uuid,
      search: z.string().max(100).default(""),
      limit: z.coerce.number().int().min(1).max(50).default(20),
    }).parse(request.query);
    await requireBusinessAccess(pool, request, q.businessId);
    const result = await pool.query(
      `SELECT id, public_name AS name, category, city, country_region AS "countryRegion"
         FROM businesses
        WHERE id <> $1
          AND status = 'ACTIVE'
          AND ($2 = '' OR public_name ILIKE '%'||$2||'%' OR legal_name ILIKE '%'||$2||'%')
        ORDER BY public_name
        LIMIT $3`,
      [q.businessId, q.search.trim(), q.limit]
    );
    return { data: result.rows };
  });

  app.get("/business/conversations",async(request)=>{
    const q=z.object({
      businessId:uuid,
      status:z.string().optional(),
      locationId:uuid.optional(),
      unread:z.coerce.boolean().optional(),
      kind:z.enum(["CUSTOMER","B2B","ALL"]).default("ALL"),
    }).parse(request.query);
    await requireBusinessAccess(pool,request,q.businessId,q.locationId);
    const result=await pool.query(
      `SELECT c.*,
              b.public_name AS business_name,
              pb.public_name AS peer_business_name,
              u.display_name AS customer_name,
              CASE
                WHEN c.kind='B2B' AND c.business_id=$1 THEN c.peer_business_id
                WHEN c.kind='B2B' AND c.peer_business_id=$1 THEN c.business_id
                ELSE NULL
              END AS counterpart_business_id,
              CASE
                WHEN c.kind='B2B' AND c.business_id=$1 THEN pb.public_name
                WHEN c.kind='B2B' AND c.peer_business_id=$1 THEN b.public_name
                ELSE coalesce(u.display_name, c.subject, c.category)
              END AS counterpart_name,
              (SELECT body FROM messages m WHERE m.conversation_id=c.id AND m.deleted_at IS NULL ORDER BY sequence_number DESC LIMIT 1) AS last_message,
              (
                SELECT count(*)::int FROM messages m
                 WHERE m.conversation_id=c.id AND m.deleted_at IS NULL
                   AND (
                     (c.kind='CUSTOMER' AND m.sender_role='CUSTOMER'
                       AND m.sent_at > coalesce(c.business_last_read_at,'epoch'))
                     OR
                     (c.kind='B2B' AND coalesce(m.sender_business_id::text,'') <> $1::text
                       AND m.sent_at > coalesce(
                         CASE WHEN c.business_id=$1 THEN c.business_last_read_at
                              ELSE c.peer_business_last_read_at END,
                         'epoch'))
                   )
              ) AS unread_count
         FROM conversations c
         JOIN businesses b ON b.id=c.business_id
         LEFT JOIN businesses pb ON pb.id=c.peer_business_id
         LEFT JOIN users u ON u.id=c.customer_id
        WHERE (c.business_id=$1 OR c.peer_business_id=$1)
          AND ($2::uuid IS NULL OR c.location_id=$2)
          AND ($3::conversation_status IS NULL OR c.status=$3)
          AND ($4='ALL' OR c.kind=$4)
        ORDER BY c.last_message_at DESC NULLS LAST`,
      [q.businessId,q.locationId??null,q.status??null,q.kind]
    );
    return {data:q.unread?result.rows.filter((x:any)=>x.unread_count>0):result.rows};
  });

  app.post("/business/conversations", async (request, reply) => {
    const auth = requireUser(request);
    const body = z.object({
      businessId: uuid,
      peerBusinessId: uuid,
      subject: z.string().max(200).optional(),
      category: z.string().max(60).default("SUPPLIER"),
      message: z.string().min(1).max(4000),
      clientMessageId: z.string().min(8).max(100),
    }).refine((x) => x.businessId !== x.peerBusinessId, {
      message: "Cannot message your own business",
    }).parse(request.body);
    await requireBusinessAccess(pool, request, body.businessId);
    const peer = (await pool.query(
      "SELECT id FROM businesses WHERE id=$1 AND status='ACTIVE'",
      [body.peerBusinessId]
    )).rows[0];
    if (!peer) throw new ApiError(404, "BUSINESS_NOT_FOUND", "Peer business was not found.");

    const row = await inTransaction(async (client) => {
      const existing = (await client.query<any>(
        `SELECT * FROM conversations
          WHERE kind='B2B'
            AND status NOT IN ('CLOSED','BLOCKED')
            AND (
              (business_id=$1 AND peer_business_id=$2)
              OR (business_id=$2 AND peer_business_id=$1)
            )
          ORDER BY last_message_at DESC NULLS LAST
          LIMIT 1
          FOR UPDATE`,
        [body.businessId, body.peerBusinessId]
      )).rows[0];

      let conversation = existing;
      if (!conversation) {
        conversation = (await client.query<any>(
          `INSERT INTO conversations(
             business_id, peer_business_id, customer_id, subject, category, kind, status, last_message_at
           ) VALUES($1,$2,NULL,$3,$4,'B2B','OPEN',now()) RETURNING *`,
          [body.businessId, body.peerBusinessId, body.subject ?? null, body.category]
        )).rows[0];
      }

      const message = (await client.query<any>(
        `INSERT INTO messages(
           conversation_id,sender_id,sender_role,sender_business_id,body,client_message_id
         ) VALUES($1,$2,'BUSINESS',$3,$4,$5)
         ON CONFLICT(conversation_id,client_message_id)
         DO UPDATE SET client_message_id=excluded.client_message_id
         RETURNING *`,
        [conversation.id, auth.sub, body.businessId, body.message, body.clientMessageId]
      )).rows[0];

      await client.query(
        "UPDATE conversations SET last_message_at=now(), updated_at=now(), status='OPEN' WHERE id=$1",
        [conversation.id]
      );
      await notifyBusinessMembers(client, {
        type: "UNREAD_BUSINESS_MESSAGE",
        aggregateType: "CONVERSATION",
        aggregateId: conversation.id,
        actorId: auth.sub,
        businessId: body.peerBusinessId,
        deduplicationKeyPrefix: `b2b-message:${message.id}`,
        deepLink: `/messages`,
        payload: { conversationId: conversation.id, preview: body.message.slice(0, 120), fromBusinessId: body.businessId },
      });
      return conversation;
    });
    return reply.code(201).send({ data: row });
  });

  app.post("/business/conversations/:conversationId/messages",async(request,reply)=>{
    const auth=requireUser(request);const {conversationId}=z.object({conversationId:uuid}).parse(request.params);
    const body=z.object({body:z.string().max(4000).default(""),clientMessageId:z.string().min(8).max(100),attachmentIds:z.array(uuid).max(5).default([])}).refine(x=>x.body.trim().length>0||x.attachmentIds.length>0).parse(request.body);
    const queryBusinessId=z.object({businessId:uuid.optional()}).parse(request.query).businessId;
    const c=(await pool.query<any>("SELECT * FROM conversations WHERE id=$1",[conversationId])).rows[0];
    if(!c) throw new ApiError(404,"CONVERSATION_NOT_FOUND","Conversation was not found.");
    const actingBusinessId = await resolveBusinessConversationAccess(request, c, queryBusinessId);
    if(["CLOSED","BLOCKED"].includes(c.status)) throw new ApiError(409,"CONVERSATION_NOT_WRITABLE","Conversation cannot receive messages.");
    const result=await inTransaction(async client=>{
      const message=await client.query(
        `INSERT INTO messages(
           conversation_id,sender_id,sender_role,sender_business_id,body,client_message_id,attachment_count
         ) VALUES($1,$2,'BUSINESS',$3,$4,$5,$6)
         ON CONFLICT(conversation_id,client_message_id) DO UPDATE SET client_message_id=excluded.client_message_id
         RETURNING *`,
        [conversationId,auth.sub,actingBusinessId,body.body,body.clientMessageId,body.attachmentIds.length]
      );
      await attachUploads(client,body.attachmentIds,conversationId,auth.sub,message.rows[0].id);
      return message;
    });
    if (c.kind === "B2B") {
      const peerId = c.business_id === actingBusinessId ? c.peer_business_id : c.business_id;
      await pool.query("UPDATE conversations SET status='OPEN',last_message_at=now(),updated_at=now() WHERE id=$1",[conversationId]);
      await notifyBusinessMembers(pool, {
        type: "UNREAD_BUSINESS_MESSAGE",
        aggregateType: "CONVERSATION",
        aggregateId: conversationId,
        actorId: auth.sub,
        businessId: peerId,
        deduplicationKeyPrefix: `b2b-message:${result.rows[0].id}`,
        deepLink: `/messages`,
        payload: { conversationId, preview: body.body.slice(0, 120), fromBusinessId: actingBusinessId },
      });
    } else {
      await pool.query("UPDATE conversations SET status='AWAITING_CUSTOMER',last_message_at=now(),updated_at=now() WHERE id=$1",[conversationId]);
      await createNotificationEvent(pool,{type:"MESSAGE_RECEIVED",aggregateType:"CONVERSATION",aggregateId:conversationId,recipientId:c.customer_id,actorId:auth.sub,businessId:c.business_id,locationId:c.location_id,deduplicationKey:`message:${result.rows[0].id}`,deepLink:`/messages/${conversationId}`});
    }
    return reply.code(201).send({data:result.rows[0]});
  });
  app.post("/business/conversations/:conversationId/assign",async(request)=>{
    const {conversationId}=z.object({conversationId:uuid}).parse(request.params);const body=z.object({staffId:uuid}).parse(request.body);
    const c=(await pool.query<any>("SELECT * FROM conversations WHERE id=$1",[conversationId])).rows[0];if(!c)throw new ApiError(404,"CONVERSATION_NOT_FOUND","Conversation was not found.");
    await resolveBusinessConversationAccess(request, c);
    if (c.kind === "B2B") throw new ApiError(422, "B2B_ASSIGN_UNSUPPORTED", "Assign is only for customer chats.");
    await pool.query("UPDATE conversations SET assigned_staff_id=$2,updated_at=now() WHERE id=$1",[conversationId,body.staffId]);
    return {data:{conversationId,assignedStaffId:body.staffId}};
  });
  app.get("/business/conversations/:conversationId",async(request)=>{
    const {conversationId}=z.object({conversationId:uuid}).parse(request.params);
    const c=(await pool.query<any>("SELECT * FROM conversations WHERE id=$1",[conversationId])).rows[0];
    if(!c)throw new ApiError(404,"CONVERSATION_NOT_FOUND","Conversation was not found.");
    await resolveBusinessConversationAccess(request, c);
    return{data:c};
  });
  app.get("/business/conversations/:conversationId/messages",async(request)=>{
    const {conversationId}=z.object({conversationId:uuid}).parse(request.params);
    const q=z.object({afterSequence:z.coerce.number().int().optional(),beforeSequence:z.coerce.number().int().optional(),limit:z.coerce.number().int().max(100).default(50)}).parse(request.query);
    const c=(await pool.query<any>("SELECT * FROM conversations WHERE id=$1",[conversationId])).rows[0];
    if(!c)throw new ApiError(404,"CONVERSATION_NOT_FOUND","Conversation was not found.");
    await resolveBusinessConversationAccess(request, c);
    const result=await messageRows(conversationId,q.afterSequence,q.beforeSequence,q.limit);
    return{data:result.rows,meta:{nextCursor:result.rows.at(-1)?.sequence_number??null}};
  });
  app.post("/business/conversations/:conversationId/read",async(request)=>{
    const {conversationId}=z.object({conversationId:uuid}).parse(request.params);
    const queryBusinessId=z.object({businessId:uuid.optional()}).parse(request.query).businessId
      ?? z.object({businessId:uuid.optional()}).parse(request.body ?? {}).businessId;
    const c=(await pool.query<any>("SELECT * FROM conversations WHERE id=$1",[conversationId])).rows[0];
    if(!c)throw new ApiError(404,"CONVERSATION_NOT_FOUND","Conversation was not found.");
    const actingBusinessId = await resolveBusinessConversationAccess(request, c, queryBusinessId);
    if (c.kind === "B2B" && c.peer_business_id === actingBusinessId) {
      await pool.query("UPDATE conversations SET peer_business_last_read_at=now() WHERE id=$1",[conversationId]);
    } else {
      await pool.query("UPDATE conversations SET business_last_read_at=now() WHERE id=$1",[conversationId]);
    }
    return{data:{read:true}};
  });
  app.post("/business/conversations/:conversationId/attachments/presign",async(request,reply)=>{
    const auth=requireUser(request);const {conversationId}=z.object({conversationId:uuid}).parse(request.params);
    const c=(await pool.query<any>("SELECT * FROM conversations WHERE id=$1",[conversationId])).rows[0];
    if(!c)throw new ApiError(404,"CONVERSATION_NOT_FOUND","Conversation was not found.");
    await resolveBusinessConversationAccess(request, c);
    return reply.code(201).send({data:await presignAttachment(conversationId,auth.sub,attachmentInput.parse(request.body))});
  });
  app.post("/business/conversations/:conversationId/internal-notes",async(request,reply)=>{
    const auth=requireUser(request);const {conversationId}=z.object({conversationId:uuid}).parse(request.params);
    const body=z.object({body:z.string().min(1).max(4000)}).parse(request.body);
    const c=(await pool.query<any>("SELECT * FROM conversations WHERE id=$1",[conversationId])).rows[0];
    if(!c)throw new ApiError(404,"CONVERSATION_NOT_FOUND","Conversation was not found.");
    await resolveBusinessConversationAccess(request, c);
    if (c.kind === "B2B") throw new ApiError(422, "B2B_NOTES_UNSUPPORTED", "Internal notes are only for customer chats.");
    const r=await pool.query("INSERT INTO internal_conversation_notes(conversation_id,author_id,body) VALUES($1,$2,$3) RETURNING *",[conversationId,auth.sub,body.body]);
    return reply.code(201).send({data:r.rows[0]});
  });
}

async function resolveBusinessConversationAccess(
  request: any,
  conversation: any,
  preferredBusinessId?: string
) {
  const candidates = [conversation.business_id, conversation.peer_business_id].filter(Boolean) as string[];
  if (preferredBusinessId && candidates.includes(preferredBusinessId)) {
    await requireBusinessAccess(pool, request, preferredBusinessId, conversation.location_id);
    return preferredBusinessId;
  }
  for (const businessId of candidates) {
    try {
      await requireBusinessAccess(pool, request, businessId, conversation.location_id);
      return businessId;
    } catch {
      // try next participant business
    }
  }
  throw new ApiError(403, "BUSINESS_SCOPE_REQUIRED", "You cannot access this conversation.");
}

async function customerState(request:any,status:string){const auth=requireUser(request);const {conversationId}=z.object({conversationId:uuid}).parse(request.params);await customerConversation(conversationId,auth.sub);await pool.query("UPDATE conversations SET status=$2,closed_at=CASE WHEN $2='CLOSED' THEN now() ELSE NULL END,updated_at=now() WHERE id=$1",[conversationId,status]);return{data:{id:conversationId,status}};}

async function messageRows(conversationId:string,after?:number,before?:number,limit=50){
  const result=await pool.query<any>(
    `SELECT m.*,coalesce(a.items,'[]'::json) attachments
       FROM messages m
       LEFT JOIN LATERAL (
         SELECT json_agg(json_build_object(
           'id',ma.id,'file_name',ma.file_name,'mime_type',ma.mime_type,
           'size_bytes',ma.size_bytes,'storage_key',ma.storage_key
         )) items FROM message_attachments ma WHERE ma.message_id=m.id AND ma.scan_status<>'REJECTED'
       ) a ON true
      WHERE m.conversation_id=$1 AND m.deleted_at IS NULL
        AND ($2::bigint IS NULL OR m.sequence_number>$2)
        AND ($3::bigint IS NULL OR m.sequence_number<$3)
      ORDER BY m.sequence_number DESC LIMIT $4`,
    [conversationId,after??null,before??null,limit]
  );
  for(const message of result.rows){
    for(const attachment of message.attachments??[]){
      attachment.download_url=await createDownload(attachment.storage_key);
      delete attachment.storage_key;
    }
  }
  return result;
}

async function presignAttachment(conversationId:string,userId:string,input:z.infer<typeof attachmentInput>){
  const upload=await createUpload(input.mimeType,input.sizeBytes);
  const row=await pool.query(
    `INSERT INTO message_attachments(conversation_id,uploader_id,storage_key,file_name,mime_type,size_bytes)
     VALUES($1,$2,$3,$4,$5,$6) RETURNING id`,
    [conversationId,userId,upload.key,input.fileName,input.mimeType,input.sizeBytes]
  );
  return{attachmentId:row.rows[0].id,uploadUrl:upload.url,expiresIn:upload.expiresIn,headers:{"content-type":input.mimeType}};
}

async function attachUploads(db:any,ids:string[],conversationId:string,userId:string,messageId:string){
  for(const id of ids){
    const attachment=(await db.query(
      "SELECT * FROM message_attachments WHERE id=$1 AND conversation_id=$2 AND uploader_id=$3 AND message_id IS NULL FOR UPDATE",
      [id,conversationId,userId]
    )).rows[0];
    if(!attachment)throw new ApiError(422,"INVALID_ATTACHMENT","Attachment is unavailable.");
    const head=await verifyUpload(attachment.storage_key);
    if(!head.ContentLength||head.ContentLength>15*1024*1024||head.ContentLength!==Number(attachment.size_bytes)){
      throw new ApiError(422,"INVALID_ATTACHMENT","Attachment upload did not pass validation.");
    }
    await db.query("UPDATE message_attachments SET message_id=$2,scan_status='PENDING' WHERE id=$1",[id,messageId]);
  }
}
