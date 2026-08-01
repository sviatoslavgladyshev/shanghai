import type { FastifyInstance } from "fastify";
import { z } from "zod";
import { pool, inTransaction } from "../../database/pool.js";
import { ApiError } from "../../lib/errors.js";
import { requireUser } from "../../plugins/auth.js";
import { createNotificationEvent, notifyBusinessMembers, requireBusinessAccess } from "../commerce/support.js";
import { createDownload, createUpload, verifyUpload } from "../../providers/storage.js";
import {
  decryptMessageBody,
  encryptMessageBody,
  isEncryptedBody,
  messagePreview,
} from "../../lib/message-crypto.js";
import { scoreB2bPeer, sortByScoreDesc } from "../../lib/business-ranking.js";

const uuid = z.string().uuid();
const ONLINE_WINDOW_MS = 2 * 60 * 1000;
const TYPING_TTL_MS = 6000;
const MAX_ATTACHMENT_BYTES = 40 * 1024 * 1024;

const ALLOWED_ATTACHMENT_MIMES = [
  "image/jpeg",
  "image/png",
  "image/webp",
  "image/gif",
  "video/mp4",
  "video/quicktime",
  "video/webm",
  "audio/mp4",
  "audio/m4a",
  "audio/mpeg",
  "audio/aac",
  "audio/x-m4a",
  "audio/webm",
  "audio/ogg",
  "application/pdf",
] as const;

const attachmentInput = z.object({
  fileName: z.string().min(1).max(240),
  mimeType: z.enum(ALLOWED_ATTACHMENT_MIMES),
  sizeBytes: z.number().int().positive().max(MAX_ATTACHMENT_BYTES),
});

function messageTypeFromMime(mime?: string | null) {
  if (!mime) return "TEXT";
  if (mime.startsWith("image/")) return "IMAGE";
  if (mime.startsWith("video/")) return "VIDEO";
  if (mime.startsWith("audio/")) return "VOICE";
  if (mime === "application/pdf") return "FILE";
  return "TEXT";
}

function customerOwnerKey(userId: string) {
  return `customer:${userId}`;
}

function businessOwnerKey(businessId: string) {
  return `business:${businessId}`;
}

async function upsertInboxField(
  conversationId: string,
  ownerKey: string,
  field: "pinned_at" | "archived_at" | "hidden_at",
  value: Date | null,
) {
  const columns = {
    pinned_at: field === "pinned_at" ? value : undefined,
    archived_at: field === "archived_at" ? value : undefined,
    hidden_at: field === "hidden_at" ? value : undefined,
  };
  await pool.query(
    `INSERT INTO conversation_inbox_state(conversation_id, owner_key, pinned_at, archived_at, hidden_at, updated_at)
     VALUES($1,$2,$3,$4,$5,now())
     ON CONFLICT(conversation_id, owner_key) DO UPDATE SET
       pinned_at=CASE WHEN $6 THEN excluded.pinned_at ELSE conversation_inbox_state.pinned_at END,
       archived_at=CASE WHEN $7 THEN excluded.archived_at ELSE conversation_inbox_state.archived_at END,
       hidden_at=CASE WHEN $8 THEN excluded.hidden_at ELSE conversation_inbox_state.hidden_at END,
       updated_at=now()`,
    [
      conversationId,
      ownerKey,
      columns.pinned_at ?? null,
      columns.archived_at ?? null,
      columns.hidden_at ?? null,
      field === "pinned_at",
      field === "archived_at",
      field === "hidden_at",
    ],
  );
}

async function customerConversation(id: string, userId: string) {
  const c = (await pool.query<any>("SELECT * FROM conversations WHERE id=$1 AND customer_id=$2", [id, userId])).rows[0];
  if (!c) throw new ApiError(404, "CONVERSATION_NOT_FOUND", "Conversation was not found.");
  return c;
}

async function upsertPresence(userId: string, online = true) {
  await pool.query(
    `INSERT INTO user_presence(user_id, last_seen_at, is_online, updated_at)
     VALUES($1, now(), $2, now())
     ON CONFLICT(user_id) DO UPDATE
       SET last_seen_at=now(), is_online=excluded.is_online, updated_at=now()`,
    [userId, online]
  );
}

function presencePayload(row?: { is_online?: boolean; last_seen_at?: string | Date } | null) {
  if (!row?.last_seen_at) {
    return { online: false, lastSeenAt: null as string | null };
  }
  const lastSeen = new Date(row.last_seen_at).getTime();
  const online = Boolean(row.is_online) && Date.now() - lastSeen <= ONLINE_WINDOW_MS;
  return { online, lastSeenAt: new Date(row.last_seen_at).toISOString() };
}

async function businessPresence(businessId: string) {
  const row = (await pool.query<any>(
    `SELECT p.is_online, p.last_seen_at
       FROM business_memberships bm
       JOIN user_presence p ON p.user_id=bm.user_id
      WHERE bm.business_id=$1 AND bm.status='active'
      ORDER BY p.last_seen_at DESC NULLS LAST
      LIMIT 1`,
    [businessId]
  )).rows[0];
  return presencePayload(row);
}

async function userPresence(userId: string) {
  const row = (await pool.query<any>(
    "SELECT is_online, last_seen_at FROM user_presence WHERE user_id=$1",
    [userId]
  )).rows[0];
  return presencePayload(row);
}

async function isPeerTyping(conversationId: string, excludeUserId: string) {
  const row = (
    await pool.query(
      `SELECT 1 FROM conversation_typing
        WHERE conversation_id=$1
          AND user_id<>$2
          AND updated_at > now() - interval '6 seconds'
        LIMIT 1`,
      [conversationId, excludeUserId],
    )
  ).rows[0];
  return Boolean(row);
}

async function setTyping(conversationId: string, userId: string, typing: boolean) {
  if (typing) {
    await pool.query(
      `INSERT INTO conversation_typing(conversation_id, user_id, updated_at)
       VALUES($1,$2,now())
       ON CONFLICT(conversation_id, user_id) DO UPDATE SET updated_at=now()`,
      [conversationId, userId],
    );
  } else {
    await pool.query(
      `DELETE FROM conversation_typing WHERE conversation_id=$1 AND user_id=$2`,
      [conversationId, userId],
    );
  }
}

