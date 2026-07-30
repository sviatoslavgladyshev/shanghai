import type { FastifyInstance, FastifyRequest } from "fastify";
import { z } from "zod";
import { inTransaction, pool } from "../../database/pool.js";
import { ApiError } from "../../lib/errors.js";
import { deliveryErrorMetadata } from "../../mail/email-service.js";
import { requireUser } from "../../plugins/auth.js";
import {CognitoIdentityProviderClient,GetUserCommand,ListUsersCommand} from "@aws-sdk/client-cognito-identity-provider";
import {config} from "../../config.js";
import {createHash,randomBytes} from "node:crypto";
import {teamInvitationMailer} from "../business-management/invitation-mailer.js";
import {platformAdminInvitationMailer} from "./invitation-mailer.js";

import {platformAdminPermissions,type AdminRole} from "./permissions.js";
type AdminContext = { sub: string; role: AdminRole };
const uuid = z.string().uuid();
const platformAdminRole = z.enum(["super_admin", "support", "reviewer"]);
type PlatformAdminInvitationStatus = "pending" | "accepted" | "revoked" | "expired";

const cognito=new CognitoIdentityProviderClient({region:config.S3_REGION});

async function requirePlatformAdmin(
  request: FastifyRequest,
  permission: string = "read"
): Promise<AdminContext> {
  const auth = requireUser(request);
  const result = await pool.query<{ user_sub: string; role: AdminRole }>(
    `SELECT user_sub,role FROM platform_admins
      WHERE user_sub=$1 AND status='active'`,
    [auth.sub]
  );
  const admin = result.rows[0];
  if (!admin || !platformAdminPermissions[admin.role].has(permission)) {
    throw new ApiError(403, "PLATFORM_ADMIN_REQUIRED", "Active platform administrator access is required.");
  }
  return { sub: admin.user_sub, role: admin.role };
}

async function requireSuperAdmin(request: FastifyRequest): Promise<AdminContext> {
  return requirePlatformAdmin(request, "platform_admin.manage");
}

function normalizeEmail(value: string): string {
  return value.trim().toLowerCase();
}

function tokenHash(token: string): string {
  return createHash("sha512").update(token).digest("hex");
}

function nowIsoTimestamp(value: Date): string {
  return value.toISOString();
}

function invitationStatus(status: string, expiresAt: Date): PlatformAdminInvitationStatus {
  if (status === "pending" && expiresAt.getTime() <= Date.now()) return "expired";
  if (status === "accepted" || status === "revoked" || status === "expired") return status;
  return "pending";
}

