import type { FastifyInstance, FastifyRequest } from "fastify";
import { z } from "zod";
import { inTransaction, pool } from "../../database/pool.js";
import { ApiError } from "../../lib/errors.js";
import { requireUser } from "../../plugins/auth.js";
import {CognitoIdentityProviderClient,ListUsersCommand} from "@aws-sdk/client-cognito-identity-provider";
import {config} from "../../config.js";
import {createHash,randomBytes} from "node:crypto";
import {teamInvitationMailer} from "../business-management/invitation-mailer.js";

import {platformAdminPermissions,type AdminRole} from "./permissions.js";
type AdminContext = { sub: string; role: AdminRole };
const uuid = z.string().uuid();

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
        (SELECT count(*)::int FROM business_invitations WHERE status='pending') AS "pendingInvitations"`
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
              verification_state AS "verificationState",category,country_region AS "countryRegion",
              city,address,contact_email AS "contactEmail",phone,timezone,description,
              created_at AS "createdAt" FROM businesses WHERE id=$1`,[businessId]
    )).rows[0];
    if(!business) throw new ApiError(404,"BUSINESS_NOT_FOUND","Business was not found.");
    const [members,invitations,audit]=await Promise.all([
      pool.query(`SELECT u.id AS "userSub",u.email,u.display_name AS "displayName",
        bm.business_role AS role,bm.status FROM business_memberships bm
        JOIN users u ON u.id=bm.user_id WHERE bm.business_id=$1 ORDER BY bm.created_at`,[businessId]),
      pool.query(`SELECT id,email_normalized AS email,role,status,expires_at AS "expiresAt"
        FROM business_invitations WHERE business_id=$1 ORDER BY created_at DESC`,[businessId]),
      pool.query(`SELECT id,actor_sub AS "actorSub",actor_type AS "actorType",action,reason,
        metadata,created_at AS "createdAt" FROM platform_audit_events
        WHERE business_id=$1 ORDER BY created_at DESC LIMIT 100`,[businessId])
    ]);
    return {data:{business,members:members.rows,invitations:invitations.rows,audit:audit.rows}};
  });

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
    const result=await pool.query(`SELECT bi.id,bi.business_id AS "businessId",
      b.public_name AS "businessName",bi.email_normalized AS email,bi.role,bi.status,
      bi.expires_at AS "expiresAt",bi.created_at AS "createdAt",bi.revoked_at AS "revokedAt",
      bi.accepted_at AS "acceptedAt",u.display_name AS "invitedBy"
      FROM business_invitations bi JOIN businesses b ON b.id=bi.business_id
      JOIN users u ON u.id=bi.invited_by_sub ORDER BY bi.created_at DESC LIMIT 250`);
    return {data:result.rows};
  });

  app.post("/platform-admin/businesses/:businessId/invitations",async(request,reply)=>{
    const admin=await requirePlatformAdmin(request,"membership.write");
    const {businessId}=z.object({businessId:uuid}).parse(request.params);
    const body=z.object({email:z.string().email(),role:z.enum(["admin","manager","staff","viewer"]),
      personalMessage:z.string().trim().max(1000).optional(),expiresInDays:z.number().int().min(1).max(30).default(7),
      reason:z.string().trim().min(5).max(500),confirmation:z.string()}).parse(request.body);
    if(body.confirmation!==businessId)throw new ApiError(400,"CONFIRMATION_MISMATCH","Type the business ID to confirm.");
    const business=(await pool.query("SELECT public_name AS name FROM businesses WHERE id=$1",[businessId])).rows[0];
    if(!business)throw new ApiError(404,"BUSINESS_NOT_FOUND","Business was not found.");
    const token=randomBytes(32).toString("base64url"),hash=createHash("sha256").update(token).digest("hex");
    const invitation=(await pool.query(`INSERT INTO business_invitations(
      business_id,email_normalized,role,token_hash,invited_by_sub,personal_message,expires_at,last_sent_at)
      VALUES($1,$2,$3,$4,$5,$6,now()+make_interval(days=>$7),now())
      RETURNING id,email_normalized AS email,role,expires_at AS "expiresAt"`,
      [businessId,body.email.trim().toLowerCase(),body.role,hash,admin.sub,
        body.personalMessage??null,body.expiresInDays])).rows[0];
    try{await teamInvitationMailer.send({to:invitation.email,role:invitation.role,
      expiresAt:invitation.expiresAt,businessName:business.name,inviterName:"Ateno Support",
      personalMessage:body.personalMessage,
      acceptanceUrl:`${config.BUSINESS_PORTAL_URL}/invite/business?token=${encodeURIComponent(token)}`});
      await pool.query("UPDATE business_invitations SET delivery_status='sent' WHERE id=$1",[invitation.id]);
    }catch{await pool.query("UPDATE business_invitations SET delivery_status='failed' WHERE id=$1",[invitation.id]);
      throw new ApiError(503,"INVITATION_EMAIL_UNAVAILABLE","Invitation saved but email delivery failed.");}
    await adminAudit({actor:admin.sub,businessId,action:"admin.invitation_created",
      reason:body.reason,requestId:request.id,metadata:{invitationId:invitation.id,role:body.role}});
    return reply.code(201).send({data:invitation});
  });

  app.post("/platform-admin/invitations/:invitationId/resend",async request=>{
    const admin=await requirePlatformAdmin(request,"invitation.revoke");
    const {invitationId}=z.object({invitationId:uuid}).parse(request.params);
    const body=z.object({reason:z.string().trim().min(5).max(500),expiresInDays:z.number().int().min(1).max(30).default(7)}).parse(request.body);
    const current=(await pool.query(`SELECT bi.*,b.public_name AS business_name FROM business_invitations bi
      JOIN businesses b ON b.id=bi.business_id WHERE bi.id=$1`,[invitationId])).rows[0];
    if(!current||current.status!=="pending")throw new ApiError(404,"INVITATION_NOT_FOUND","Pending invitation was not found.");
    if(current.last_sent_at&&Date.now()-new Date(current.last_sent_at).getTime()<60_000)
      throw new ApiError(429,"INVITATION_RESEND_COOLDOWN","Wait one minute before resending.");
    const token=randomBytes(32).toString("base64url"),hash=createHash("sha256").update(token).digest("hex");
    await pool.query(`UPDATE business_invitations SET token_hash=$2,expires_at=now()+make_interval(days=>$3),
      last_sent_at=now(),delivery_status='pending',updated_at=now() WHERE id=$1`,[invitationId,hash,body.expiresInDays]);
    try{await teamInvitationMailer.send({to:current.email_normalized,role:current.role,
      expiresAt:new Date(Date.now()+body.expiresInDays*86400000),businessName:current.business_name,
      inviterName:"Ateno Support",personalMessage:current.personal_message,
      acceptanceUrl:`${config.BUSINESS_PORTAL_URL}/invite/business?token=${encodeURIComponent(token)}`});
      await pool.query("UPDATE business_invitations SET delivery_status='sent' WHERE id=$1",[invitationId]);
    }catch{await pool.query("UPDATE business_invitations SET delivery_status='failed' WHERE id=$1",[invitationId]);
      throw new ApiError(503,"INVITATION_EMAIL_UNAVAILABLE","Invitation token rotated but email delivery failed.");}
    await adminAudit({actor:admin.sub,businessId:current.business_id,action:"admin.invitation_resent",
      reason:body.reason,requestId:request.id,metadata:{invitationId}});
    return {data:{id:invitationId,status:"pending"}};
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
    if(!config.COGNITO_USER_POOL_ID)throw new ApiError(503,"COGNITO_NOT_CONFIGURED","Cognito user pool is unavailable.");
    const normalized=body.email.trim().toLowerCase();
    const found=await cognito.send(new ListUsersCommand({UserPoolId:config.COGNITO_USER_POOL_ID,
      Filter:`email = "${normalized.replaceAll('"','\\"')}"`,Limit:2}));
    if(found.Users?.length!==1)throw new ApiError(404,"COGNITO_USER_NOT_FOUND","Exactly one existing account is required.");
    const attributes=Object.fromEntries((found.Users[0]!.Attributes??[]).map(x=>[x.Name,x.Value]));
    if(!attributes.sub||attributes.email_verified!=="true")throw new ApiError(422,"VERIFIED_USER_REQUIRED","A verified Cognito account is required.");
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

  app.post("/platform-admin/invitations/:invitationId/revoke", async request => {
    const admin=await requirePlatformAdmin(request,"invitation.revoke");
    const {invitationId}=z.object({invitationId:uuid}).parse(request.params);
    const {reason}=z.object({reason:z.string().trim().min(5).max(500)}).parse(request.body);
    const invitation=(await pool.query(
      `UPDATE business_invitations SET status='revoked',updated_at=now()
       WHERE id=$1 AND status='pending' RETURNING business_id AS "businessId"`,[invitationId]
    )).rows[0];
    if(!invitation) throw new ApiError(404,"INVITATION_NOT_FOUND","Pending invitation was not found.");
    await adminAudit({actor:admin.sub,businessId:invitation.businessId,
      action:"admin.invitation_revoked",reason,requestId:request.id,metadata:{invitationId}});
    return {data:{id:invitationId,status:"revoked"}};
  });
}