async function markMessagesRead(conversationId: string, readerId: string, peerReadAtColumn: "customer_last_read_at" | "business_last_read_at" | "peer_business_last_read_at") {
  await pool.query(`UPDATE conversations SET ${peerReadAtColumn}=now() WHERE id=$1`, [conversationId]);
  await pool.query(
    `INSERT INTO message_read_receipts(message_id, user_id, read_at)
     SELECT m.id, $2, now()
       FROM messages m
      WHERE m.conversation_id=$1
        AND m.deleted_at IS NULL
        AND m.sender_id <> $2
     ON CONFLICT(message_id, user_id) DO UPDATE SET read_at=excluded.read_at`,
    [conversationId, readerId]
  );
}

export async function messagingRoutes(app: FastifyInstance) {
  app.post("/presence/heartbeat", async (request) => {
    const auth = requireUser(request);
    await upsertPresence(auth.sub, true);
    return { data: { online: true, lastSeenAt: new Date().toISOString() } };
  });

  app.post("/presence/offline", async (request) => {
    const auth = requireUser(request);
    await upsertPresence(auth.sub, false);
    return { data: { online: false } };
  });

  app.get("/conversations", async (request) => {
    const auth = requireUser(request);
    await upsertPresence(auth.sub, true);
    const q = z.object({
      archived: z.coerce.boolean().optional().default(false),
    }).parse(request.query ?? {});
    const ownerKey = customerOwnerKey(auth.sub);
    const result = await pool.query(
      `SELECT c.*,
              b.public_name AS business_name,
              coalesce((SELECT count(*) FROM messages m WHERE m.conversation_id=c.id AND m.sender_id<>$1 AND m.deleted_at IS NULL AND m.sent_at>coalesce(c.customer_last_read_at,'epoch')),0)::int unread_count,
              (SELECT CASE WHEN m.deleted_at IS NOT NULL THEN 'Сообщение удалено' ELSE m.body END
                 FROM messages m WHERE m.conversation_id=c.id ORDER BY sequence_number DESC LIMIT 1) last_message,
              c.business_last_read_at AS peer_last_read_at,
              inbox.pinned_at,
              inbox.archived_at,
              inbox.hidden_at
         FROM conversations c
         JOIN businesses b ON b.id=c.business_id
         LEFT JOIN conversation_inbox_state inbox
           ON inbox.conversation_id=c.id AND inbox.owner_key=$2
        WHERE c.customer_id=$1 AND c.kind='CUSTOMER'
          AND inbox.hidden_at IS NULL
          AND (($3::boolean = true AND inbox.archived_at IS NOT NULL)
            OR ($3::boolean = false AND inbox.archived_at IS NULL))
        ORDER BY inbox.pinned_at DESC NULLS LAST, c.last_message_at DESC NULLS LAST`,
      [auth.sub, ownerKey, q.archived]
    );
    const data = [];
    for (const row of result.rows) {
      const presence = await businessPresence(row.business_id);
      data.push({
        ...row,
        last_message: messagePreview(row.last_message),
        peer_online: presence.online,
        peer_last_seen_at: presence.lastSeenAt,
        pinned: Boolean(row.pinned_at),
        archived: Boolean(row.archived_at),
      });
    }
    return { data };
  });

  app.post("/conversations", async (request, reply) => {
    const auth = requireUser(request);
    await upsertPresence(auth.sub, true);
    const body = z.object({
      businessId: uuid,
      locationId: uuid.optional(),
      bookingId: uuid.optional(),
      couponId: uuid.optional(),
      subject: z.string().max(200).optional(),
      category: z.string().max(60).default("GENERAL_INQUIRY"),
      message: z.string().max(4000).optional().default(""),
      clientMessageId: z.string().min(8).max(100),
    }).parse(request.body);
    const trimmed = body.message.trim();
    const row = await inTransaction(async (client) => {
      const existing = (await client.query<any>(
        `SELECT * FROM conversations
          WHERE kind='CUSTOMER'
            AND customer_id=$1
            AND business_id=$2
            AND status NOT IN ('CLOSED','BLOCKED')
          ORDER BY last_message_at DESC NULLS LAST
          LIMIT 1
          FOR UPDATE`,
        [auth.sub, body.businessId]
      )).rows[0];

      let c = existing;
      if (!c) {
        c = (await client.query<any>(
          "INSERT INTO conversations(business_id,location_id,customer_id,booking_id,coupon_id,subject,category,kind,status,last_message_at) VALUES($1,$2,$3,$4,$5,$6,$7,'CUSTOMER','AWAITING_BUSINESS',now()) RETURNING *",
          [body.businessId, body.locationId ?? null, auth.sub, body.bookingId ?? null, body.couponId ?? null, body.subject ?? null, body.category]
        )).rows[0];
      } else {
        await client.query(
          `UPDATE conversations
              SET location_id=coalesce($2, location_id),
                  booking_id=coalesce($3, booking_id),
                  coupon_id=coalesce($4, coupon_id),
                  subject=coalesce($5, subject),
                  status='AWAITING_BUSINESS',
                  last_message_at=coalesce(last_message_at, now()),
                  updated_at=now(),
                  closed_at=NULL
            WHERE id=$1`,
          [c.id, body.locationId ?? null, body.bookingId ?? null, body.couponId ?? null, body.subject ?? null]
        );
        c = (await client.query<any>("SELECT * FROM conversations WHERE id=$1", [c.id])).rows[0];
      }

      if (trimmed.length > 0) {
        const message = (await client.query<any>(
          "INSERT INTO messages(conversation_id,sender_id,sender_role,body,client_message_id,encryption_version) VALUES($1,$2,'CUSTOMER',$3,$4,1) RETURNING *",
          [c.id, auth.sub, encryptMessageBody(trimmed), body.clientMessageId]
        )).rows[0];
        await client.query(
          "UPDATE conversations SET last_message_at=now(), updated_at=now() WHERE id=$1",
          [c.id],
        );
        await notifyBusinessMembers(client, {
          type: "UNREAD_CUSTOMER_MESSAGE",
          aggregateType: "CONVERSATION",
          aggregateId: c.id,
          actorId: auth.sub,
          businessId: body.businessId,
          locationId: body.locationId ?? c.location_id,
          deduplicationKeyPrefix: `customer-message:${message.id}`,
          deepLink: `/messages?conversationId=${c.id}`,
          payload: { conversationId: c.id, preview: trimmed.slice(0, 120) },
        });
      }
      return c;
    });
    return reply.code(201).send({ data: row });
  });

  app.get("/conversations/:conversationId/messages", async (request) => {
    const auth = requireUser(request);
    const { conversationId } = z.object({ conversationId: uuid }).parse(request.params);
    const query = z.object({
      afterSequence: z.coerce.number().int().optional(),
      beforeSequence: z.coerce.number().int().optional(),
      limit: z.coerce.number().int().max(100).default(50),
    }).parse(request.query);
    await customerConversation(conversationId, auth.sub);
    await upsertPresence(auth.sub, true);
    const result = await messageRows(conversationId, query.afterSequence, query.beforeSequence, query.limit);
    const peerTyping = await isPeerTyping(conversationId, auth.sub);
    return {
      data: result.rows,
      meta: {
        nextCursor: result.rows.at(-1)?.sequence_number ?? null,
        peer_typing: peerTyping,
      },
    };
  });

  app.get("/conversations/:conversationId/presence", async (request) => {
    const auth = requireUser(request);
    const { conversationId } = z.object({ conversationId: uuid }).parse(request.params);
    const c = await customerConversation(conversationId, auth.sub);
    await upsertPresence(auth.sub, true);
    const presence = await businessPresence(c.business_id);
    const peerTyping = await isPeerTyping(conversationId, auth.sub);
    return {
      data: {
        ...presence,
        peer_typing: peerTyping,
        peerLastReadAt: c.business_last_read_at,
      },
    };
  });

  app.post("/conversations/:conversationId/typing", async (request) => {
    const auth = requireUser(request);
    const { conversationId } = z.object({ conversationId: uuid }).parse(request.params);
    const body = z.object({ typing: z.boolean() }).parse(request.body);
    await customerConversation(conversationId, auth.sub);
    await upsertPresence(auth.sub, true);
    await setTyping(conversationId, auth.sub, body.typing);
    return { data: { typing: body.typing } };
  });

  app.post("/conversations/:conversationId/messages", async (request, reply) => {
    const auth = requireUser(request);
    const { conversationId } = z.object({ conversationId: uuid }).parse(request.params);
    const body = z.object({
      body: z.string().max(4000).default(""),
      clientMessageId: z.string().min(8).max(100),
      replyToMessageId: uuid.optional(),
      attachmentIds: z.array(uuid).max(5).default([]),
      messageType: z.enum(["TEXT", "IMAGE", "VIDEO", "VOICE", "FILE", "LOCATION"]).optional(),
    }).refine((x) => x.body.trim().length > 0 || x.attachmentIds.length > 0).parse(request.body);
    const c = await customerConversation(conversationId, auth.sub);
    if (["CLOSED", "BLOCKED"].includes(c.status)) {
      throw new ApiError(409, "CONVERSATION_NOT_WRITABLE", "Conversation cannot receive messages.");
    }
    await upsertPresence(auth.sub, true);
    await setTyping(conversationId, auth.sub, false);
    const inferredType = body.messageType ?? (body.attachmentIds.length ? "IMAGE" : "TEXT");
    const encryptedBody = encryptMessageBody(body.body);
    const result = await inTransaction(async (client) => {
      const message = await client.query(
        `INSERT INTO messages(conversation_id,sender_id,sender_role,body,client_message_id,reply_to_message_id,attachment_count,message_type,encryption_version)
         VALUES($1,$2,'CUSTOMER',$3,$4,$5,$6,$7,1)
         ON CONFLICT(conversation_id,client_message_id) DO UPDATE SET client_message_id=excluded.client_message_id
         RETURNING *`,
        [conversationId, auth.sub, encryptedBody, body.clientMessageId, body.replyToMessageId ?? null, body.attachmentIds.length, inferredType]
      );
      await attachUploads(client, body.attachmentIds, conversationId, auth.sub, message.rows[0].id);
      if (body.attachmentIds.length && !body.messageType) {
        const mime = (await client.query<{ mime_type: string }>(
          "SELECT mime_type FROM message_attachments WHERE id=$1",
          [body.attachmentIds[0]]
        )).rows[0]?.mime_type;
        await client.query("UPDATE messages SET message_type=$2 WHERE id=$1", [
          message.rows[0].id,
          messageTypeFromMime(mime),
        ]);
      }
      await notifyBusinessMembers(client, {
        type: "UNREAD_CUSTOMER_MESSAGE",
        aggregateType: "CONVERSATION",
        aggregateId: conversationId,
        actorId: auth.sub,
        businessId: c.business_id,
        locationId: c.location_id,
        deduplicationKeyPrefix: `customer-message:${message.rows[0].id}`,
        deepLink: `/messages?conversationId=${conversationId}`,
        payload: { conversationId, preview: messagePreview(body.body || "Вложение") },
      });
      return message;
    });
    await pool.query(
      "UPDATE conversations SET status='AWAITING_BUSINESS',last_message_at=now(),updated_at=now() WHERE id=$1",
      [conversationId]
    );
    return reply.code(201).send({ data: presentMessage(result.rows[0]) });
  });

  app.patch("/conversations/:conversationId/messages/:messageId", async (request) => {
    const auth = requireUser(request);
    const { conversationId, messageId } = z.object({ conversationId: uuid, messageId: uuid }).parse(request.params);
    const body = z.object({ body: z.string().min(1).max(4000) }).parse(request.body);
    await customerConversation(conversationId, auth.sub);
    const row = (await pool.query<any>(
      `UPDATE messages
          SET body=$4, edited_at=now(), edit_version=coalesce(edit_version,0)+1, encryption_version=1
        WHERE id=$1 AND conversation_id=$2 AND sender_id=$3 AND deleted_at IS NULL
        RETURNING *`,
      [messageId, conversationId, auth.sub, encryptMessageBody(body.body)]
    )).rows[0];
    if (!row) throw new ApiError(404, "MESSAGE_NOT_FOUND", "Message was not found or cannot be edited.");
    return { data: presentMessage(row) };
  });

  app.delete("/conversations/:conversationId/messages/:messageId", async (request) => {
    const auth = requireUser(request);
    const { conversationId, messageId } = z.object({ conversationId: uuid, messageId: uuid }).parse(request.params);
    await customerConversation(conversationId, auth.sub);
    const row = (await pool.query<any>(
      `UPDATE messages
          SET deleted_at=now(), body=$4, attachment_count=0, edited_at=coalesce(edited_at, now())
        WHERE id=$1 AND conversation_id=$2 AND sender_id=$3 AND deleted_at IS NULL
        RETURNING *`,
      [messageId, conversationId, auth.sub, encryptMessageBody("")]
    )).rows[0];
    if (!row) throw new ApiError(404, "MESSAGE_NOT_FOUND", "Message was not found or cannot be deleted.");
    await pool.query("UPDATE message_attachments SET scan_status='REJECTED' WHERE message_id=$1", [messageId]);
    return { data: presentMessage(row) };
  });

  app.post("/conversations/:conversationId/read", async (request) => {
    const auth = requireUser(request);
    const { conversationId } = z.object({ conversationId: uuid }).parse(request.params);
    await customerConversation(conversationId, auth.sub);
    await upsertPresence(auth.sub, true);
    await markMessagesRead(conversationId, auth.sub, "customer_last_read_at");
    return { data: { read: true } };
  });

  app.post("/conversations/:conversationId/close", async (request) => customerState(request, "CLOSED"));
  app.post("/conversations/:conversationId/reopen", async (request) => customerState(request, "OPEN"));

  app.post("/conversations/:conversationId/pin", async (request) => {
    const auth = requireUser(request);
    const { conversationId } = z.object({ conversationId: uuid }).parse(request.params);
    await customerConversation(conversationId, auth.sub);
    await upsertInboxField(conversationId, customerOwnerKey(auth.sub), "pinned_at", new Date());
    return { data: { id: conversationId, pinned: true } };
  });

  app.delete("/conversations/:conversationId/pin", async (request) => {
    const auth = requireUser(request);
    const { conversationId } = z.object({ conversationId: uuid }).parse(request.params);
    await customerConversation(conversationId, auth.sub);
    await upsertInboxField(conversationId, customerOwnerKey(auth.sub), "pinned_at", null);
    return { data: { id: conversationId, pinned: false } };
  });

  app.post("/conversations/:conversationId/archive", async (request) => {
    const auth = requireUser(request);
    const { conversationId } = z.object({ conversationId: uuid }).parse(request.params);
    await customerConversation(conversationId, auth.sub);
    await upsertInboxField(conversationId, customerOwnerKey(auth.sub), "archived_at", new Date());
    return { data: { id: conversationId, archived: true } };
  });

  app.post("/conversations/:conversationId/unarchive", async (request) => {
    const auth = requireUser(request);
    const { conversationId } = z.object({ conversationId: uuid }).parse(request.params);
    await customerConversation(conversationId, auth.sub);
    await upsertInboxField(conversationId, customerOwnerKey(auth.sub), "archived_at", null);
    return { data: { id: conversationId, archived: false } };
  });

  app.post("/conversations/:conversationId/hide", async (request) => {
    const auth = requireUser(request);
    const { conversationId } = z.object({ conversationId: uuid }).parse(request.params);
    await customerConversation(conversationId, auth.sub);
    await upsertInboxField(conversationId, customerOwnerKey(auth.sub), "hidden_at", new Date());
    return { data: { id: conversationId, hidden: true } };
  });

  app.get("/conversations/:conversationId", async (request) => {
    const auth = requireUser(request);
    const { conversationId } = z.object({ conversationId: uuid }).parse(request.params);
    const c = await customerConversation(conversationId, auth.sub);
    const named = (await pool.query<any>(
      `SELECT c.*, b.public_name AS business_name
         FROM conversations c
         JOIN businesses b ON b.id=c.business_id
        WHERE c.id=$1`,
      [conversationId]
    )).rows[0];
    const presence = await businessPresence(c.business_id);
    const peerTyping = await isPeerTyping(conversationId, auth.sub);
    return {
      data: {
        ...(named ?? c),
        peer_online: presence.online,
        peer_last_seen_at: presence.lastSeenAt,
        peer_typing: peerTyping,
      },
    };
  });

  app.post("/conversations/:conversationId/attachments/presign", async (request, reply) => {
    const auth = requireUser(request);
    const { conversationId } = z.object({ conversationId: uuid }).parse(request.params);
    await customerConversation(conversationId, auth.sub);
    return reply.code(201).send({ data: await presignAttachment(conversationId, auth.sub, attachmentInput.parse(request.body)) });
  });

  app.post("/conversations/:conversationId/report", async (request, reply) => {
    const auth = requireUser(request);
    const { conversationId } = z.object({ conversationId: uuid }).parse(request.params);
    await customerConversation(conversationId, auth.sub);
    const body = z.object({ reason: z.string().min(3).max(100), details: z.string().max(2000).optional() }).parse(request.body);
    const r = await pool.query(
      "INSERT INTO abuse_reports(reporter_id,conversation_id,reason,details) VALUES($1,$2,$3,$4) RETURNING id,status",
      [auth.sub, conversationId, body.reason, body.details ?? null]
    );
    return reply.code(201).send({ data: r.rows[0] });
  });

  app.get("/business/directory", async (request) => {
    const q = z.object({
      businessId: uuid,
      search: z.string().max(100).default(""),
      limit: z.coerce.number().int().min(1).max(50).default(20),
    }).parse(request.query);
    await requireBusinessAccess(pool, request, q.businessId);
    const acting = await pool.query<{ city: string | null; category: string | null }>(
      `SELECT city, category FROM businesses WHERE id=$1`,
      [q.businessId],
    );
    const actingCity = acting.rows[0]?.city ?? null;
    const actingCategory = acting.rows[0]?.category ?? null;
    const search = q.search.trim();
    const result = await pool.query(
      `SELECT b.id,
              b.public_name AS name,
              b.category,
              b.city,
              b.country_region AS "countryRegion",
              b.peer_rating AS "peerRating",
              b.peer_review_count AS "peerReviewCount",
              b.peer_like_count AS "peerLikeCount",
              b.rating,
              b.review_count AS "reviewCount",
              b.like_count AS "likeCount",
              coalesce(b.velocity_7d, 0) AS "velocity7d",
              EXISTS (
                SELECT 1 FROM conversations c
                 WHERE c.kind = 'B2B'
                   AND (
                     (c.business_id = $1 AND c.peer_business_id = b.id)
                     OR (c.business_id = b.id AND c.peer_business_id = $1)
                   )
              ) AS "hadB2bConversation"
         FROM businesses b
        WHERE b.id <> $1
          AND b.status = 'ACTIVE'
          AND ($2 = '' OR b.public_name ILIKE '%'||$2||'%' OR b.legal_name ILIKE '%'||$2||'%')
        ORDER BY b.public_name
        LIMIT $3`,
      [q.businessId, search, Math.min(50, Math.max(q.limit * 2, q.limit))],
    );
    const ranked = sortByScoreDesc(
      result.rows.map((row) => {
        const score = scoreB2bPeer({
          city: row.city,
          category: row.category,
          peerRating: Number(row.peerRating ?? 0),
          peerReviewCount: Number(row.peerReviewCount ?? 0),
          peerLikeCount: Number(row.peerLikeCount ?? 0),
          rating: Number(row.rating ?? 0),
          reviewCount: Number(row.reviewCount ?? 0),
          actingCity,
          actingCategory,
          hadB2bConversation: Boolean(row.hadB2bConversation),
          velocity7d: Number(row.velocity7d ?? 0),
        });
        return {
          id: row.id,
          name: row.name,
          category: row.category,
          city: row.city,
          countryRegion: row.countryRegion,
          peerRating: Number(row.peerRating ?? 0),
          peerReviewCount: Number(row.peerReviewCount ?? 0),
          peerLikeCount: Number(row.peerLikeCount ?? 0),
          rating: Number(row.rating ?? 0),
          reviewCount: Number(row.reviewCount ?? 0),
          likeCount: Number(row.likeCount ?? 0),
          velocity7d: Number(row.velocity7d ?? 0),
          hadB2bConversation: Boolean(row.hadB2bConversation),
          score: Number(score.toFixed(4)),
        };
      }),
    );
    return { data: ranked.slice(0, q.limit) };
  });

  app.get("/business/conversations", async (request) => {
    const auth = requireUser(request);
    await upsertPresence(auth.sub, true);
    const q = z.object({
      businessId: uuid,
      status: z.string().optional(),
      locationId: uuid.optional(),
      unread: z.coerce.boolean().optional(),
      kind: z.enum(["CUSTOMER", "B2B", "ALL"]).default("ALL"),
      archived: z.coerce.boolean().optional().default(false),
    }).parse(request.query);
    await requireBusinessAccess(pool, request, q.businessId, q.locationId);
    const ownerKey = businessOwnerKey(q.businessId);
    const result = await pool.query(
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
              ) AS unread_count,
              inbox.pinned_at,
              inbox.archived_at,
              inbox.hidden_at
         FROM conversations c
         JOIN businesses b ON b.id=c.business_id
         LEFT JOIN businesses pb ON pb.id=c.peer_business_id
         LEFT JOIN users u ON u.id=c.customer_id
         LEFT JOIN conversation_inbox_state inbox
           ON inbox.conversation_id=c.id AND inbox.owner_key=$5
        WHERE (c.business_id=$1 OR c.peer_business_id=$1)
          AND ($2::uuid IS NULL OR c.location_id=$2)
          AND ($3::conversation_status IS NULL OR c.status=$3)
          AND ($4='ALL' OR c.kind=$4)
          AND inbox.hidden_at IS NULL
          AND (($6::boolean = true AND inbox.archived_at IS NOT NULL)
            OR ($6::boolean = false AND inbox.archived_at IS NULL))
        ORDER BY inbox.pinned_at DESC NULLS LAST, c.last_message_at DESC NULLS LAST`,
      [q.businessId, q.locationId ?? null, q.status ?? null, q.kind, ownerKey, q.archived]
    );
    const data = [];
    for (const row of result.rows) {
      let presence = { online: false, lastSeenAt: null as string | null };
      if (row.kind === "CUSTOMER" && row.customer_id) {
        presence = await userPresence(row.customer_id);
      } else if (row.kind === "B2B") {
        const peerId = row.business_id === q.businessId ? row.peer_business_id : row.business_id;
        if (peerId) presence = await businessPresence(peerId);
      }
      data.push({
        ...row,
        last_message: messagePreview(row.last_message),
        peer_online: presence.online,
        peer_last_seen_at: presence.lastSeenAt,
        pinned: Boolean(row.pinned_at),
        archived: Boolean(row.archived_at),
      });
    }
    return { data: q.unread ? data.filter((x: any) => x.unread_count > 0) : data };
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
    await upsertPresence(auth.sub, true);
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
           conversation_id,sender_id,sender_role,sender_business_id,body,client_message_id,encryption_version
         ) VALUES($1,$2,'BUSINESS',$3,$4,$5,1)
         ON CONFLICT(conversation_id,client_message_id)
         DO UPDATE SET client_message_id=excluded.client_message_id
         RETURNING *`,
        [conversation.id, auth.sub, body.businessId, encryptMessageBody(body.message), body.clientMessageId]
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
        deepLink: `/messages?conversationId=${conversation.id}`,
        payload: { conversationId: conversation.id, preview: body.message.slice(0, 120), fromBusinessId: body.businessId },
      });
      return conversation;
    });
    return reply.code(201).send({ data: row });
  });

  app.post("/business/conversations/:conversationId/messages", async (request, reply) => {
    const auth = requireUser(request);
    const { conversationId } = z.object({ conversationId: uuid }).parse(request.params);
    const body = z.object({
      body: z.string().max(4000).default(""),
      clientMessageId: z.string().min(8).max(100),
      attachmentIds: z.array(uuid).max(5).default([]),
      messageType: z.enum(["TEXT", "IMAGE", "VIDEO", "VOICE", "FILE", "LOCATION"]).optional(),
    }).refine((x) => x.body.trim().length > 0 || x.attachmentIds.length > 0).parse(request.body);
    const queryBusinessId = z.object({ businessId: uuid.optional() }).parse(request.query).businessId;
    const c = (await pool.query<any>("SELECT * FROM conversations WHERE id=$1", [conversationId])).rows[0];
    if (!c) throw new ApiError(404, "CONVERSATION_NOT_FOUND", "Conversation was not found.");
    const actingBusinessId = await resolveBusinessConversationAccess(request, c, queryBusinessId);
    if (["CLOSED", "BLOCKED"].includes(c.status)) {
      throw new ApiError(409, "CONVERSATION_NOT_WRITABLE", "Conversation cannot receive messages.");
    }
    await upsertPresence(auth.sub, true);
    await setTyping(conversationId, auth.sub, false);
    const inferredType = body.messageType ?? (body.attachmentIds.length ? "IMAGE" : "TEXT");
    const encryptedBody = encryptMessageBody(body.body);
    const result = await inTransaction(async (client) => {
      const message = await client.query(
        `INSERT INTO messages(
           conversation_id,sender_id,sender_role,sender_business_id,body,client_message_id,attachment_count,message_type,encryption_version
         ) VALUES($1,$2,'BUSINESS',$3,$4,$5,$6,$7,1)
         ON CONFLICT(conversation_id,client_message_id) DO UPDATE SET client_message_id=excluded.client_message_id
         RETURNING *`,
        [conversationId, auth.sub, actingBusinessId, encryptedBody, body.clientMessageId, body.attachmentIds.length, inferredType]
      );
      await attachUploads(client, body.attachmentIds, conversationId, auth.sub, message.rows[0].id);
      if (body.attachmentIds.length && !body.messageType) {
        const mime = (await client.query<{ mime_type: string }>(
          "SELECT mime_type FROM message_attachments WHERE id=$1",
          [body.attachmentIds[0]]
        )).rows[0]?.mime_type;
        await client.query("UPDATE messages SET message_type=$2 WHERE id=$1", [
          message.rows[0].id,
          messageTypeFromMime(mime),
        ]);
      }
      return message;
    });
    if (c.kind === "B2B") {
      const peerId = c.business_id === actingBusinessId ? c.peer_business_id : c.business_id;
      await pool.query("UPDATE conversations SET status='OPEN',last_message_at=now(),updated_at=now() WHERE id=$1", [conversationId]);
      await notifyBusinessMembers(pool, {
        type: "UNREAD_BUSINESS_MESSAGE",
        aggregateType: "CONVERSATION",
        aggregateId: conversationId,
        actorId: auth.sub,
        businessId: peerId,
        deduplicationKeyPrefix: `b2b-message:${result.rows[0].id}`,
        deepLink: `/messages?conversationId=${conversationId}`,
        payload: { conversationId, preview: messagePreview(body.body || "Вложение"), fromBusinessId: actingBusinessId },
      });
    } else {
      await pool.query(
        "UPDATE conversations SET status='AWAITING_CUSTOMER',last_message_at=now(),updated_at=now() WHERE id=$1",
        [conversationId]
      );
      await createNotificationEvent(pool, {
        type: "MESSAGE_RECEIVED",
        aggregateType: "CONVERSATION",
        aggregateId: conversationId,
        recipientId: c.customer_id,
        actorId: auth.sub,
        businessId: c.business_id,
        locationId: c.location_id,
        deduplicationKey: `message:${result.rows[0].id}`,
        deepLink: `/messages/${conversationId}`,
        payload: { conversationId, preview: messagePreview(body.body || "Вложение") },
      });
    }
    return reply.code(201).send({ data: presentMessage(result.rows[0]) });
  });

  app.patch("/business/conversations/:conversationId/messages/:messageId", async (request) => {
    const auth = requireUser(request);
    const { conversationId, messageId } = z.object({ conversationId: uuid, messageId: uuid }).parse(request.params);
    const body = z.object({ body: z.string().min(1).max(4000) }).parse(request.body);
    const c = (await pool.query<any>("SELECT * FROM conversations WHERE id=$1", [conversationId])).rows[0];
    if (!c) throw new ApiError(404, "CONVERSATION_NOT_FOUND", "Conversation was not found.");
    await resolveBusinessConversationAccess(request, c);
    const row = (await pool.query<any>(
      `UPDATE messages
          SET body=$4, edited_at=now(), edit_version=coalesce(edit_version,0)+1, encryption_version=1
        WHERE id=$1 AND conversation_id=$2 AND sender_id=$3 AND deleted_at IS NULL
        RETURNING *`,
      [messageId, conversationId, auth.sub, encryptMessageBody(body.body)]
    )).rows[0];
    if (!row) throw new ApiError(404, "MESSAGE_NOT_FOUND", "Message was not found or cannot be edited.");
    return { data: presentMessage(row) };
  });

  app.delete("/business/conversations/:conversationId/messages/:messageId", async (request) => {
    const auth = requireUser(request);
    const { conversationId, messageId } = z.object({ conversationId: uuid, messageId: uuid }).parse(request.params);
    const c = (await pool.query<any>("SELECT * FROM conversations WHERE id=$1", [conversationId])).rows[0];
    if (!c) throw new ApiError(404, "CONVERSATION_NOT_FOUND", "Conversation was not found.");
    await resolveBusinessConversationAccess(request, c);
    const row = (await pool.query<any>(
      `UPDATE messages
          SET deleted_at=now(), body=$4, attachment_count=0, edited_at=coalesce(edited_at, now())
        WHERE id=$1 AND conversation_id=$2 AND sender_id=$3 AND deleted_at IS NULL
        RETURNING *`,
      [messageId, conversationId, auth.sub, encryptMessageBody("")]
    )).rows[0];
    if (!row) throw new ApiError(404, "MESSAGE_NOT_FOUND", "Message was not found or cannot be deleted.");
    await pool.query("UPDATE message_attachments SET scan_status='REJECTED' WHERE message_id=$1", [messageId]);
    return { data: presentMessage(row) };
  });

  app.post("/business/conversations/:conversationId/assign", async (request) => {
    const { conversationId } = z.object({ conversationId: uuid }).parse(request.params);
    const body = z.object({ staffId: uuid }).parse(request.body);
    const c = (await pool.query<any>("SELECT * FROM conversations WHERE id=$1", [conversationId])).rows[0];
    if (!c) throw new ApiError(404, "CONVERSATION_NOT_FOUND", "Conversation was not found.");
    await resolveBusinessConversationAccess(request, c);
    if (c.kind === "B2B") throw new ApiError(422, "B2B_ASSIGN_UNSUPPORTED", "Assign is only for customer chats.");
    await pool.query("UPDATE conversations SET assigned_staff_id=$2,updated_at=now() WHERE id=$1", [conversationId, body.staffId]);
    return { data: { conversationId, assignedStaffId: body.staffId } };
  });

  app.get("/business/conversations/:conversationId", async (request) => {
    const auth = requireUser(request);
    const { conversationId } = z.object({ conversationId: uuid }).parse(request.params);
    const c = (await pool.query<any>("SELECT * FROM conversations WHERE id=$1", [conversationId])).rows[0];
    if (!c) throw new ApiError(404, "CONVERSATION_NOT_FOUND", "Conversation was not found.");
    await resolveBusinessConversationAccess(request, c);
    await upsertPresence(auth.sub, true);
    let presence = { online: false, lastSeenAt: null as string | null };
    if (c.kind === "CUSTOMER" && c.customer_id) presence = await userPresence(c.customer_id);
    else if (c.kind === "B2B") {
      const acting = await resolveBusinessConversationAccess(request, c);
      const peerId = c.business_id === acting ? c.peer_business_id : c.business_id;
      if (peerId) presence = await businessPresence(peerId);
    }
    const peerTyping = await isPeerTyping(conversationId, auth.sub);
    return {
      data: {
        ...c,
        peer_online: presence.online,
        peer_last_seen_at: presence.lastSeenAt,
        peer_typing: peerTyping,
      },
    };
  });

  app.get("/business/conversations/:conversationId/messages", async (request) => {
    const auth = requireUser(request);
    const { conversationId } = z.object({ conversationId: uuid }).parse(request.params);
    const q = z.object({
      afterSequence: z.coerce.number().int().optional(),
      beforeSequence: z.coerce.number().int().optional(),
      limit: z.coerce.number().int().max(100).default(50),
    }).parse(request.query);
    const c = (await pool.query<any>("SELECT * FROM conversations WHERE id=$1", [conversationId])).rows[0];
    if (!c) throw new ApiError(404, "CONVERSATION_NOT_FOUND", "Conversation was not found.");
    await resolveBusinessConversationAccess(request, c);
    await upsertPresence(auth.sub, true);
    const result = await messageRows(conversationId, q.afterSequence, q.beforeSequence, q.limit);
    const peerTyping = await isPeerTyping(conversationId, auth.sub);
    return {
      data: result.rows,
      meta: {
        nextCursor: result.rows.at(-1)?.sequence_number ?? null,
        peer_typing: peerTyping,
      },
    };
  });

  app.post("/business/conversations/:conversationId/typing", async (request) => {
    const auth = requireUser(request);
    const { conversationId } = z.object({ conversationId: uuid }).parse(request.params);
    const body = z.object({ typing: z.boolean() }).parse(request.body);
    const c = (await pool.query<any>("SELECT * FROM conversations WHERE id=$1", [conversationId])).rows[0];
    if (!c) throw new ApiError(404, "CONVERSATION_NOT_FOUND", "Conversation was not found.");
    await resolveBusinessConversationAccess(request, c);
    await upsertPresence(auth.sub, true);
    await setTyping(conversationId, auth.sub, body.typing);
    return { data: { typing: body.typing } };
  });

  app.post("/business/conversations/:conversationId/read", async (request) => {
    const auth = requireUser(request);
    const { conversationId } = z.object({ conversationId: uuid }).parse(request.params);
    const queryBusinessId = z.object({ businessId: uuid.optional() }).parse(request.query).businessId
      ?? z.object({ businessId: uuid.optional() }).parse(request.body ?? {}).businessId;
    const c = (await pool.query<any>("SELECT * FROM conversations WHERE id=$1", [conversationId])).rows[0];
    if (!c) throw new ApiError(404, "CONVERSATION_NOT_FOUND", "Conversation was not found.");
    const actingBusinessId = await resolveBusinessConversationAccess(request, c, queryBusinessId);
    await upsertPresence(auth.sub, true);
    if (c.kind === "B2B" && c.peer_business_id === actingBusinessId) {
      await markMessagesRead(conversationId, auth.sub, "peer_business_last_read_at");
    } else {
      await markMessagesRead(conversationId, auth.sub, "business_last_read_at");
    }
    return { data: { read: true } };
  });

  app.post("/business/conversations/:conversationId/attachments/presign", async (request, reply) => {
    const auth = requireUser(request);
    const { conversationId } = z.object({ conversationId: uuid }).parse(request.params);
    const c = (await pool.query<any>("SELECT * FROM conversations WHERE id=$1", [conversationId])).rows[0];
    if (!c) throw new ApiError(404, "CONVERSATION_NOT_FOUND", "Conversation was not found.");
    await resolveBusinessConversationAccess(request, c);
    return reply.code(201).send({ data: await presignAttachment(conversationId, auth.sub, attachmentInput.parse(request.body)) });
  });

  app.post("/business/conversations/:conversationId/internal-notes", async (request, reply) => {
    const auth = requireUser(request);
    const { conversationId } = z.object({ conversationId: uuid }).parse(request.params);
    const body = z.object({ body: z.string().min(1).max(4000) }).parse(request.body);
    const c = (await pool.query<any>("SELECT * FROM conversations WHERE id=$1", [conversationId])).rows[0];
    if (!c) throw new ApiError(404, "CONVERSATION_NOT_FOUND", "Conversation was not found.");
    await resolveBusinessConversationAccess(request, c);
    if (c.kind === "B2B") throw new ApiError(422, "B2B_NOTES_UNSUPPORTED", "Internal notes are only for customer chats.");
    const r = await pool.query(
      "INSERT INTO internal_conversation_notes(conversation_id,author_id,body) VALUES($1,$2,$3) RETURNING *",
      [conversationId, auth.sub, body.body]
    );
    return reply.code(201).send({ data: r.rows[0] });
  });

  async function businessInboxMutation(
    request: any,
    field: "pinned_at" | "archived_at" | "hidden_at",
    value: Date | null,
    responseKey: string,
    responseValue: boolean,
  ) {
    const { conversationId } = z.object({ conversationId: uuid }).parse(request.params);
    const businessId = z.object({ businessId: uuid }).parse(request.query).businessId;
    const c = (await pool.query<any>("SELECT * FROM conversations WHERE id=$1", [conversationId])).rows[0];
    if (!c) throw new ApiError(404, "CONVERSATION_NOT_FOUND", "Conversation was not found.");
    await resolveBusinessConversationAccess(request, c, businessId);
    await upsertInboxField(conversationId, businessOwnerKey(businessId), field, value);
    return { data: { id: conversationId, [responseKey]: responseValue } };
  }

  app.post("/business/conversations/:conversationId/pin", async (request) =>
    businessInboxMutation(request, "pinned_at", new Date(), "pinned", true),
  );
  app.delete("/business/conversations/:conversationId/pin", async (request) =>
    businessInboxMutation(request, "pinned_at", null, "pinned", false),
  );
  app.post("/business/conversations/:conversationId/archive", async (request) =>
    businessInboxMutation(request, "archived_at", new Date(), "archived", true),
  );
  app.post("/business/conversations/:conversationId/unarchive", async (request) =>
    businessInboxMutation(request, "archived_at", null, "archived", false),
  );
  app.post("/business/conversations/:conversationId/hide", async (request) =>
    businessInboxMutation(request, "hidden_at", new Date(), "hidden", true),
  );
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

