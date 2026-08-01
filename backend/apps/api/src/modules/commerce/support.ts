import type pg from "pg";
import type { FastifyRequest } from "fastify";
import { ApiError } from "../../lib/errors.js";
import { requireUser } from "../../plugins/auth.js";

export type Queryable = Pick<pg.Pool | pg.PoolClient, "query">;
export {rolePermissions,type BusinessPermission,type BusinessRole} from "./permissions.js";
import {rolePermissions,type BusinessPermission,type BusinessRole} from "./permissions.js";

export async function requireBusinessAccess(
  db: Queryable,
  request: FastifyRequest,
  businessId: string,
  locationId?: string
) {
  const auth = requireUser(request);
  const result = await db.query<{ business_role: BusinessRole }>(
    `SELECT bm.business_role
      FROM business_memberships bm
      WHERE bm.business_id=$1 AND bm.user_id=$2 AND bm.status='active'
        AND ($3::uuid IS NULL OR bm.business_role<>'staff' OR EXISTS (
          SELECT 1 FROM staff_members sm
           WHERE sm.business_id=bm.business_id AND sm.user_id=bm.user_id
             AND (sm.location_id IS NULL OR sm.location_id=$3)
        ))
      LIMIT 1`,
    [businessId, auth.sub, locationId ?? null]
  );
  if (!result.rowCount) {
    throw new ApiError(403, "BUSINESS_SCOPE_REQUIRED", "You cannot access this business or location.");
  }
  return { ...auth, businessRole: result.rows[0]!.business_role };
}

export async function requireBusinessRole(
  db: Queryable, request: FastifyRequest, businessId: string, roles: BusinessRole[]
) {
  const membership = await requireBusinessAccess(db, request, businessId);
  if (!roles.includes(membership.businessRole)) {
    throw new ApiError(403, "BUSINESS_PERMISSION_REQUIRED", "Your business role does not allow this action.");
  }
  return membership;
}

export async function requireBusinessPermission(
  db: Queryable, request: FastifyRequest, businessId: string,
  permission: BusinessPermission
) {
  const membership = await requireBusinessAccess(db, request, businessId);
  if (!rolePermissions[membership.businessRole].has(permission)) {
    throw new ApiError(403, "BUSINESS_PERMISSION_REQUIRED", "This business permission is required.");
  }
  return membership;
}

export async function actorHasBusinessPermission(
  db: Queryable,
  userId: string,
  businessId: string,
  permission: BusinessPermission,
): Promise<boolean> {
  const result = await db.query<{ business_role: BusinessRole }>(
    `SELECT bm.business_role
       FROM business_memberships bm
      WHERE bm.business_id=$1 AND bm.user_id=$2 AND bm.status='active'
      LIMIT 1`,
    [businessId, userId],
  );
  const role = result.rows[0]?.business_role;
  if (!role) return false;
  return rolePermissions[role].has(permission);
}

const notificationCopy: Record<string, { title: string; body: string }> = {
  BOOKING_CREATED: { title: "Заявка отправлена", body: "Бронирование создано и ожидает подтверждения." },
  BOOKING_CONFIRMED: { title: "Бронирование подтверждено", body: "Бизнес подтвердил ваше бронирование." },
  BOOKING_CHECKED_IN: { title: "Вы отмечены", body: "Бизнес отметил ваше прибытие." },
  BOOKING_CANCELLED_BY_CUSTOMER: { title: "Бронирование отменено", body: "Отмена бронирования сохранена." },
  BOOKING_RESCHEDULED: { title: "Время изменено", body: "Бронирование перенесено на новое время." },
  MESSAGE_RECEIVED: { title: "Новое сообщение", body: "Вам ответили в чате с бизнесом." },
  UNREAD_CUSTOMER_MESSAGE: { title: "Новое сообщение", body: "Клиент написал в чат." },
  UNREAD_BUSINESS_MESSAGE: { title: "Сообщение от бизнеса", body: "Вам написал другой бизнес." },
  COUPON_CLAIMED: { title: "Купон сохранён", body: "Купон добавлен в ваш кошелёк." },
  COUPON_REDEEMED: { title: "Купон использован", body: "Купон погашен при визите." },
};

export async function createNotificationEvent(
  db: Queryable,
  input: {
    type: string; aggregateType: string; aggregateId: string; recipientId: string;
    actorId?: string; businessId?: string; locationId?: string; payload?: Record<string, unknown>;
    deduplicationKey: string; deepLink?: string;
  }
) {
  const copy = notificationCopy[input.type] ?? { title: "Ateno", body: "У вас новое событие." };
  const preview = typeof input.payload?.preview === "string" ? input.payload.preview.trim() : "";
  const bodyText = preview || copy.body;
  const event = await db.query<{ id: string }>(
    `INSERT INTO notification_events(
       event_type,aggregate_type,aggregate_id,actor_id,recipient_id,payload_json,deduplication_key
     ) VALUES($1,$2,$3,$4,$5,$6,$7)
     ON CONFLICT(deduplication_key) DO UPDATE SET deduplication_key=excluded.deduplication_key
     RETURNING id`,
    [input.type, input.aggregateType, input.aggregateId, input.actorId ?? null,
      input.recipientId, input.payload ?? {}, input.deduplicationKey]
  );
  await db.query(
    `INSERT INTO notifications(
       recipient_user_id,recipient_role,business_id,location_id,type,localization_key,
       template_variables,title,body,data_json,deduplication_key
     ) SELECT $1,u.role,$2,$3,$4,$5,$6,$7,$8,$9,$10 FROM users u WHERE u.id=$1
     ON CONFLICT(deduplication_key) DO NOTHING`,
    [input.recipientId, input.businessId ?? null, input.locationId ?? null, input.type,
      `notifications.${input.type.toLowerCase()}`, input.payload ?? {}, copy.title, bodyText,
      { ...(input.payload ?? {}), deepLink: input.deepLink }, `notification:${input.deduplicationKey}`]
  );
  return event.rows[0]!.id;
}

export async function notifyBusinessMembers(
  db: Queryable,
  input: {
    type: string; aggregateType: string; aggregateId: string;
    actorId?: string; businessId: string; locationId?: string;
    payload?: Record<string, unknown>; deduplicationKeyPrefix: string; deepLink?: string;
  }
) {
  const members = await db.query<{ user_id: string }>(
    `SELECT user_id FROM business_memberships
      WHERE business_id=$1 AND status='active' AND user_id IS DISTINCT FROM $2`,
    [input.businessId, input.actorId ?? null]
  );
  for (const member of members.rows) {
    await createNotificationEvent(db, {
      type: input.type,
      aggregateType: input.aggregateType,
      aggregateId: input.aggregateId,
      recipientId: member.user_id,
      actorId: input.actorId,
      businessId: input.businessId,
      locationId: input.locationId,
      payload: input.payload,
      deduplicationKey: `${input.deduplicationKeyPrefix}:${member.user_id}`,
      deepLink: input.deepLink,
    });
  }
}