function invitationDeliveryApiError(code: string, fallbackMessage: string): ApiError {
  if (code === "SES_SANDBOX_RECIPIENT_NOT_VERIFIED") {
    return new ApiError(
      422,
      "SES_SANDBOX_RECIPIENT_NOT_VERIFIED",
      "This email address cannot receive invitations right now. Ask the recipient to confirm their email, or contact support."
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

async function authenticatedEmail(request: FastifyRequest): Promise<string> {
  const header = request.headers.authorization;
  if (!header?.startsWith("Bearer ")) {
    throw new ApiError(401, "AUTH_REQUIRED", "Authentication is required.");
  }
  const response = await cognito.send(new GetUserCommand({ AccessToken: header.slice(7) }));
  const email = response.UserAttributes?.find(attribute => attribute.Name === "email")?.Value;
  if (!email) {
    throw new ApiError(422, "COGNITO_EMAIL_REQUIRED", "A verified email address is required.");
  }
  return normalizeEmail(email);
}

async function adminAudit(input: {
  actor: string; action: string; requestId: string; reason?: string;
  businessId?: string; target?: string; metadata?: Record<string, unknown>;
}) {
  await pool.query(
    `INSERT INTO platform_audit_events(
       actor_sub,actor_type,business_id,target_user_sub,action,reason,metadata,request_id
     ) VALUES($1,'platform_admin',$2,$3,$4,$5,$6,$7)`,
    [input.actor,input.businessId??null,input.target??null,input.action,
      input.reason??null,input.metadata??{},input.requestId]
  );
}

export async function platformAdminRoutes(app: FastifyInstance) {
  app.get("/platform-admin/me", async request => {
    const admin = await requirePlatformAdmin(request);
    return { data: admin };
  });

  app.get("/platform-admin/overview", async request => {
    await requirePlatformAdmin(request);
    const result = await pool.query(
      `SELECT
        (SELECT count(*)::int FROM users) AS users,
        (SELECT count(*)::int FROM businesses) AS businesses,
        (SELECT count(*)::int FROM business_memberships WHERE status='active') AS memberships,
        (SELECT count(*)::int FROM business_invitations WHERE status='pending') AS "pendingInvitations",
        (SELECT count(*)::int FROM bookings WHERE deleted_at IS NULL) AS bookings,
        (SELECT count(*)::int FROM conversations) AS conversations,
        (SELECT count(*)::int FROM coupons WHERE deleted_at IS NULL) AS coupons,
        (SELECT count(*)::int FROM business_catalogs WHERE status='PUBLISHED') AS "publishedCatalogs"`
    );
    return { data: result.rows[0] };
  });

  app.get("/platform-admin/users", async request => {
    await requirePlatformAdmin(request);
    const { query = "" } = z.object({query:z.string().trim().max(200).optional()}).parse(request.query);
    const result = await pool.query(
      `SELECT u.id AS sub,u.email,u.display_name AS "displayName",u.status,u.created_at AS "createdAt",
        coalesce(json_agg(json_build_object(
          'businessId',b.id,'businessName',b.public_name,'role',bm.business_role,'status',bm.status
        )) FILTER (WHERE b.id IS NOT NULL),'[]') AS memberships
       FROM users u
       LEFT JOIN business_memberships bm ON bm.user_id=u.id
       LEFT JOIN businesses b ON b.id=bm.business_id
       WHERE $1='' OR u.email ILIKE '%'||$1||'%' OR u.id::text=$1
       GROUP BY u.id ORDER BY u.created_at DESC LIMIT 100`,
      [query]
    );
    return { data: result.rows };
  });

  app.get("/platform-admin/users/:userSub",async request=>{
    await requirePlatformAdmin(request);const {userSub}=z.object({userSub:uuid}).parse(request.params);
    const user=(await pool.query(`SELECT id AS sub,email,display_name AS "displayName",status,
      preferred_language AS "preferredLanguage",email_verified_at AS "emailVerifiedAt",
      last_login_at AS "lastLoginAt",created_at AS "createdAt" FROM users WHERE id=$1`,[userSub])).rows[0];
    if(!user)throw new ApiError(404,"USER_NOT_FOUND","User was not found.");
    const [memberships,bookings]=await Promise.all([
      pool.query(`SELECT bm.business_id AS "businessId",b.public_name AS "businessName",
        bm.business_role AS role,bm.status FROM business_memberships bm JOIN businesses b
        ON b.id=bm.business_id WHERE bm.user_id=$1`,[userSub]),
      pool.query(`SELECT count(*)::int AS total,max(starts_at) AS "lastBookingAt"
        FROM bookings WHERE customer_id=$1`,[userSub])
    ]);
    return {data:{user,memberships:memberships.rows,customerActivity:bookings.rows[0]}};
  });

  app.patch("/platform-admin/users/:userSub/status",async request=>{
    const admin=await requirePlatformAdmin(request,"client.status");
    const {userSub}=z.object({userSub:uuid}).parse(request.params);
    const body=z.object({status:z.enum(["ACTIVE","SUSPENDED"]),
      confirmation:z.string(),reason:z.string().trim().min(5).max(500)}).parse(request.body);
    if(body.confirmation!==userSub)throw new ApiError(400,"CONFIRMATION_MISMATCH","Type the user sub to confirm.");
    if(userSub===admin.sub&&body.status==="SUSPENDED")throw new ApiError(409,"SELF_SUSPENSION_FORBIDDEN","You cannot suspend your own administrator identity.");
    const previous=(await pool.query("SELECT status FROM users WHERE id=$1",[userSub])).rows[0];
    if(!previous)throw new ApiError(404,"USER_NOT_FOUND","User was not found.");
    const user=(await pool.query("UPDATE users SET status=$2,updated_at=now() WHERE id=$1 RETURNING id AS sub,status",
      [userSub,body.status])).rows[0];
    await pool.query(`INSERT INTO platform_audit_events(actor_sub,actor_type,actor_role,
      target_user_sub,action,reason,previous_state,new_state,request_id)
      VALUES($1,'platform_admin',$2,$3,'admin.client_status_changed',$4,$5,$6,$7)`,
      [admin.sub,admin.role,userSub,body.reason,previous,user,request.id]);
    return {data:user};
  });

  app.get("/platform-admin/businesses", async request => {
    await requirePlatformAdmin(request);
    const { query = "" } = z.object({query:z.string().trim().max(200).optional()}).parse(request.query);
    const result = await pool.query(
      `SELECT b.id,b.public_name AS name,b.status,b.verification_state AS "verificationState",
              b.created_at AS "createdAt",
              count(bm.user_id) FILTER(WHERE bm.status='active')::int AS members
       FROM businesses b LEFT JOIN business_memberships bm ON bm.business_id=b.id
       WHERE $1='' OR b.public_name ILIKE '%'||$1||'%' OR b.id::text=$1
       GROUP BY b.id ORDER BY b.created_at DESC LIMIT 100`,[query]
    );
    return { data: result.rows };
  });

  app.get("/platform-admin/businesses/:businessId", async request => {
    await requirePlatformAdmin(request);
    const {businessId}=z.object({businessId:uuid}).parse(request.params);
    const business=(await pool.query(
      `SELECT id,legal_name AS "legalName",public_name AS name,status,
              verification_state AS "verificationState",
              claim_status AS "claimStatus",
              category,country_region AS "countryRegion",
              city,address,contact_email AS "contactEmail",phone,timezone,description,
              created_at AS "createdAt" FROM businesses WHERE id=$1`,[businessId]
    )).rows[0];
    if(!business) throw new ApiError(404,"BUSINESS_NOT_FOUND","Business was not found.");
    const [members,invitations,audit,activity]=await Promise.all([
      pool.query(`SELECT u.id AS "userSub",u.email,u.display_name AS "displayName",
        bm.business_role AS role,bm.status FROM business_memberships bm
        JOIN users u ON u.id=bm.user_id WHERE bm.business_id=$1 ORDER BY bm.created_at`,[businessId]),
      pool.query(`SELECT id,email_normalized AS email,role,status,expires_at AS "expiresAt"
        FROM business_invitations WHERE business_id=$1 ORDER BY created_at DESC`,[businessId]),
      pool.query(`SELECT id,actor_sub AS "actorSub",actor_type AS "actorType",action,reason,
        metadata,created_at AS "createdAt" FROM platform_audit_events
        WHERE business_id=$1 ORDER BY created_at DESC LIMIT 100`,[businessId]),
      pool.query(
        `SELECT
          (SELECT count(*)::int FROM bookings WHERE business_id=$1 AND deleted_at IS NULL) AS bookings,
          (SELECT count(*)::int FROM conversations WHERE business_id=$1) AS conversations,
          (SELECT count(*)::int FROM coupons WHERE business_id=$1 AND deleted_at IS NULL) AS coupons,
          (SELECT count(*)::int FROM services WHERE business_id=$1 AND deleted_at IS NULL) AS services,
          (SELECT count(*)::int FROM business_catalogs WHERE business_id=$1) AS catalogs`,
        [businessId],
      ),
    ]);
    return {data:{business,members:members.rows,invitations:invitations.rows,audit:audit.rows,activity:activity.rows[0]}};
  });

  app.patch(
    "/platform-admin/businesses/:businessId/verification",
    async request => {
      const admin = await requirePlatformAdmin(
        request,
        "business.verification.write",
      );
      const { businessId } = z
        .object({ businessId: uuid })
        .parse(request.params);
      const body = z
        .object({
          decision: z.enum(["approved", "rejected"]),
          reason: z.string().trim().min(0).max(500).optional(),
        })
        .strict()
        .parse(request.body);

      const verificationState =
        body.decision === "approved" ? "APPROVED" : "REJECTED";
      const claimStatus = body.decision === "approved" ? "verified" : "rejected";

      const updated = await pool.query(
        `UPDATE businesses SET
            verification_state=$2,
            claim_status=$3,
            updated_at=now()
          WHERE id=$1
          RETURNING
            id,
            verification_state AS "verificationState",
            claim_status AS "claimStatus"`,
        [businessId, verificationState, claimStatus],
      );

      if (!updated.rows[0]) {
        throw new ApiError(404, "BUSINESS_NOT_FOUND", "Business was not found.");
      }

      await adminAudit({
        actor: admin.sub,
        action: "business.verification_updated",
        businessId,
        requestId: request.id,
        reason: body.reason,
        metadata: { decision: body.decision },
      });

      return { data: updated.rows[0] };
    },
  );

  app.get("/platform-admin/audit", async request => {
    await requirePlatformAdmin(request);
    const result=await pool.query(
      `SELECT id,actor_sub AS "actorSub",actor_type AS "actorType",business_id AS "businessId",
       target_user_sub AS "targetUserSub",action,reason,metadata,request_id AS "requestId",
       created_at AS "createdAt" FROM platform_audit_events ORDER BY created_at DESC LIMIT 250`
    );
    return {data:result.rows};
  });

  app.get("/platform-admin/invitations",async request=>{
    await requirePlatformAdmin(request);
    const result=await pool.query(`SELECT i.id,i.email_normalized AS email,i.role,
      CASE WHEN i.status='pending' AND i.expires_at<=now() THEN 'expired' ELSE i.status END AS status,
      i.delivery_status AS "deliveryStatus",
      i.delivery_error_code AS "deliveryErrorCode",
      i.delivery_error_category AS "deliveryErrorCategory",
      i.provider_message_id AS "providerMessageId",
      i.expires_at AS "expiresAt",i.created_at AS "createdAt",i.updated_at AS "updatedAt",
      i.accepted_at AS "acceptedAt",i.revoked_at AS "revokedAt",
      i.invited_by_sub AS "invitedBySub",inviter.email AS "invitedByEmail",
      i.accepted_by_sub AS "acceptedBySub",accepter.email AS "acceptedByEmail"
      FROM platform_admin_invitations i
      JOIN users inviter ON inviter.id=i.invited_by_sub
      LEFT JOIN users accepter ON accepter.id=i.accepted_by_sub
      ORDER BY i.created_at DESC LIMIT 250`);
    return {data:result.rows};
  });

  app.get("/platform-admin/administrators", async request => {
    await requirePlatformAdmin(request);
    const result = await pool.query(`SELECT p.user_sub AS sub,u.email,
      u.display_name AS "displayName",p.role,p.status,p.created_at AS "createdAt",
      p.updated_at AS "updatedAt" FROM platform_admins p
      JOIN users u ON u.id=p.user_sub ORDER BY p.created_at ASC`);
    return { data: result.rows };
  });

  app.post("/platform-admin/invitations", async (request, reply) => {
    const admin = await requireSuperAdmin(request);
    const body = z.object({
      email: z.string().email(),
      role: platformAdminRole,
      reason: z.string().trim().min(5).max(500)
    }).parse(request.body);

    const email = normalizeEmail(body.email);
    const existing = await pool.query<{ last_created_at: Date | null }>(
      `SELECT max(created_at) AS last_created_at FROM platform_admin_invitations
       WHERE invited_by_sub=$1 AND email_normalized=$2`,
      [admin.sub, email]
    );
    const lastCreatedAt = existing.rows[0]?.last_created_at;
    if (lastCreatedAt && Date.now() - new Date(lastCreatedAt).getTime() < 60_000) {
      throw new ApiError(429, "INVITATION_CREATE_COOLDOWN", "Wait one minute before inviting this email again.");
    }

    const token = randomBytes(32).toString("base64url");
    const hash = tokenHash(token);
    const expiresAt = new Date(Date.now() + config.PLATFORM_ADMIN_INVITATION_TTL_HOURS * 3_600_000);
    const invitation = await inTransaction(async client => {
      await client.query(`UPDATE platform_admin_invitations
        SET status='revoked',revoked_at=now(),updated_at=now(),token_hash=encode(gen_random_bytes(32),'hex')
        WHERE email_normalized=$1 AND status='pending'`, [email]);
      const created = (await client.query(`INSERT INTO platform_admin_invitations(
        email_normalized,role,token_hash,status,expires_at,invited_by_sub,last_sent_at
      ) VALUES($1,$2,$3,'pending',$4,$5,now())
      RETURNING id,email_normalized AS email,role,status,expires_at AS "expiresAt",created_at AS "createdAt"`,
      [email, body.role, hash, expiresAt, admin.sub])).rows[0]!;
      await client.query(`INSERT INTO platform_audit_events(actor_sub,actor_type,actor_role,
        target_email,action,reason,metadata,request_id)
        VALUES($1,'platform_admin',$2,$3,'platform_admin.invitation_created',$4,$5,$6)`,
      [admin.sub, admin.role, email, body.reason,
        { invitationId: created.id, role: body.role, expiresAt: nowIsoTimestamp(expiresAt) }, request.id]);
      return created;
    });

    let deliveryStatus: "sent" | "logged" | "disabled" = "logged";
    let providerMessageId: string | null = null;
    try {
      const delivery = await platformAdminInvitationMailer.send({
        to: invitation.email,
        inviterEmail: request.auth?.username,
        role: invitation.role,
        expiresAt,
        acceptanceUrl: `${config.PLATFORM_ADMIN_PORTAL_URL}/invite/platform-admin?token=${encodeURIComponent(token)}`
      });
      deliveryStatus = delivery.status;
      providerMessageId = delivery.providerMessageId;
      await pool.query(`UPDATE platform_admin_invitations
        SET delivery_status=$2,delivery_error_code=NULL,delivery_error_category=NULL,
            provider_message_id=$3,send_attempt_count=send_attempt_count+1,updated_at=now()
        WHERE id=$1`, [invitation.id, delivery.status, delivery.providerMessageId]);
    } catch (error) {
      const metadata = deliveryErrorMetadata(error);
      await pool.query(`UPDATE platform_admin_invitations
        SET delivery_status='failed',delivery_error_code=$2,delivery_error_category=$3,
            provider_message_id=NULL,send_attempt_count=send_attempt_count+1,updated_at=now()
        WHERE id=$1`, [invitation.id, metadata.code, metadata.category]);
      throw invitationDeliveryApiError(
        metadata.code,
        `Invitation created but email delivery failed (${metadata.code}).`
      );
    }

    return reply.code(201).send({
      data: {
        ...invitation,
        deliveryStatus,
        providerMessageId
      }
    });
  });

  app.post("/platform-admin/invitations/accept", async request => {
    const auth = requireUser(request);
    const body = z.object({ token: z.string().min(32).max(200) }).parse(request.body);
    const email = await authenticatedEmail(request);
    const hash = tokenHash(body.token);
    const accepted = await inTransaction(async client => {
      const invitation = (await client.query<{
        id: string;
        email_normalized: string;
        role: AdminRole;
        status: string;
        expires_at: Date;
        invited_by_sub: string;
      }>(`SELECT id,email_normalized,role,status,expires_at,invited_by_sub
          FROM platform_admin_invitations
          WHERE token_hash=$1
          FOR UPDATE`, [hash])).rows[0];
      if (!invitation) {
        throw new ApiError(404, "INVITATION_NOT_FOUND", "Invitation was not found.");
      }
      const state = invitationStatus(invitation.status, new Date(invitation.expires_at));
      if (state !== "pending") {
        throw new ApiError(410, "INVITATION_UNAVAILABLE", "Invitation is expired, revoked, or already accepted.");
      }
      if (normalizeEmail(invitation.email_normalized) !== email) {
        throw new ApiError(403, "INVITATION_EMAIL_MISMATCH", "Sign in with the invited email.");
      }

      await client.query(`INSERT INTO users(id,email,display_name,status,email_verified_at,last_login_at)
        VALUES($1,$2,$3,'ACTIVE',now(),now())
        ON CONFLICT(id) DO UPDATE SET email=excluded.email,last_login_at=now(),status='ACTIVE'`,
      [auth.sub, email, auth.username]);
      const adminRow = (await client.query(`INSERT INTO platform_admins(user_sub,role,status,created_by_sub)
        VALUES($1,$2,'active',$3)
        ON CONFLICT(user_sub) DO UPDATE SET role=excluded.role,status='active',updated_at=now()
        RETURNING user_sub AS sub,role,status`, [auth.sub, invitation.role, invitation.invited_by_sub])).rows[0]!;
      await client.query(`UPDATE platform_admin_invitations
        SET status='accepted',accepted_by_sub=$2,accepted_at=now(),updated_at=now(),
            token_hash=encode(gen_random_bytes(32),'hex')
        WHERE id=$1`, [invitation.id, auth.sub]);
      await client.query(`INSERT INTO platform_audit_events(actor_sub,actor_type,actor_role,
        target_user_sub,target_email,action,metadata,request_id)
        VALUES($1,'platform_admin',$2,$3,$4,'platform_admin.invitation_accepted',$5,$6)`,
      [auth.sub, invitation.role, auth.sub, email,
        { invitationId: invitation.id, assignedRole: invitation.role }, request.id]);
      return adminRow;
    });
    return { data: accepted };
  });

  app.post("/platform-admin/invitations/:invitationId/resend",async request=>{
    const admin=await requireSuperAdmin(request);
    const {invitationId}=z.object({invitationId:uuid}).parse(request.params);
    const body=z.object({reason:z.string().trim().min(5).max(500)}).parse(request.body);
    const token=randomBytes(32).toString("base64url");
    const hash=tokenHash(token);
    const expiresAt = new Date(Date.now() + config.PLATFORM_ADMIN_INVITATION_TTL_HOURS * 3_600_000);
    const invitation = await inTransaction(async client => {
      const current = (await client.query<{
        id: string;
        email_normalized: string;
        role: AdminRole;
        status: string;
        expires_at: Date;
        last_sent_at: Date | null;
      }>(`SELECT id,email_normalized,role,status,expires_at,last_sent_at
          FROM platform_admin_invitations WHERE id=$1 FOR UPDATE`, [invitationId])).rows[0];
      if (!current) {
        throw new ApiError(404, "INVITATION_NOT_FOUND", "Invitation was not found.");
      }
      const state = invitationStatus(current.status, new Date(current.expires_at));
      if (state !== "pending") {
        throw new ApiError(410, "INVITATION_UNAVAILABLE", "Only a pending invitation can be resent.");
      }
      if (current.last_sent_at && Date.now() - new Date(current.last_sent_at).getTime() < 60_000) {
        throw new ApiError(429, "INVITATION_RESEND_COOLDOWN", "Wait one minute before resending.");
      }
      const updated = (await client.query(`UPDATE platform_admin_invitations
        SET token_hash=$2,expires_at=$3,last_sent_at=now(),updated_at=now()
        WHERE id=$1
        RETURNING id,email_normalized AS email,role,status,expires_at AS "expiresAt"`,
      [invitationId, hash, expiresAt])).rows[0]!;
      await client.query(`INSERT INTO platform_audit_events(actor_sub,actor_type,actor_role,
        target_email,action,reason,metadata,request_id)
        VALUES($1,'platform_admin',$2,$3,'platform_admin.invitation_resent',$4,$5,$6)`,
      [admin.sub, admin.role, updated.email, body.reason,
        { invitationId, role: updated.role, expiresAt: nowIsoTimestamp(expiresAt) }, request.id]);
      return updated;
    });
    let deliveryStatus: "sent" | "logged" | "disabled" = "logged";
    let providerMessageId: string | null = null;
    try {
      const delivery = await platformAdminInvitationMailer.send({
        to: invitation.email,
        inviterEmail: request.auth?.username,
        role: invitation.role,
        expiresAt,
        acceptanceUrl: `${config.PLATFORM_ADMIN_PORTAL_URL}/invite/platform-admin?token=${encodeURIComponent(token)}`
      });
      deliveryStatus = delivery.status;
      providerMessageId = delivery.providerMessageId;
      await pool.query(`UPDATE platform_admin_invitations
        SET delivery_status=$2,delivery_error_code=NULL,delivery_error_category=NULL,
            provider_message_id=$3,send_attempt_count=send_attempt_count+1,updated_at=now()
        WHERE id=$1`, [invitationId, delivery.status, delivery.providerMessageId]);
    } catch (error) {
      const metadata = deliveryErrorMetadata(error);
      await pool.query(`UPDATE platform_admin_invitations
        SET delivery_status='failed',delivery_error_code=$2,delivery_error_category=$3,
            provider_message_id=NULL,send_attempt_count=send_attempt_count+1,updated_at=now()
        WHERE id=$1`, [invitationId, metadata.code, metadata.category]);
      throw invitationDeliveryApiError(
        metadata.code,
        "Invitation token rotated but email delivery failed."
      );
    }
    return {data:{id:invitationId,status:"pending",deliveryStatus,providerMessageId}};
  });

  app.post("/platform-admin/invitations/:invitationId/revoke", async request => {
    const admin = await requireSuperAdmin(request);
    const {invitationId}=z.object({invitationId:uuid}).parse(request.params);
    const {reason}=z.object({reason:z.string().trim().min(5).max(500)}).parse(request.body);
    const invitation = (await pool.query(`UPDATE platform_admin_invitations
      SET status='revoked',revoked_at=now(),updated_at=now(),token_hash=encode(gen_random_bytes(32),'hex')
      WHERE id=$1 AND status='pending' RETURNING email_normalized AS email`, [invitationId])).rows[0];
    if(!invitation) {
      throw new ApiError(404, "INVITATION_NOT_FOUND", "Pending invitation was not found.");
    }
    await pool.query(`INSERT INTO platform_audit_events(actor_sub,actor_type,actor_role,
      target_email,action,reason,metadata,request_id)
      VALUES($1,'platform_admin',$2,$3,'platform_admin.invitation_revoked',$4,$5,$6)`,
    [admin.sub, admin.role, invitation.email, reason, { invitationId }, request.id]);
    return {data:{id:invitationId,status:"revoked"}};
  });

  app.patch("/platform-admin/administrators/:userSub/role", async request => {
    const admin = await requireSuperAdmin(request);
    const {userSub}=z.object({userSub:uuid}).parse(request.params);
    const body = z.object({
      role: platformAdminRole,
      reason: z.string().trim().min(5).max(500)
    }).parse(request.body);
    const current = (await pool.query<{ role: AdminRole; status: string }>(
      `SELECT role,status FROM platform_admins WHERE user_sub=$1`, [userSub]
    )).rows[0];
    if (!current) {
      throw new ApiError(404, "PLATFORM_ADMIN_NOT_FOUND", "Platform administrator was not found.");
    }
    if (current.role === "super_admin" && current.status === "active" && body.role !== "super_admin") {
      const count = (await pool.query<{ total: number }>(
        `SELECT count(*)::int AS total FROM platform_admins
         WHERE role='super_admin' AND status='active'`
      )).rows[0]!.total;
      if (count <= 1) {
        throw new ApiError(409, "LAST_SUPER_ADMIN_REQUIRED", "At least one active super admin is required.");
      }
    }
    const changed = (await pool.query(`UPDATE platform_admins
      SET role=$2,updated_at=now() WHERE user_sub=$1
      RETURNING user_sub AS sub,role,status`, [userSub, body.role])).rows[0]!;
    await pool.query(`INSERT INTO platform_audit_events(actor_sub,actor_type,actor_role,target_user_sub,
      action,reason,previous_state,new_state,request_id)
      VALUES($1,'platform_admin',$2,$3,'platform_admin.role_changed',$4,$5,$6,$7)`,
    [admin.sub, admin.role, userSub, body.reason, current, changed, request.id]);
    return { data: changed };
  });

  app.delete("/platform-admin/administrators/:userSub", async (request, reply) => {
    const admin = await requireSuperAdmin(request);
    const {userSub}=z.object({userSub:uuid}).parse(request.params);
    const {reason}=z.object({reason:z.string().trim().min(5).max(500)}).parse(request.body);
    if (userSub === admin.sub) {
      throw new ApiError(409, "SELF_DEACTIVATION_FORBIDDEN", "You cannot deactivate your own administrator access.");
    }
    const current = (await pool.query<{ role: AdminRole; status: string }>(
      `SELECT role,status FROM platform_admins WHERE user_sub=$1`, [userSub]
    )).rows[0];
    if (!current) {
      throw new ApiError(404, "PLATFORM_ADMIN_NOT_FOUND", "Platform administrator was not found.");
    }
    if (current.role === "super_admin" && current.status === "active") {
      const count = (await pool.query<{ total: number }>(
        `SELECT count(*)::int AS total FROM platform_admins
         WHERE role='super_admin' AND status='active'`
      )).rows[0]!.total;
      if (count <= 1) {
        throw new ApiError(409, "LAST_SUPER_ADMIN_REQUIRED", "At least one active super admin is required.");
      }
    }
    const changed = (await pool.query(`UPDATE platform_admins
      SET status='inactive',updated_at=now() WHERE user_sub=$1
      RETURNING user_sub AS sub,role,status`, [userSub])).rows[0]!;
    await pool.query(`INSERT INTO platform_audit_events(actor_sub,actor_type,actor_role,target_user_sub,
      action,reason,previous_state,new_state,request_id)
      VALUES($1,'platform_admin',$2,$3,'platform_admin.deactivated',$4,$5,$6,$7)`,
    [admin.sub, admin.role, userSub, reason, current, changed, request.id]);
    return reply.code(200).send({ data: changed });
  });

  app.post("/platform-admin/businesses/:businessId/invitations",async(request,reply)=>{
    const admin=await requirePlatformAdmin(request,"membership.write");
    const {businessId}=z.object({businessId:uuid}).parse(request.params);
    const body=z.object({email:z.string().email(),role:z.enum(["admin","manager","staff","viewer"]),
      firstName:z.string().trim().min(1).max(80).optional(),
      personalMessage:z.string().trim().max(1000).optional(),expiresInDays:z.number().int().min(1).max(30).default(7),
      reason:z.string().trim().min(5).max(500),confirmation:z.string()}).parse(request.body);
    if(body.confirmation!==businessId)throw new ApiError(400,"CONFIRMATION_MISMATCH","Type the business ID to confirm.");
    const business=(await pool.query("SELECT public_name AS name FROM businesses WHERE id=$1",[businessId])).rows[0];
    if(!business)throw new ApiError(404,"BUSINESS_NOT_FOUND","Business was not found.");
    const token=randomBytes(32).toString("base64url"),hash=createHash("sha256").update(token).digest("hex");
    const invitation=(await pool.query(`INSERT INTO business_invitations(
      business_id,email_normalized,role,token_hash,invited_by_sub,personal_message,recipient_first_name,expires_at,last_sent_at)
      VALUES($1,$2,$3,$4,$5,$6,$7,now()+make_interval(days=>$8),now())
      RETURNING id,email_normalized AS email,role,expires_at AS "expiresAt"`,
      [businessId,body.email.trim().toLowerCase(),body.role,hash,admin.sub,
        body.personalMessage??null,body.firstName??null,body.expiresInDays])).rows[0];
    try{
      const delivery = await teamInvitationMailer.send({to:invitation.email,role:invitation.role,
      expiresAt:invitation.expiresAt,businessName:business.name,inviterName:"Ateno Support",
      firstName:body.firstName,personalMessage:body.personalMessage,
      acceptanceUrl:`${config.BUSINESS_PORTAL_URL}/invite/business?token=${encodeURIComponent(token)}`});
      await pool.query(`UPDATE business_invitations
        SET delivery_status='sent',delivery_error_code=NULL,delivery_error_category=NULL,
            provider_message_id=$2,send_attempt_count=send_attempt_count+1,updated_at=now()
        WHERE id=$1`,[invitation.id, delivery.providerMessageId]);
    }catch(error){
      const metadata = deliveryErrorMetadata(error);
      await pool.query(`UPDATE business_invitations
        SET delivery_status='failed',delivery_error_code=$2,delivery_error_category=$3,
            send_attempt_count=send_attempt_count+1,updated_at=now()
        WHERE id=$1`,[invitation.id, metadata.code, metadata.category]);
      throw new ApiError(503,"INVITATION_EMAIL_UNAVAILABLE","Invitation saved but email delivery failed.");}
    await adminAudit({actor:admin.sub,businessId,action:"admin.invitation_created",
      reason:body.reason,requestId:request.id,metadata:{invitationId:invitation.id,role:body.role}});
    return reply.code(201).send({data:invitation});
  });

  app.patch("/platform-admin/businesses/:businessId/members/:userSub", async request => {
    const admin=await requirePlatformAdmin(request,"membership.write");
    const params=z.object({businessId:uuid,userSub:uuid}).parse(request.params);
    const body=z.object({
      role:z.enum(["owner","admin","manager","staff","viewer"]).optional(),
      status:z.enum(["active","inactive"]).optional(),
      reason:z.string().trim().min(5).max(500)
    }).refine(value=>Boolean(value.role||value.status)).parse(request.body);
    const legacy={owner:"BUSINESS_OWNER",admin:"BUSINESS_MANAGER",manager:"BUSINESS_MANAGER",
      staff:"BUSINESS_MEMBER",viewer:"BUSINESS_MEMBER"} as const;
    const data=await inTransaction(async client=>{
      const changed=(await client.query(
        `UPDATE business_memberships SET business_role=coalesce($3,business_role),
          role=coalesce($4::user_role,role),status=coalesce($5,status),updated_at=now()
         WHERE business_id=$1 AND user_id=$2
         RETURNING user_id AS "userSub",business_role AS role,status`,
        [params.businessId,params.userSub,body.role,body.role?legacy[body.role]:null,body.status]
      )).rows[0];
      if(!changed) throw new ApiError(404,"MEMBERSHIP_NOT_FOUND","Membership was not found.");
      await client.query(
        `INSERT INTO platform_audit_events(actor_sub,actor_type,business_id,target_user_sub,
          action,reason,metadata,request_id) VALUES($1,'platform_admin',$2,$3,
          'admin.membership_corrected',$4,$5,$6)`,
        [admin.sub,params.businessId,params.userSub,body.reason,
          {role:body.role,status:body.status},request.id]
      );
      return changed;
    });
    return {data};
  });

  app.post("/platform-admin/businesses/:businessId/members",async(request,reply)=>{
    const admin=await requirePlatformAdmin(request,"membership.write");
    const {businessId}=z.object({businessId:uuid}).parse(request.params);
    const body=z.object({email:z.string().email(),role:z.enum(["owner","admin","manager","staff","viewer"]),
      reason:z.string().trim().min(5).max(500),confirmation:z.string()}).parse(request.body);
    if(body.confirmation!==businessId)throw new ApiError(400,"CONFIRMATION_MISMATCH","Type the business ID to confirm.");
    if(body.role==="owner"&&admin.role!=="super_admin")throw new ApiError(403,"PLATFORM_ADMIN_REQUIRED","Only a super admin can assign an owner.");
    if(!config.COGNITO_USER_POOL_ID)throw new ApiError(503,"COGNITO_NOT_CONFIGURED","Sign-in is temporarily unavailable. Try again later.");
    const normalized=body.email.trim().toLowerCase();
    const found=await cognito.send(new ListUsersCommand({UserPoolId:config.COGNITO_USER_POOL_ID,
      Filter:`email = "${normalized.replaceAll('"','\\"')}"`,Limit:2}));
    if(found.Users?.length!==1)throw new ApiError(404,"COGNITO_USER_NOT_FOUND","Exactly one existing account is required.");
    const attributes=Object.fromEntries((found.Users[0]!.Attributes??[]).map(x=>[x.Name,x.Value]));
    if(!attributes.sub||attributes.email_verified!=="true")throw new ApiError(422,"VERIFIED_USER_REQUIRED","A verified account is required.");
    const legacy=body.role==="owner"?"BUSINESS_OWNER":body.role==="admin"||body.role==="manager"?"BUSINESS_MANAGER":"BUSINESS_MEMBER";
    const membership=await inTransaction(async client=>{
      const business=await client.query("SELECT 1 FROM businesses WHERE id=$1 FOR UPDATE",[businessId]);
      if(!business.rowCount)throw new ApiError(404,"BUSINESS_NOT_FOUND","Business was not found.");
      await client.query(`INSERT INTO users(id,email,display_name,status) VALUES($1,$2,$3,'ACTIVE')
        ON CONFLICT(id) DO UPDATE SET email=excluded.email`,[attributes.sub,normalized,attributes.name??normalized]);
      const changed=(await client.query(`INSERT INTO business_memberships(
        business_id,user_id,role,invitation_state,business_role,status)
        VALUES($1,$2,$3,'ACCEPTED',$4,'active') ON CONFLICT(business_id,user_id)
        DO UPDATE SET role=excluded.role,business_role=excluded.business_role,status='active',
        invitation_state='ACCEPTED',updated_at=now()
        RETURNING user_id AS "userSub",business_role AS role,status`,
        [businessId,attributes.sub,legacy,body.role])).rows[0];
      await client.query(`INSERT INTO platform_audit_events(actor_sub,actor_type,actor_role,
        business_id,target_user_sub,target_email,action,reason,new_state,request_id)
        VALUES($1,'platform_admin',$2,$3,$4,$5,'admin.existing_user_added',$6,$7,$8)`,
        [admin.sub,admin.role,businessId,attributes.sub,normalized,body.reason,changed,request.id]);
      return changed;
    });
    return reply.code(201).send({data:membership});
  });

  app.patch("/platform-admin/businesses/:businessId/status", async request => {
    const admin=await requirePlatformAdmin(request,"business.status");
    const {businessId}=z.object({businessId:uuid}).parse(request.params);
    const body=z.object({status:z.enum(["ACTIVE","SUSPENDED"]),
      confirmation:z.string(),reason:z.string().trim().min(5).max(500)}).parse(request.body);
    if(body.confirmation!==businessId) throw new ApiError(400,"CONFIRMATION_MISMATCH","Type the business ID to confirm.");
    const changed=(await pool.query(
      `UPDATE businesses SET status=$2 WHERE id=$1 RETURNING id,status`,[businessId,body.status]
    )).rows[0];
    if(!changed) throw new ApiError(404,"BUSINESS_NOT_FOUND","Business was not found.");
    await adminAudit({actor:admin.sub,businessId,action:body.status==="SUSPENDED"
      ?"admin.business_suspended":"admin.business_reactivated",reason:body.reason,requestId:request.id});
    return {data:changed};
  });

}