async function customerState(request: any, status: string) {
  const auth = requireUser(request);
  const { conversationId } = z.object({ conversationId: uuid }).parse(request.params);
  await customerConversation(conversationId, auth.sub);
  await pool.query(
    "UPDATE conversations SET status=$2,closed_at=CASE WHEN $2='CLOSED' THEN now() ELSE NULL END,updated_at=now() WHERE id=$1",
    [conversationId, status]
  );
  return { data: { id: conversationId, status } };
}

async function presentMessage(message: any) {
  const deleted = Boolean(message.deleted_at);
  const storedBody = message.body?.toString() ?? "";
  return {
    ...message,
    body: deleted ? "" : decryptMessageBody(storedBody),
    deleted,
    encrypted: isEncryptedBody(storedBody) || Number(message.encryption_version ?? 0) > 0,
    attachments: deleted ? [] : message.attachments ?? [],
  };
}

async function messageRows(conversationId: string, after?: number, before?: number, limit = 50) {
  const result = await pool.query<any>(
    `SELECT m.*,
            coalesce(a.items,'[]'::json) attachments,
            coalesce((
              SELECT json_agg(json_build_object('user_id', r.user_id, 'read_at', r.read_at))
                FROM message_read_receipts r WHERE r.message_id=m.id
            ), '[]'::json) read_by
       FROM messages m
       LEFT JOIN LATERAL (
         SELECT json_agg(json_build_object(
           'id',ma.id,'file_name',ma.file_name,'mime_type',ma.mime_type,
           'size_bytes',ma.size_bytes,'storage_key',ma.storage_key
         )) items FROM message_attachments ma WHERE ma.message_id=m.id AND ma.scan_status<>'REJECTED'
       ) a ON true
      WHERE m.conversation_id=$1
        AND ($2::bigint IS NULL OR m.sequence_number>$2)
        AND ($3::bigint IS NULL OR m.sequence_number<$3)
      ORDER BY m.sequence_number DESC LIMIT $4`,
    [conversationId, after ?? null, before ?? null, limit]
  );
  const rows = [];
  for (const message of result.rows) {
    if (!message.deleted_at) {
      for (const attachment of message.attachments ?? []) {
        attachment.download_url = await createDownload(attachment.storage_key);
        delete attachment.storage_key;
      }
    }
    rows.push(await presentMessage(message));
  }
  return { rows };
}

async function presignAttachment(conversationId: string, userId: string, input: z.infer<typeof attachmentInput>) {
  const upload = await createUpload(input.mimeType, input.sizeBytes, userId);
  const row = await pool.query(
    `INSERT INTO message_attachments(conversation_id,uploader_id,storage_key,file_name,mime_type,size_bytes)
     VALUES($1,$2,$3,$4,$5,$6) RETURNING id`,
    [conversationId, userId, upload.key, input.fileName, input.mimeType, input.sizeBytes]
  );
  return {
    attachmentId: row.rows[0].id,
    uploadUrl: upload.url,
    expiresIn: upload.expiresIn,
    headers: { "content-type": input.mimeType },
  };
}

async function attachUploads(db: any, ids: string[], conversationId: string, userId: string, messageId: string) {
  for (const id of ids) {
    const attachment = (await db.query(
      "SELECT * FROM message_attachments WHERE id=$1 AND conversation_id=$2 AND uploader_id=$3 AND message_id IS NULL FOR UPDATE",
      [id, conversationId, userId]
    )).rows[0];
    if (!attachment) throw new ApiError(422, "INVALID_ATTACHMENT", "Attachment is unavailable.");
    const head = await verifyUpload(attachment.storage_key);
    if (
      !head.ContentLength ||
      head.ContentLength > MAX_ATTACHMENT_BYTES ||
      Math.abs(head.ContentLength - Number(attachment.size_bytes)) > 1024
    ) {
      throw new ApiError(422, "INVALID_ATTACHMENT", "Attachment upload did not pass validation.");
    }
    await db.query("UPDATE message_attachments SET message_id=$2,scan_status='PENDING' WHERE id=$1", [id, messageId]);
  }
}
